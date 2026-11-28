---
status: active
updated: 2026-11-28
verified: 2026-11-27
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
| [[doppler-filter-app]] | — | — | — | — | — | — | stub |

Full test suite: 78/78 pass, ~2 min (2026-11-27, after the consolidation into RadarApps).

## Next
1. **Doppler filtering app** (App 4), built on `ref/DopplerFilter.m`. Blaine wants it *after*
   FFT Explorer, which deliberately never mentions Doppler. Read [[doppler-filter]] first: the
   ref class has two findings that the app must handle. Propose schema + layout before building.
2. Future ideas (from the original series plan, not yet requested in detail): ambiguity function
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
