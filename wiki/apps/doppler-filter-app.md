---
status: active
updated: 2026-12-06
verified: 2026-11-29
files: [apps/DopplerFilterExplorer.m, +core/+doppler/unfoldAxes.m, +core/+doppler/unfoldMap.m, +ui/SignalChainAppBase.m, +core/+scene/, +core/+doppler/, tests/SceneCoreTest.m, tests/DopplerCoreTest.m, tests/DopplerAppSmokeTest.m]
tags: [app, doppler, datacube, motion-model]
---
# Doppler Filter Explorer (App 4, in progress)

**Teaches:** Doppler filtering of a baseband IQ datacube [range × pulse × channel] generated
from a monostatic, multi-target ENU motion model, with pulse compression and Doppler filtering
switchable so each stage's effect is visible. First of a series that adds one signal-processing
stage per app (beamforming next). Name: `DopplerFilterExplorer`.

Status: **paused 2026-12-06 after revision round 14** (next: beamforming app; open items in
[[roadmap]]). **M1 (core + tests) and M2 (layout, app, smoke test) done 2026-11-28.** M3 more cuts
(slow-time phase, truth over CPI, truth-vs-measured table) and presets · M4 companion script,
README, guide. Launch: `setupPaths; app = DopplerFilterExplorer;`. Design: [[scene-fresh-motion-model]], [[scene-two-level-time]],
[[targets-placed-in-beam]], [[noise-normalized-processing]], [[swerling-per-cpi]]; code map in
[[scene-core]]; numbers in [[doppler-filtering]].

## What Blaine asked for (2026-11-28)
- Simple app at heart (the FFT across pulses) plus any informative cuts of the data.
- A target motion model (from his `ref/` scenario code) produces the IQ cube that Doppler
  filtering operates on; the motion model's truth is stored and used for errors downstream.
- **Layout he wants to spearhead for the series** (M2):
  - top bar: centre frequency slider + box, wavelength linked;
  - left panels: Waveform (PRF, CPI, RF, duty, T, B, modulation, taper) · Signal processing (PC,
    DF; beamforming later) · Kinematics (ownship ENU; targets ENU and relative R, Ṙ, az, el) ·
    Simulation;
  - main row: scenario visualizer (styled like `ref/ScenarioGeneration` plots) beside a
    max-over-channels range-Doppler view; below them cuts (matched-filter response, Doppler
    response; angle response later);
  - checkboxes to turn pulse compression and Doppler filtering on/off independently;
  - sliders + boxes for every configuration parameter, sliders on discrete steps;
  - ownship and one target by default, more targets can be added;
  - maximum unambiguous range marked on range plots.
- Plots update as kinematics, waveform or processing parameters change.
- Monostatic. 10 channels by default, with a tooltip that more channels slow updates.
- Doppler FFT with or without zero padding on a slider: N, next power of 2, 2×, 4×, 8×.
- Scene-time slider 0–30 s in 0.2 s steps; kinematic inputs are the t = 0 state, editing them
  keeps the slider where it is; ENU acceleration for every object ([[scene-two-level-time]]).
- New targets default to the same angle (in the beam) with an azimuth-offset input.
- Errors against truth at the CPI centre, ±2-bin gate, parabolic interpolation; Ṙ > 0 opening.
- Focus on one CPI; multi-PRF dwells and dwell-to-dwell tracking come later.

## Blaine's revisions
Every round of requests after M1 (2026-11-28 decisions; 2026-11-29 rounds 1–4: layout, global
toggles, held scales, sub-panels, ENU, antenna features, km/nmi, unfolded map) is on
[[doppler-filter-revisions]] and [[doppler-filter-revisions-2]], with what was asked, what was built and Claude's own choices.

## Layout (M2, revised 2026-11-29) — [[signal-chain-app-base]]
- Top bar (rounds 10-14): scene time t0, Main figures Scene | Array | Pulse | RDM | Math,
  Combine-over-channel Max | Mean (default Mean), Plot dimension 2D | 3D, Plot scale dB | Linear,
  Distance unit km | nmi (default nmi), White Gaussian Noise | No noise, update time.
- Left accordion: Simulation (pulse compression / Doppler filtering switches, eclipse / fast-time Doppler,
  New noise; Swerling and RCS draw moved to each target in round 11) · Antenna (beam azimuth, elements, channels, spacing, power, gain,
  NF, losses) · Waveform (f_c + λ, PRF, CPI, duty, B, osf, modulation) · Signal processing (tapers,
  Doppler FFT size N / 2^k / 2x / 4x / 8x) · Kinematics (+ Add target; sub-panels Ownship and
  Target k as in round 3). Read-outs under each section. (Round 3: Antenna has subarray ratio,
  failed %, element pattern, pattern grid step; km/nmi left Simulation.)
- Scenario: 3-D ENU in the ScenarioGenerator style (faded track from t = 0 to t0, black-edged
  marker, fixed-length velocity arrow, drop/projection lines, LOS lines, dash-dot beam centre),
  view(−20, 45); View dropdown zooms on the ownship or a target to show its CPI track.
- Map: range rate (or pulse index without Doppler filtering) across, range up, dB with noise =
  0 dB, eclipse band shaded, R_unamb marked; truth □ (white; black over the 3-D surface) and
  measured ● (red) per target, with a legend. 3D: surface max-pooled to ≤ 400 × 256 cells (peaks
  kept, a08). Tabs: range cut and Doppler cut through the selected target's peak.
- Pulse view: Re s(t) with |s| and the receive-filter |r|, f(t) (phase for codes), spectrum with
  ±B/2, range and Doppler tapers with their losses. Antenna view: transmit pattern (3-D),
  element pattern (3-D, isotropic), azimuth cut (transmit, one channel, element, beam, targets).
  Views not shown are redrawn only when opened (stale flags).
- Scenario row (round 6): Antenna pattern On | Off, opacity, 0 dB SNR read-out; dashed heading
  arrows beside the solid velocity arrows ([[doppler-filter-revisions]]).
- Map toggle **Folded | Unfolded** above the datacube (round 4): unfolded = the folded map tiled
  over the extents of interest (`core.doppler.unfoldAxes` / `unfoldMap`), truth at the true range
  and range rate, ambiguity edges dashed (2-D) and as faint grey planes (3-D, FaceAlpha 0.07).
- Recompute levels: full · from PC · from DF · map only (only what the changed group needs).
- Scripting: `setTarget` (also `posE_m` / `posN_m` / `posU_m`), `addTarget`, `removeTarget`, `selectTarget`,
  `randomizeFailures`, `rescalePlots`, `setSceneView`, `showTab`,
  `showFigures`, `showTab` (range, doppler, geometry, element, uv, array), `randomizeRcs`,
  `newNoise`, `result`, `timeParamUpdates`. (`setSceneView` removed 2026-11-29.)

## Update rates (visible figure, display awake)
2026-11-29 after round 3 (hidden figure, a07): full recompute 290 ms, from Doppler filtering
159 ms, map only 88 ms; with the antenna view open a t0 drag redraws the antenna figures too
(409 ms/update, 2D) — *noted, not fixed*.

2026-11-29 after the second revisions (minor grids everywhere), warmed up: full recompute (t0)
235 ms in 3D, 232 ms in 2D. Before them: 180–230 ms (2D), ~200 ms (3D); map only ~105 ms.
First updates after opening run ~2x slower.

2026-11-28:
Full recompute (e.g. t0 slider) 240 ms at 20 channels, 177 ms at 10, 123 ms at 5; from Doppler
filtering 138 ms; map only 81 ms. Compute part at 20 channels ≈ 90 ms (cube 33–41, PC 18–21, DF
20–25, map 6–11); the rest is rendering and control sync. Well short of ~30/s: the channel slider is
the lever Blaine chose. Drag events are dropped while busy (BusyAction cancel).

## Core (M1)
`core.doppler.simulate(p)` → scene → cube → PC → DF → channel-combined map → measurements.
Default run 115 ms (cube 91, PC 9, DF 10, map 4; DopplerCoreTest d09, 2026-11-28), so a full
recompute is ~8–9 per second.

## Open issues
- Resolved 2026-11-28: the GetParams target (9 dBsm, 10 channels) was −5 dB after PC + DF per
  channel; now 30 dBsm and 20 channels: −5.52 dB per pulse per channel (t07), ≈13 dB after PC+DF;
  default noisy run peak 15.33 dB in the max view (a01).
- Mean view median noise cell 0.982 (a02) — the max view raises the floor (target competes there).
- Update rate below the series' 30/s target (see above).
