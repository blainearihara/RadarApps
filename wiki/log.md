# Log

Append-only. Newest at the bottom. Format: `## [YYYY-MM-DD] <type> | <subject>`
(types: session, ingest, lint, decision). `grep "^## \[" wiki/log.md | tail -5`.

## [2026-11-19] session | App 1 planned and started (Matched-Filter Explorer)
- Prompt framework ("Part A") for the app series agreed; Claude Desktop chosen over Claude Code
  for more intermittent steering. Milestone 1 (core) done. Source: `history/NOTES_MatlabApp_2026-11-24.md`.

## [2026-11-20] session | Matched-Filter Explorer milestones 2–5
- Static app, live slider, Play/Pause, phase codes, passband view, SNR readouts; 24/24 tests.
- Blaine's revisions: PRF slider, duty factor above T, NLFM a/g sliders, slider = time since transmit.

## [2026-11-21] session | MFE layout; App 2 (Array Pattern Explorer) started
- MFE: tabs for plots and Targets/Readout, per-target range sliders, wheel zoom.
- APE decisions: own core cross-checked with toolbox, dBi, 8x8 λ/2 300 MHz default.

## [2026-11-22] session | Array Pattern Explorer M3: baked lighting, grating-lobe display
- Root cause of 10 s updates: gouraud lighting; fixed with baked lighting ([[array-baked-lighting]]).

## [2026-11-23] session | MFE time convention changed twice
- t = 0 at transmit start, R = c·t/2; purple transmitted pulse added, then removed as confusing
  ([[mfe-time-convention]]). Output dB/linear buttons; pulse panel folded into tabs.

## [2026-11-24] session | MFE km/nmi units
- `distUnit` display parameter; `app.distU()` single conversion point. 26/26 MFE tests.

## [2026-11-25] session | RadarApps repo created; MFE polish
- Private GitHub repo `blainearihara/RadarApps`; only `ref/WaveformGenerator.m` from ref/ published.
- MFE: duty/T/Doppler sliders, true vs measured peak lines, B and SNR sliders, Doppler in kHz.

## [2026-11-26] session | Guides; MFE combined f(t)/spectrum tab; videos project
- Guided-tour guides (Markdown + PDF) for MFE and APE in `docs/guides/`.
- Separate project started: Manim tutorial videos using the apps.

## [2026-11-27] session | FFT Explorer and companion scripts
- App 3 (FFT Explorer) with DFT-as-filter-bank as default ([[fft-dft-as-filter-bank]]).
- Companion scripts for all three apps; Blaine: "exactly the rudimentary, bare-minimum style".

## [2026-11-27] decision | Adopt the LLM-wiki pattern; consolidate into RadarApps
- MatlabApp merged into RadarApps (RadarApps was newer for all shared files); private ref/
  kept local via .gitignore; MatlabApp renamed `MatlabApp_archive`. 78/78 tests pass.
- `CLAUDE.md` (rules) added; this wiki seeded from NOTES.md, README, guides, code and chats v1–v3.
- Finding: `ref/DopplerFilter.m` axis/size issues confirmed in MATLAB ([[doppler-filter]]).

## [2026-11-27] lint | First wiki lint (report only, no fixes yet)
- Links: none broken; only `index` has no inbound links (expected).
- Re-verified in MATLAB (WaveformTest, ArrayCoreTest, FftCoreTest, 31/31): LFM PSLR −13.40 dB,
  Hamming rx −40.71 dB / tx −49.59 dB, NLFM (0.5, 1.5) −22.24 dB, ENBW and scalloping figures.
- Companion scripts: all follow §4 (header, §0 units, numbered equation-titled sections, check vs
  core and theory, minimal plots). Two open points for Blaine: ArrayPatternScript calls
  `taylorwin` (Signal Processing Toolbox, undeclared) when taper = 'taylor', and it steers to 30°
  by default where the app uses 0° (stated in its header).
- Stale `verified` dates on 9 pages are an artifact (repo created 2026-11-25); proposed refresh.
- Definition of done: only gap is the FFT Explorer guide (already on the roadmap).

## [2026-11-28] session | FFT Explorer guide
- `docs/guides/FFTExplorer_Guide.md` + `.pdf` (24 pages): 14 sections from the DFT as a bank of
  correlators to processing gain, 8 labs, quick reference; README Guided tours row added.
- All numbers from new `scripts/fftDocNumbers.m`; claims checked against the running app (Bin explorer,
  How-the-FFT-works snapshots). FFT Explorer now meets the definition of done.
- Lessons: MATLAB cached an edited script (`clear functions; rehash`); real-tone processing gain is
  N/(2 ENBW), 3 dB under the Readout's N/ENBW.

## [2026-11-28] session | App 4 Doppler Filter Explorer: design and M1 core
- Blaine's requirements and the new layout recorded on [[doppler-filter-app]]; decisions
  [[scene-fresh-motion-model]], [[scene-two-level-time]], [[targets-placed-in-beam]],
  [[noise-normalized-processing]], [[swerling-per-cpi]].
- New shared `+core/+scene` (config container, motion model, range equation, datacube, truth) and
  `+core/+doppler` (PC, Doppler FFT with zero padding and a fixed axis, measurement); 23 new tests,
  101/101 pass in 67 s; default CPI 115 ms.
- Findings on `ref/GenerateDataCube.m` and `SwerlingFactor.m` in [[generate-datacube]].
- Open: the GetParams default target is −5 dB after PC + DF per channel (below the noise); ask
  Blaine before M2.

## [2026-11-28] session | App 4 M2: layout, DopplerFilterExplorer, smoke test
- Blaine after M1: 20 channels (slider), RCS adjustable (default 30 dBsm), max/mean toggle,
  Swerling dropdown + Randomize, confirmed Claude's M1 choices ([[doppler-filter-app]]).
- New `+ui/SignalChainAppBase` ([[signal-chain-app-base]]) and `apps/DopplerFilterExplorer.m`;
  `DopplerAppSmokeTest` (7); 108/108 pass in 104 s.
- Lessons: noise RandStream mrg32k3a → threefry (161 → 16 ms); 3-D minor grid ~50 ms a frame;
  hidden uifigure needs a warm-up exportapp ([[matlab-mcp]], [[ui-style]]).
- Left: update rate 240 ms at 20 channels; M3 (cuts, table, presets), M4 (script, README, guide).

## [2026-11-29] session | App 4 layout revisions after Blaine tried M2
- Map: range rate across, range up; 2D/3D (surf) toggle; legend; truth white square, measured red
  dot. f_c/λ into Waveform; sections Simulation, Antenna, Waveform, Signal processing, Kinematics.
- Main figures now follow the open section (scene/datacube, pulse, antenna patterns); new views in
  `ui.SignalChainAppBase` ([[signal-chain-app-base]], [[doppler-filter-app]]).
- 109/109 pass; update 180–230 ms (2D), ~200 ms (3D) after warm-up.

## [2026-11-29] session | App 4: global plot dimension/scale, antenna tabs, grids, zoom
- Plot dimension (2D/3D, default 3D) and Plot scale (dB/linear) toggles for every plot with both
  forms; grid + minor grid and zoom on all plots ([[ui-style]]).
- Antenna view: tabs (geometry in m, element pattern, u-v, array pattern; 2D = az/el cuts ±180°)
  beside gains along azimuth. Scene zoom selector removed; dashed LOS per target ([[doppler-filter-app]]).
- 109/109 pass in batches; full runTests in one MCP call crashed MATLAB ([[matlab-mcp]]).
  Update ~235 ms with minor grids.

## [2026-11-29] session | App 4 round 3: held scales, kinematics sub-panels, ENU, antenna features
- Blaine's 8 requests done: held (grow-only) axis limits + Rescale plots; Ownship / Target k
  collapsible sub-panels (Add spawns, Remove hides); target Position E/N/U linked to range /
  azimuth offset / elevation (`core.scene.relativeRae`); map grid + target-coloured truth squares.
- Antenna: subarray ratio r:1 (1–10, partial last group = own channel) replaces the channel
  count; failed elements % + Randomize; element pattern Isotropic / Cosine / Sinc; 3-D pattern grid
  step; grids on the 3-D patterns. `arrayGains(cfg, az, el)` signature change.
- km | nmi is now a global top-bar toggle (sliders re-scale via `o.dist`).
- Tests: SceneCoreTest t15–t17 new, DopplerAppSmokeTest a09 new; batches all pass; checkcode 0.
- Drift fixed: scene-core said mrg32k3a; the code uses threefry. Left: antenna redraw during t0
  drags (roadmap), then M3.

## [2026-11-29] session | App 4 round 4: slider bug, unfolded map, extents of interest
- Fixed: scene-time slider errored on open ("No target 0") because `t0_s` looked like a target
  key; target controls now come from the control spec. a10 drives sliders via their callbacks.
- New: extents of interest (min/max range, min/max range rate) under Signal processing; Folded |
  Unfolded map toggle; `core.doppler.unfoldAxes` / `unfoldMap` (tiling, trimmed, max-pooled without
  building the full tiling); faint grey planes at the ambiguity edges in 3-D (R_unamb on folded).
- Tests: DopplerCoreTest d10, DopplerAppSmokeTest a10; Doppler/Scene batches 37/37; checkcode 0.
- Split [[doppler-filter-app]] (158 lines) into it and [[doppler-filter-revisions]].
- Open: Blaine to confirm the extent defaults (0–300 km, ±1000 m/s) and auto-switch to Unfolded.

## [2026-11-29] session | App 4 round 5: top bar, White Gaussian toggle, exact map limits, defaults
- Top bar regrouped (PC/DF switches into Simulation; Combine-over-channel Max | Mean; Scene);
  new White Gaussian Noise | No noise toggle on `noiseOn` with noise-free dB floors.
- Map x/y limits are now exactly folded interval / extents of interest (held-limit "zoom"
  detection kept stale limits across the Folded/Unfolded toggle).
- Defaults per Blaine (520 MHz, 4:1, cosine, 200 W, −4 dB, 22 dBsm, no accel, 20–100 nmi,
  −1029…+343 m/s); SceneCoreTest t02/t07 rewritten for them; new smoke test a11.
- Tests: Scene+Doppler core 27/27, Doppler smoke 11/11. MATLAB stopped answering after the
  runs, so checkcode for SceneCoreTest (1 message) was not inspected.

## [2026-11-30] session | Full test suite after App 4 round 5
- All 116 tests pass in batches (core 72, Doppler smoke 11, MFE smoke 13, APE smoke 9, FFT smoke 11).
- Code Analyzer message in SceneCoreTest t15 (`find` → logical index) fixed; 0 left in the
  changed App 4 files.

## [2026-11-30] session | App 4 round 6: headings and crab, 0 dB SNR pattern overlay
- Heading E/N/U for ownship and targets, Align velocity to heading buttons, dashed heading arrows;
  `core.scene.attitude(obj, vel)` keeps the t = 0 crab angle (Blaine's choice).
- Scenario overlay: azimuth cut of the two-way pattern out to the 0 dB post-beamformed CPI SNR
  range (`core.doppler.zeroDbRange`), selected target's RCS, On | Off and opacity above the plot.
  3-D fan pattern tried first and dropped (it walled off the scene).
- Tests: SceneCoreTest t18, DopplerCoreTest d11, DopplerAppSmokeTest a12; scene/Doppler core and
  Doppler smoke pass; checkcode 0 on the changed files.

## [2026-11-30] session | App 4 round 7: tx taper as ref, dB-polar pattern, nmi slider fix
- Range-cut "humps" = far sidelobes of the receive-only taper; App 4 default now tx placement, the
  ref PulseCompression/WaveformGenerator method (d12 matches it to 5.6e-16). Cost −4.60 dB vs −1.83.
- Pattern overlay is a dB polar plot (radius = R_t (1 + margin/20 dB), Blaine's pick).
- nmi range slider: thumb no longer set by the app mid-drag. Target buttons moved to the top;
  truth squares thinner.
- Tests: d12, a13 new; a01/a02/d10/t10/t12 adjusted for the tx default; scene/Doppler core and
  Doppler smoke pass; checkcode 0.

## [2026-12-01] session | App 4 round 8: heading angles, targets from the heading, nmi slider steps
- Heading θ/φ angles replace the E/N/U components (ownship and targets); Align kept.
- Target az/el now from the ownship heading/pitch, independent of the beam (decision
  [[targets-placed-in-beam]] superseded); beam azimuth from the antenna boresight.
- Distance sliders get round steps/limits in nmi (suspected cause of the lock; Blaine to confirm).
- Tests updated (t06, t13, t17, t18, a04, a12, a13); scene/Doppler core 30/30, Doppler smoke 13/13.

## [2026-12-01] session | App 4 round 9: unfolded cuts, single-CPI pulse view
- Range / Doppler cuts: Folded | Unfolded with fold-labelled ambiguity edges; exact x limits.
- Pulse view: Single PRI tab (as before) and Single CPI tab (pulse train over the CPI; slow-time
  echo phase showing the sampled and folded Doppler).
- Test a14; Doppler smoke 14/14; checkcode 0. Round 8's nmi-slider fix still awaits Blaine's check.

## [2026-12-01] session | App 4 round 10: top-bar order, 3-D pattern shell back on the physical scale
- Main figures first (Scene | Antenna | Pulse).
- Scenario pattern: 3-D translucent shell with tab 4's shape, tip at the 0 dB SNR range (dB polar
  mapping of round 7 reverted, by request).
- Doppler smoke 14/14; checkcode 0.

## [2026-12-05] session | App 4 round 11: per-target Swerling, fixed figures
- Swerling model + Randomize RCS draw per target (target fields `swerling`, `rcsSeed`).
- New noise at the bottom of Simulation; opening a panel or editing an extent no longer switches
  the figures.
- Split the revisions page ([[doppler-filter-revisions-2]] holds rounds 6+).
- Tests: a15 new, a05/a10/t08 adjusted; scene/Doppler core 30/30, Doppler smoke 15/15; checkcode 0.

## [2026-12-05] session | App 4 round 12: nmi default, marker data tips, noise floor at 0 dB
- nmi default; data tips on scenario markers; "(%)" labels fixed (sprintf ate them).
- Map and cuts normalized to the median noise cell (max over 15 channels was +4.9 dB).
- Test a16; Doppler smoke 16/16; checkcode 0.

## [2026-12-05] session | App 4 round 13: Scene / Array / Pulse / RDM views, Mean default
- Scenario and range-Doppler map are separate full-width views; Antenna renamed Array.
- Rescale plots and Reset all buttons removed; Combine-over-channel defaults to Mean.
- Doppler smoke 16/16; checkcode 0.


## [2026-12-05] session | App 4 round 14: Beam response tab, Math view
- Array figure: "Gains along azimuth" is now tab 5 "Beam response" of the one tab group.
- New Main figure "Math": LaTeX page with parameters, range/Doppler ambiguity and resolution, the
  selected target's radar equation, PC/DF/BF gains and the SNR budget (see
  [[doppler-filter-revisions-2]]).
- Test a17; Doppler smoke 17/17; checkcode 0. The nmi-slider fix still awaits Blaine's check.

## [2026-12-06] session | Wrap-up: Doppler app paused, beamforming app next
- Doppler Filter Explorer paused after round 14; M3 presets/cuts, companion script, README and
  guide still open ([[roadmap]]). The nmi-slider fix still awaits Blaine's check.
- Next session: a new beamforming app, starting from a proposal (questions listed in [[roadmap]]).
- iCloud had evicted ~310 repo files (git said the branch was broken); downloaded them again via
  MATLAB on the Mac. Lesson in [[git-and-shell]]; the sprintf/LaTeX gotcha in [[matlab-mcp]].

## [2026-12-06] decision | CLAUDE.md: app list and test-running rule
- With Blaine's OK: CLAUDE.md lists the Doppler Filter Explorer (paused), names beamforming as
  next, and says to run tests in batches (one full `runTests` call has crashed MATLAB).

## [2026-12-07] session | App 5 Radar App Explorer: M0 branch, M1 beamforming core and clutter
- New app `RadarAppExplorer` branched from the Doppler Filter Explorer (smoke 17/17); new
  `+core/+radar`, `+core/+beam` (conventional, MVDR, multi-bin STAP, JDL STAP, angle cut) and
  `core.scene.clutterCube` adapted from Blaine's ref/ files (copied there today with GetParams).
- BeamCoreTest 7/7: matches Blaine's classes (≤ 5e-12), padded-FFT STAP checked per cell; numbers
  in [[stap-and-clutter]].
- Findings for Blaine: JDL outer beams empty (outside the 3-beam LPR), JDL self-nulls the target
  with 2 guard cells (−7.2 dB), STAP noise means above 1 (range-correlated training cells).
- Blaine: no companion script for this app; nmi slider fix confirmed; Doppler app stays as is.

## [2026-12-07] session | App 5 M3: beamformer selector, map per beam, angle cut, caching
- Blaine's decisions: JDL LPR centred on each output beam ([[jdl-lpr-per-beam]]), JDL guard
  cells 6, output beams half a 3-dB beamwidth apart, heavy updates on slider release.
- UI: Beamforming / clutter switches, method dropdown + toggle above the map, per-method
  sub-panels, read-out, Angle cut tab (scan + adapted pattern, subarray view | ±90°).
- Caching: clutter by its inputs, each method's output by cube version and settings (switch
  21–28 ms); JDL computes only the beams the targets need.
- Tests: BeamCoreTest 8/8, RadarAppSmokeTest 23/23 (a01–a17 run with clutter and BF off).
- Lessons in [[matlab-mcp]]: 140 s MCP reply limit, hidden app lost between calls, struct({key}).
