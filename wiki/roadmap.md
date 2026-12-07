---
status: active
updated: 2026-12-07
verified: 2026-12-07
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
| [[doppler-filter-app]] | done | M2 + revision rounds 1-14 | core + smoke (17) | — | — | — | active |
| [[radar-app-explorer]] | M1 (beam + clutter) | M0 branch | core (7) + smoke (17) | not wanted | — | — | active |

Full test suite: 116/116 pass (2026-11-30, run in batches of about 3 min in all: core 72 in 10 s,
Doppler smoke 11 in 81 s, MFE smoke 13 in 36 s, APE smoke 9 in 21 s, FFT smoke 11 in 32 s).
A single `runTests` call through the MCP link has crashed MATLAB; run in batches.

## Next
1. **Radar App Explorer** (App 5, [[radar-app-explorer]]): M0 branch and M1 core (four
   beamformers, ground clutter) done 2026-12-07. Waiting on Blaine: JDL outer beams outside the
   LPR (empty), JDL guard-cell default (self-nulling), `SimConfig.beamAngles` (beam spacing).
   Next: M3 UI (selector, map per beam, Angle cut tab, read-outs, clutter/method caching, drag
   behaviour for the ~1-2 s stages), then presets, README, guide. No companion script (Blaine).
2. **Doppler Filter Explorer** (App 4), paused 2026-12-06 after revision round 14 (Math view,
   Beam response tab; [[doppler-filter-revisions-2]]). Still open for its definition of done:
   M3 (presets with one teaching point each, more cuts), M4 companion script, README section,
   guide. The nmi slider fix was confirmed by Blaine 2026-12-07. The revisions page is at ~157
   lines: put round 15+ on a new page.
3. Future ideas (from the original series plan, not yet requested in detail): ambiguity function
   explorer, Doppler/blind-speed explorer, CFAR explorer, STAP angle-Doppler explorer.

## Noted, not fixed (ask before fixing)
- iCloud "Optimize Mac Storage" keeps evicting repo files (git objects and refs included, ~310
  files by 2026-12-06), which breaks git until they are downloaded again. Blaine's call: turn the
  option off, or keep `ClaudeProjects` outside iCloud-synced Documents. See [[git-and-shell]].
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
