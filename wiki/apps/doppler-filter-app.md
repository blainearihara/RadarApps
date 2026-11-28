---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [apps/DopplerFilterExplorer.m, +ui/SignalChainAppBase.m, +core/+scene/, +core/+doppler/, tests/SceneCoreTest.m, tests/DopplerCoreTest.m, tests/DopplerAppSmokeTest.m]
tags: [app, doppler, datacube, motion-model]
---
# Doppler Filter Explorer (App 4, in progress)

**Teaches:** Doppler filtering of a baseband IQ datacube [range × pulse × channel] generated
from a monostatic, multi-target ENU motion model, with pulse compression and Doppler filtering
switchable so each stage's effect is visible. First of a series that adds one signal-processing
stage per app (beamforming next). Name: `DopplerFilterExplorer`.

Status: **M1 (core + tests) and M2 (layout, app, smoke test) done 2026-11-28.** M3 more cuts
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

## Decided 2026-11-28 after M1 (Blaine)
- Receive channels default **20** (a slider: lower it if updates lag). *Claude read "elements to
  20" as channels; flag if he meant array elements.* Target RCS adjustable; default raised to
  **30 dBsm** so the target shows per channel before beamforming.
- **Max / mean over channels** toggle for the map (channels now, beams after beamforming).
- Swerling model dropdown (default 0) and a **Randomize RCS draw** button (own seed `rcsSeed`, so
  the noise stays put).
- Confirmed: PRF snapped to whole samples; nose follows velocity; channel phase relative to the
  beam ([[scene-fresh-motion-model]]).

## Layout (M2) — [[signal-chain-app-base]]
- Top bar: f_c slider + box (MHz) and λ box (linked), scene time t0, checkboxes Pulse compression
  / Doppler filtering, Max | Mean toggle, update-time status, Reset all.
- Left accordion: Waveform · Signal processing (tapers, Doppler FFT size slider with stops
  N / 2^k / 2x / 4x / 8x) · Kinematics (ownship ENU p/v/a; beam azimuth; target selector + Add /
  Remove; target range, azimuth offset, elevation, ENU v/a, RCS) · Simulation & antenna (Swerling,
  Randomize, New noise, noise / eclipse / fast-time Doppler, array and range-equation terms,
  km / nmi). Read-outs under each section (target: t0 and CPI-centre truth, folding, SNR, errors).
- Scenario: 3-D ENU in the ScenarioGenerator style (faded track from t = 0 to t0, black-edged
  marker, fixed-length velocity arrow, drop/projection lines, LOS lines, dash-dot beam centre),
  view(−20, 45); View dropdown zooms on the ownship or a target to show its CPI track.
- Map: range × range rate (or pulse index without Doppler filtering), dB with noise = 0 dB, eclipse
  shaded, R_unamb marked, truth ○ and measured + per target. Tabs: range cut and Doppler cut
  through the selected target's peak.
- Recompute levels: full · from PC · from DF · map only (only what the changed group needs).
- Scripting: `setTarget`, `addTarget`, `removeTarget`, `selectTarget`, `setSceneView`, `showTab`,
  `randomizeRcs`, `newNoise`, `result`, `timeParamUpdates`.

## Update rates (visible figure, display awake, 2026-11-28)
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
