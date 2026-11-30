---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [apps/, tests/, docs/guides/]
tags: [roadmap, status]
---
# Roadmap

## Status by app
| App | Core | App | Tests | Companion script | Guide | README | Wiki page |
|---|---|---|---|---|---|---|---|
| [[matched-filter-explorer]] | done | done | done | done | done | done | done |
| [[array-pattern-explorer]] | done | done | done | done | done | done | done |
| [[fft-explorer]] | done | done | done | done | done | done | done |
| [[doppler-filter-app]] | done | M2 done | core + smoke | — | — | — | active |

Full test suite: 116/116 pass (2026-11-30, run in batches of about 3 min in all: core 72 in 10 s,
Doppler smoke 11 in 81 s, MFE smoke 13 in 36 s, APE smoke 9 in 21 s, FFT smoke 11 in 32 s).
A single `runTests` call through the MCP link has crashed MATLAB; run in batches.

## Next
1. **Doppler Filter Explorer** (App 4): M1 core and M2 layout done 2026-11-28; three rounds of
   revisions 2026-11-29 (last: held scales, Kinematics sub-panels, ENU, subarray ratio, failures,
   element patterns, global km/nmi; round 4: unfolded map and extents of interest). Next **M3**: more
   cuts (slow-time phase vs −4πR/λ, truth over the CPI, truth-vs-measured table), presets (one
   teaching point each); then M4 companion script, README section, guide.
2. Beamforming app after that (angle response; channels already in the cube).
3. Future ideas (from the original series plan, not yet requested in detail): ambiguity function
   explorer, Doppler/blind-speed explorer, CFAR explorer, STAP angle-Doppler explorer.

## Noted, not fixed (ask before fixing)
- App 4 update rate 240 ms at 20 channels (target ~30/s). Options to discuss: single precision,
  lighter scene redraw, fewer channels while dragging. With the Antenna view open, a t0 drag
  also redraws the antenna figures (409 ms/update, 2026-11-29): only the target markers depend on t0.
- Code Analyzer: 5 warnings in `apps/MatchedFilterExplorer.m`, 3 in `apps/FFTExplorer.m`
  (pre-existing; seen 2026-11-27). Companion scripts and ArrayPatternExplorer: 0.
- `MatlabApp_archive/` (in ClaudeProjects, outside the repo) still holds leftovers
  (`radarapps.bundle`, `tmp_radarapps_check.m`, `out_toolbox_ref.png`, cloud-only
  `Claude outputs/RadarApps.zip`). Blaine deletes it when satisfied.
- ArrayPatternExplorer TODOs from the M2 notes (run `scripts/timeVisible.m` with the screen awake,
  finish `scripts/m2ArraySnapshots.m`): status unknown; check before relying on them.

## Related projects (outside this repo)
- Radar tutorial videos (Manim, 3Blue1Brown style) that walk through these apps; first pilot on
  the matched filter. Lives in `ClaudeProjects/RadarVideos`.
