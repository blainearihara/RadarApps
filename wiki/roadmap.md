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
| [[doppler-filter-app]] | done (M1) | — | core done | — | — | — | active |

Full test suite: 101/101 pass, 67 s (2026-11-28, after App 4 M1: +SceneCoreTest 14, +DopplerCoreTest 9).

## Next
1. **Doppler Filter Explorer** (App 4): M1 core done 2026-11-28. Next **M2**: the new layout
   (top fc/λ bar, grouped left panels, scenario plot + max-over-channels map, cuts below, PC/DF
   checkboxes, discrete sliders); then M3 cuts/targets/presets, M4 script/README/guide/wiki.
   First settle the default-target visibility issue on [[doppler-filter-app]].
2. Beamforming app after that (angle response; channels already in the cube).
3. Future ideas (from the original series plan, not yet requested in detail): ambiguity function
   explorer, Doppler/blind-speed explorer, CFAR explorer, STAP angle-Doppler explorer.

## Noted, not fixed (ask before fixing)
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
