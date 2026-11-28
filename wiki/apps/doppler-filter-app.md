---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/, +core/+doppler/, tests/SceneCoreTest.m, tests/DopplerCoreTest.m]
tags: [app, doppler, datacube, motion-model]
---
# Doppler Filter Explorer (App 4, in progress)

**Teaches:** Doppler filtering of a baseband IQ datacube [range × pulse × channel] generated
from a monostatic, multi-target ENU motion model, with pulse compression and Doppler filtering
switchable so each stage's effect is visible. First of a series that adds one signal-processing
stage per app (beamforming next). Name: `DopplerFilterExplorer`.

Status: **M1 (core + tests) done 2026-11-28.** M2 layout · M3 cuts/targets/presets · M4 script,
README, wiki next. Design: [[scene-fresh-motion-model]], [[scene-two-level-time]],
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

## Core (M1)
`core.doppler.simulate(p)` → scene → cube → PC → DF → channel-combined map → measurements.
Default run 115 ms (cube 91, PC 9, DF 10, map 4; DopplerCoreTest d09, 2026-11-28), so a full
recompute is ~8–9 per second.

## Open issues
- **Default target is below the noise in the per-channel map** (needs Blaine): GetParams' 60 nmi,
  9 dBsm target has −23.5 dB per channel per pulse (t07), −5.0 dB expected after PC + DF
  (d05); it is sized for detection after beamforming and M-of-N. Options: closer default range,
  larger RCS, or a channel-sum view.
- `chanView = 'max'` raises the noise floor (max of 10 exponentials ≈ +4.5 dB mean, *unverified*).
