# Dots and Hexes — the QBJS edition

A port of the SvelteKit game [Dots and Hexes](https://github.com/bmgomg/Dots-and-Hexes) (its `src/engine.js`,
`src/ai.js` and components) to [QBJS](https://qbjs.org), in one file, as close to the Svelte game as QBJS allows. Keep it
in step with the Svelte game's rules, flow and look; see `README.md` for what it is and how to play.

## Files

- `dots-and-hexes.bas` — the whole game, in parts: the store and flow (timers, robot turns, taps, saving), the engine
  and robot, the pencil kit (canvas paths, pattern fills, the pencil / crayon / grain SVG filters, layers, text, taps,
  the splash), sound and music (Web Audio, its own voices, balanced with `DH.measure` / `DH.measureMusic`), the
  drawing (every frame whole; slow parts cached in layers), and DATA (font, cursor, desk, splash; each ends with `*`).
  Positions are the Svelte page's, measured in its 450 x 800 frame. Only the kit and sound are JavaScript.
- `build-itch.mjs` — `npm run build:itch`: compiles in headless Chrome (QBJS fetched at a pinned commit into
  `.cache/`), copies QBJS's export files and `export/auto.html`, zips `build-itch/bitch.zip`.

## QBJS quirks

- No `1E-9` literals (write `0.000000001`).
- An apostrophe ends the line even inside a `$If Javascript` block: no `'` in JavaScript strings or comments.
- Names are case-insensitive, so a local must not reuse a global's (or a SUB's) name.
- `Not` of a comparison is truthy (comparisons give JavaScript booleans); use `= 0`. `And` / `Or` are bitwise, so
  combine only 0/1 values or comparisons.
- A FUNCTION can't be called as a statement; assign its result.
- Every SUB is async: a frame drawn in the middle of the robot's search (`Breathe`) must not read what the search
  changes (`DR`, `HU`, `ND`); the board draws from `DRV` and the cached legal moves.
- Building a cached layer mid-frame goes through `KPush` / `KPop`, which leave the screen's transform alone.
