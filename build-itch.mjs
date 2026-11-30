// Builds the game for itch.io into build-itch/, zipped there as bitch.zip: npm run build:itch
//
// The same zip as qbjs.org's Share > Auto > Export: QBJS's auto-start page, its runtime, and the program compiled ahead
// of time (so it starts at once, without the few seconds qbjs.org spends compiling). Upload it as an HTML game, played
// in the browser, with a 450 x 800 viewport (see README.md).
//
// Needs Node 22 or later, git, and Chrome or Edge (CHROME=... picks another browser): QBJS's compiler is a web page, so
// it runs in headless Chrome, driven over the DevTools protocol. QBJS itself is fetched once, at the commit below, into
// .cache/.
import { execFileSync, execSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const SRC = path.join(ROOT, 'dots-and-hexes.bas');
const OUT = path.join(ROOT, 'build-itch');
const ZIP = 'bitch.zip';

// QBJS (https://github.com/boxgaming/qbjs), the version the program was written and tested against
const QBJS_REPO = 'https://github.com/boxgaming/qbjs.git';
const QBJS_COMMIT = 'd0b4ede911e681b3043e8fd2b9d36b8dae678c7d';
const QBJS = path.join(ROOT, '.cache', `qbjs-${QBJS_COMMIT.slice(0, 12)}`);

const CHROME = [
	process.env.CHROME,
	'C:/Program Files/Google/Chrome/Application/chrome.exe',
	'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
	'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
	'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
	'/usr/bin/google-chrome',
	'/usr/bin/chromium',
	'/usr/bin/chromium-browser'
].find((p) => p && fs.existsSync(p) && fs.statSync(p).isFile());

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// ---------------------------------------------------------------------------- QBJS, once

if (!fs.existsSync(path.join(QBJS, 'qb2js.js'))) {
	console.log(`Fetching QBJS ${QBJS_COMMIT.slice(0, 12)}...`);
	fs.rmSync(QBJS, { recursive: true, force: true });
	fs.mkdirSync(QBJS, { recursive: true });
	const git = (...args) => execFileSync('git', args, { cwd: QBJS, stdio: 'inherit' });
	git('init', '-q');
	git('fetch', '-q', '--depth', '1', QBJS_REPO, QBJS_COMMIT);
	git('checkout', '-q', 'FETCH_HEAD');
}

// ---------------------------------------------------------------------------- compile, in headless Chrome

if (!CHROME) {
	console.error('Chrome or Edge not found; set CHROME to a Chromium-based browser.');
	process.exit(1);
}

// QBJS's runtime and compiler, and nothing of its IDE
const PAGE = `<!doctype html><meta charset="utf-8"><div id="gx-container"></div>
<script src="vfs.js"></script><script src="gx/gx.js"></script><script src="qb.js"></script><script src="qb2js.js"></script>`;

const TYPES = { '.js': 'text/javascript', '.bas': 'text/plain', '.html': 'text/html' };
const server = http.createServer((req, res) => {
	const url = decodeURIComponent(req.url.split('?')[0]);
	if (url === '/__compile.html') {
		res.writeHead(200, { 'Content-Type': 'text/html' });
		res.end(PAGE);
		return;
	}
	const file = url === '/__game.bas' ? SRC : path.join(QBJS, url);
	fs.readFile(file, (err, data) => {
		res.writeHead(err ? 404 : 200, { 'Content-Type': TYPES[path.extname(file)] ?? 'application/octet-stream' });
		res.end(err ? '' : data);
	});
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const PORT = server.address().port;
const CDP = 9500 + Math.floor(Math.random() * 400);

const work = fs.mkdtempSync(path.join(os.tmpdir(), 'dots-and-hexes-qbjs-'));
const chrome = spawn(CHROME, [
	'--headless=new',
	'--disable-gpu',
	'--mute-audio',
	'--no-first-run',
	`--remote-debugging-port=${CDP}`,
	`--user-data-dir=${path.join(work, 'profile')}`,
	...(process.platform === 'linux' ? ['--no-sandbox'] : []),
	'about:blank'
]);

let ws;
let nextId = 1;
const pending = new Map();
const send = (method, params = {}) =>
	new Promise((resolve, reject) => {
		const id = nextId++;
		pending.set(id, { resolve, reject });
		ws.send(JSON.stringify({ id, method, params }));
	});
const evaluate = async (expression) => {
	const { result, exceptionDetails } = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
	if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
	return result.value;
};

let js;
let failed = false;

try {
	let target;
	for (let i = 0; i < 50 && !target; i++) {
		await sleep(200);
		target = await fetch(`http://127.0.0.1:${CDP}/json/list`)
			.then((r) => r.json())
			.then((l) => l.find((t) => t.type === 'page'))
			.catch(() => null);
	}
	if (!target) throw new Error('could not reach the browser');

	ws = new WebSocket(target.webSocketDebuggerUrl);
	await new Promise((resolve) => ws.addEventListener('open', resolve));
	ws.addEventListener('message', (e) => {
		const msg = JSON.parse(e.data);
		const p = pending.get(msg.id);
		if (p) {
			pending.delete(msg.id);
			msg.error ? p.reject(new Error(msg.error.message)) : p.resolve(msg.result);
		}
	});

	await send('Page.enable');
	await send('Page.navigate', { url: `http://127.0.0.1:${PORT}/__compile.html` });
	for (let i = 0; i < 100 && !(await evaluate('typeof _QBCompiler === "function"').catch(() => false)); i++) await sleep(100);

	console.log('Compiling dots-and-hexes.bas...');
	const report = await evaluate(`(async () => {
		const src = await (await fetch('/__game.bas')).text();
		QB.start();
		const compiler = await _QBCompiler();
		window.__js = await compiler.compile(src);
		return compiler.getWarnings().map((w) => ({ line: w.line, text: w.text, error: w.mtype == 1 }));
	})()`);

	for (const w of report) console.log(`${w.error ? 'ERROR' : 'warning'}: line ${w.line}: ${w.text}`);
	if (report.some((w) => w.error)) throw new Error('the program has compile errors');

	// read back in pieces, as one return value of this size can be cut short
	const n = await evaluate('window.__js.length');
	js = '';
	for (let i = 0; i < n; i += 200000) js += await evaluate(`window.__js.slice(${i}, ${i + 200000})`);
	if (!js.trim()) throw new Error('the compiler returned nothing');
} catch (e) {
	console.error(`Build failed: ${e.message}`);
	failed = true;
} finally {
	try {
		ws?.close();
	} catch {}
	chrome.kill();
	server.close();
}

if (failed) process.exit(1);

// ---------------------------------------------------------------------------- the export

fs.rmSync(OUT, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });

// QBJS's own list of the files an export carries ("from", "to"), and its auto-start page as index.html
const deps = fs
	.readFileSync(path.join(QBJS, 'export', 'dependencies.txt'), 'utf8')
	.split(/\r?\n/)
	.map((line) => line.match(/^"([^"]+)",\s*"([^"]+)"/))
	.filter(Boolean)
	.map((m) => [m[1], m[2]]);
deps.push(['export/auto.html', 'index.html']);

for (const [from, to] of deps) {
	const dest = path.join(OUT, to);
	fs.mkdirSync(path.dirname(dest), { recursive: true });
	fs.copyFileSync(path.join(QBJS, from), dest);
}

// as the export wraps it: the page calls __qbjs_run() once it has loaded
fs.writeFileSync(path.join(OUT, 'program.js'), `async function __qbjs_run() {\n${js}\n}`);

// itch wants index.html at the top of the zip, not inside a folder. The top-level names are listed rather than '.',
// which would prefix every entry with './', and they're read before the zip is written, so it doesn't pack itself.
const top = fs
	.readdirSync(OUT)
	.map((name) => `"${name}"`)
	.join(' ');
if (process.platform === 'win32') {
	// Windows' own tar writes zips; Git Bash's GNU tar, which can come first on PATH, can't
	execSync(`"${process.env.SystemRoot}\\System32\\tar.exe" -a -cf "${path.join(OUT, ZIP)}" -C "${OUT}" ${top}`, { stdio: 'inherit' });
} else {
	execSync(`cd "${OUT}" && zip -qr ${ZIP} ${top}`, { stdio: 'inherit' });
}

fs.rmSync(work, { recursive: true, force: true });
console.log(`\nitch.io build ready: upload build-itch/${ZIP} (an HTML game, played in the browser, viewport 450 x 800)`);
