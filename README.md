# Dots and Hexes — the QBJS edition

_Close a hex, go again — two lines at a time._

Two-player dots-and-boxes on hexes, where every move draws two lines, in one BASIC file for
[QBJS](https://qbjs.org) (BASIC in the browser). It is a port of the SvelteKit game
([Dots and Hexes](https://github.com/bmgomg/Dots-and-Hexes)), as close to it as QBJS allows: the same rules, the same
four robot levels (including the exact endgame search with 20 or fewer lines left), the same screens and flow (splash,
home, launcher, game page with its stats, scoreboard, board, message, prompts and toolbar), the same layout in its
450 x 800 frame, the same handwriting font, and the same paper-and-pencil look, down to the pencil and crayon filters,
the colored-pencil fills and the walnut desk. It animates as the Svelte game does: lines drawn by pencil, claimed hexes
popping in, avatars rocking, rolling numbers, the sweeping pie, the launcher's loops, fades between screens, and
buttons that press in and spring back.

## Play

Paste `dots-and-hexes.bas` into [qbjs.org](https://qbjs.org) and press Run, or open it straight from this repository:

```text
https://qbjs.org/?mode=auto&src=https://raw.githubusercontent.com/bmgomg/Dots-And-Hexes-Basic/master/dots-and-hexes.bas
```

(that link works once the file is on `master` and the repository is public). QBJS compiles the program in the browser
first, which takes a few seconds before the splash shows.

- Tap a dot, then the dot two steps away: both lines between them get drawn. One of the path's three dots must touch a
  line already drawn (the first move is free).
- Close a hex to claim it, then move again. When no two-line move is left, draw one line at a time; then you move again
  only if your line closes two hexes at once. When every line is drawn, the most hexes win.
- Before the first line, tap a player to make them go first.
- Stats, the unfinished game, the mode and the sfx and music settings are kept in the browser's local storage, per
  mode (opponent, size, level). Tapping the splash wipes them.

## itch.io

`npm run build:itch` builds `build-itch/bitch.zip`: the same zip as qbjs.org's Share > Auto > Export, with the program
compiled ahead of time, so it starts at once. It needs Node 22 or later, git, and Chrome or Edge (QBJS's compiler runs in
headless Chrome; QBJS itself is fetched once, at a pinned commit, into `.cache/`). There is nothing to install first.

Upload the zip as an HTML game, played in the browser, with a 450 x 800 viewport; mobile friendly, portrait.

## Inside

- The game, the robot, the layout and the drawing are BASIC. The parts BASIC can't reach (canvas paths, filters and
  fades, the font, Web Audio) are a small kit of SUBs with inline JavaScript (`$If Javascript`), as QBJS's own
  libraries are written.
- The sounds and the music are its own, made with Web Audio (oscillators and filtered noise, no files): a pencil sound
  per player for each line, a chime per player for each claim, dice for a new game, a quick run for the switch to
  single lines, endings for a win, a loss, a draw and each friend's win, and a soft loop in C major for the music, which
  starts at the launcher's play and pauses while the window is in the background.
- The font (Architects Daughter, by Kimberly Geswein, SIL Open Font License), the pencil cursor, the desk and the BMG
  splash are carried in DATA lines at the end.

Not ported: the Svelte game's offline play (service worker) and install manifest. Safari draws without the pencil and
crayon texture, since its canvas has no filters.
