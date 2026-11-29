---
status: active
updated: 2026-11-29
verified: 2026-11-29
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

## Revisions Blaine asked for after using M2 (2026-11-29)
- Datacube map: **x = range rate, y = range** (0 at the bottom); **2D (imagesc) / 3D (surf, shading
  interp)** toggle; a legend; truth = **white square**, measured = **solid red circle**.
- f_c and λ moved from the top bar into the **Waveform** section.
- Sections reordered: **Simulation** first, **Antenna** (its own section) second, then Waveform,
  Signal processing, Kinematics. (Claude also moved the beam azimuth into Antenna.)
- **Main figures follow the open section:** Simulation/Kinematics → scene + datacube;
  Waveform/Signal processing → the pulse (s(t), f(t), spectrum, as in MFE; plus the two tapers);
  Antenna → array and element patterns (PatternSurface3D, as in APE) and an azimuth cut.

## Second round of revisions (Blaine, 2026-11-29)
- "Datacube plot" became **Plot dimension (2D | 3D)** for every plot that has both: datacube
  (image / surface), array geometry (face-on / 3-D), element and array patterns (az + el cuts /
  3-D surface). Default **3D** (Blaine named 3D the default for the patterns; Claude applied it to
  the global toggle). Plots with one form (scene, u-v, cuts, pulse) stay as they are.
- **Plot scale (dB | linear)** for every power or gain plot (datacube, cuts, spectrum, tapers,
  patterns, u-v, gains along azimuth).
- Every plot zoomable (default interactions kept on all axes) with **grid and minor grid**.
- Antenna view: **two panels** — left: tabs 1. Array geometry (metres) 2. Element pattern
  3. Sine space (u-v) 4. Array pattern (az cut over ±180° on top, el cut below in 2D); right:
  gains along azimuth (Claude's choice for the second panel).
- Scenario: the View dropdown (Scene / Ownship / Target k) and its Reset zoom **removed**; the
  legend identifies the objects. Each target has a dashed line of sight to the ownship in its own
  colour, drawn above the beam-centre line (not in the legend, by request).

## Third round of revisions (Blaine, 2026-11-29)
- **Fixed plot scales:** axes keep their scale while parameters change ("reasonable assumptions
  are sufficient"). Implemented as held, grow-only limits: they widen only when the data needs
  more room, are dropped when plot dimension, scale or distance unit change, and a **Rescale
  plots** button (top bar) fits them again. A user zoom is kept until the limits must grow.
  Scene box = all tracks over 0…30 s (+10 km); dB limits in 5 dB steps; linear to 1–2–5 × 10^k.
- **Kinematics sub-panels:** Ownship and one Target k panel each, collapsible; Add target
  spawns a panel, Remove hides it (panels are reused). Opening a target panel selects it
  (cuts, highlight). The target selector dropdown is gone.
- **Target Position East / North / Up** (t = 0, km or nmi) after range / azimuth offset /
  elevation; editing ENU recomputes range, offset and elevation (`core.scene.relativeRae`), editing
  those moves ENU. ENU is derived (not stored): the placement stays relative to the beam.
- Datacube map has grid + minor grid; truth squares are drawn in each **target's colour** (white
  halo behind) to match the scenario markers.
- **Subarray ratio r:1** (1–10, default 3) replaces the channel count: consecutive elements,
  a partial last group is its own channel (61 at 4:1 → 16 channels, last with 1).
- Antenna: grid + minor grid on the 3-D patterns too (box shown, tick labels hidden);
  **3-D pattern grid step** (0.5–10°, default 2°, from APE); **failed elements (%)** with a
  **Randomize failed elements** button (failed elements are silent on transmit and receive; red ×
  in the geometry); **element pattern** Isotropic / Cosine roll-off / Sinc roll-off with its
  shape sliders (from APE, `core.array.elementPattern`).
- **Distance unit km | nmi** moved to the top bar, global: scene axes, map, range cut, read-outs
  and every distance slider (ownship and target ENU, target range).

## Layout (M2, revised 2026-11-29) — [[signal-chain-app-base]]
- Top bar: scene time t0, Pulse compression / Doppler filtering checkboxes, Max | Mean over
  channels, Plot dimension 2D | 3D, Plot scale dB | Linear, Main figures (Scene & datacube |
  Pulse | Antenna), update time, Rescale plots, Reset all. (Distance unit added after Plot
  scale, round 3.)
- Left accordion: Simulation (Swerling, Randomize RCS draw, New noise, noise / eclipse /
  fast-time Doppler, km / nmi) · Antenna (beam azimuth, elements, channels, spacing, power, gain,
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
