---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/, +core/+doppler/dopplerFilter.m, ref/GenerateDataCube.m, ref/DopplerFilter.m]
tags: [decision, motion-model, datacube]
---
# A fresh motion model and datacube (+core/+scene), nothing wrapped

- **Decided:** 2026-11-28, Blaine. "Lift and leverage" `ref/GenerateDataCube.m`,
  `RadarRangeEquation.m`, `SwerlingFactor.m`, `ref/ClassDefs/{Platform,Target,Truth}.m`,
  `ref/ScenarioGeneration`, `ref/utils/calcPdPfa.m`, but write clean, concise, new functions
  tailored to these apps, fed by our own configuration container (`core.scene.config`).
  Same for Doppler filtering: a new FFT, not a wrapper of `ref/DopplerFilter.m`.
- **Alternatives rejected:** wrapping the ref functions (they need the full GetParams `simParams`
  and carry the issues below); copying the ref exactly, quirks included.
- **Fixes relative to the ref** (Blaine asked for each, 2026-11-28; findings in [[generate-datacube]]):
  1. Slow-time phase −4πR_n/λ from the trajectory (ref: 2π n f_d(n)/PRF doubles the Doppler
     sweep of an accelerating target; t11 shows 19.5 rad drift over the CPI at 50 m/s²).
  2. Frequency-domain fractional delay for every pulse (t12: 4.3e-3 error vs the analytic LFM).
  3. Unit-power noise per complex sample, signal scaled from the range equation
     ([[noise-normalized-processing]]).
  4. Swerling per Blaine's `calcPdPfa` convention ([[swerling-per-cpi]]).
  5. Fast-time Doppler is an option that is actually applied (ref computed it, then dropped it).
  6. Doppler axis and FFT length fixed, zero padding allowed (d01, d02; [[doppler-filter]]).
- **Claude's choices inside that direction** (Blaine confirmed PRF snapping, nose-follows-velocity,
  beam-relative channel phase and Swerling default 0 on 2026-11-28):
  - PRF snapped so the PRI holds whole samples (820 → 819.67 Hz); N = round(PRF·CPI) = 164.
  - Echoes wrap circularly within one PRI (second-time-around fold, as the ref's `mod`).
  - Eclipse zeroes samples 0 … N_T−1 instead of deleting them, so the range axis starts at 0.
  - Ownship nose follows its velocity; `ownHeading_deg` only for a stationary ownship.
  - Range rate, range acceleration and Doppler are instantaneous (analytic), not pulse differences.
  - Pulse and reference from App 1's `core.makeWaveform` (shared code; it wraps
    `ref/WaveformGenerator.m`, the one tracked ref file).
  - Range equation: Pt = N_e·P_e, G_t = N_e·g_e·|AF|², G_r = M·g_e·|AF_sub|² per channel. The ref
    used per-element power with |AF|²; equivalence *unverified*.
  - Channel phase is relative to the beam (subarrays phase-steered with absolute element
    positions), so channels are in phase for a target at beam centre. The ref used absolute
    phase; the two differ by a constant per channel.
  - Swerling default 0 (GetParams `sim.swerling_type` = 2) so SNR readouts are predictable.
