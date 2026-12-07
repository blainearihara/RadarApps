---
status: active
updated: 2026-12-07
verified: 2026-11-27
files: []
tags: [environment, matlab]
---
# MATLAB through the MCP server

Blaine runs MATLAB R2026b on his Mac; Claude drives it through the MathWorks MATLAB MCP server
(Claude Desktop). Lessons learned:
- **Never `restoredefaultpath`**: it removes the MCP helper functions; the link dies until MATLAB
  restarts (happened 2026-11-27). If MATLAB stops answering, ask Blaine to restart or close
  MATLAB — a closed MATLAB is relaunched by the next call.
- **Call length:** in Nov 2026 calls over ~80 s were killed and the session restarted (path and
  figures lost). On 2026-11-27 a 131 s `runTests` call completed — the limit seems gone, but for
  long jobs still prefer scripts that log progressively to `out/*.txt`.
- **Variables and figures may not survive between calls.** Each call should `cd` and `setupPaths`.
  Seen 2026-11-28: an app handle made in one call was already deleted in the next — build, drive
  and close an app inside one call.
- **Companion scripts start with `clear`**: they wipe the caller's variables, including loop
  variables (two failed attempts on 2026-11-27). Run one script per call, inline names only.
- **MATLAB can keep running an old copy of a script edited from the shell** (the error shows the new
  source line but the old code runs; 2026-11-28). After editing a file outside MATLAB:
  `clear functions; rehash` before running it.
- **Before re-running a changed classdef:**
  `delete(findall(groot,'Type','figure')); delete(timerfindall); clear all; rehash`.
  `clear classes` is blocked by lingering onCleanup objects. MATLAB keeps an old classdef while
  instances exist.
- **Display asleep → `drawnow`/`exportapp` on uifigures stall ~60–75 s per frame** (hidden or
  visible). Take snapshots and timings only with the screen awake.
- Headless: `uifigure('Visible','off')` works; use `exportapp(fig)` (includes controls) or
  `exportgraphics(fig)`, not `exportgraphics(ax)` (blank). First `drawnow` on a new figure ~90 ms;
  steady-state YData + drawnow ~2.6 ms hidden.
- Play animations use a MATLAB timer (fixedSpacing 30 ms, BusyMode drop); `app.close()` deletes it.
- When MATLAB is unavailable, core math can be checked in Octave in Claude's workspace (done for
  FFT Explorer), but MATLAB is the reference — rerun there.
- **Hidden uifigures are laid out at their first `exportapp`, after the axes were captured** (the
  first snapshot shows clipped axes). `ui.SignalChainAppBase.snapshot` exports once to a scratch
  file first (2026-11-28).
- **RandStream speed** (2 x 4 M randn, 2026-11-28): mrg32k3a 161 ms, dsfmt19937 36, twister 27,
  threefry 16, philox 16. The scene noise uses threefry.
- **2026-11-29: a full `runTests` (~110 s) in one call ended with "Framework Error" and MATLAB
  restarted** (then `AlreadyCancelledException` once). Run the suite in batches (core tests /
  Doppler tests / app smoke tests), each well under ~90 s.
- LaTeX in `sprintf` format strings (uilabel `Interpreter 'latex'`): double every backslash
  (`\\frac`, `\\;`, `\\quad`). A single `\;` warns "Escaped character '\;' is not valid" and the
  rest of the string is dropped (DopplerFilterExplorer Math view, 2026-12-05). A `%` in a label
  passed through `sprintf` eats the next character ("(%)" lost its ")", round 12).
- **2026-12-07: the MCP reply times out at 140 s** ("did not respond within 140s"); MATLAB keeps
  running the call. The 17 + 6 RadarAppSmokeTest tests take ~3 min: run them in groups by
  `ProcedureName` (a01–a08 67 s, a09–a17 108 s, r01–r06 ~60 s).
- **2026-12-07: a hidden app does not survive between MCP calls** (its controls are deleted:
  "Invalid or deleted object" from `sset`): create, drive and query it within one call.
- `struct('key', key, ...)` with a cell `key` builds a struct array, one element per cell
  (RadarAppExplorer's method cache missed every time): wrap it, `struct('key', {key}, ...)`.
