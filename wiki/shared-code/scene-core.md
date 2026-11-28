---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/, +core/+doppler/]
tags: [shared-code, motion-model, datacube, config]
---
# +core/+scene: motion model, range equation and IQ datacube (shared)

Shared by the signal-chain apps (App 4 on; beamforming next). Why it exists:
[[scene-fresh-motion-model]]. App-specific code (PC, Doppler, measurement) is in `+core/+doppler`.

## Parameters and the configuration container
- `core.scene.paramSchema` (carrier, waveform, pulse compression, antenna, ownship, sim) and
  `core.scene.targetSchema` (one row per target field). Rows built by `core.scene.schemaTable`
  with a **`step` column**: sliders snap to min + k·step (Blaine: discrete sliders, 2026-11-28).
  App 4's schema = scene rows + Doppler/display rows (`core.doppler.paramSchema`).
- `core.scene.checkParams` / `checkTargets` validate against a schema (≤ 8 targets; empty = noise
  only); `core.scene.timing` gives the sampling grid and errors on impossible combinations.
- `core.scene.config(p, g)` builds `cfg` (the role GetParams' `simParams` played, for one look):
  `wave` (fc, λ, snapped PRF/PRI, N, CPI, fs, N_T, N_PRI, range axis, R_unamb, pulse `wf`,
  `pcGain`), `ant` (ULA along the body right axis: element/channel/subarray positions, powers,
  gains, losses, beam), `own` and `tgt` (t = 0 states), `sim`. `core.doppler.config` adds `sp`
  (Doppler FFT size and axis, taper, gains, resolutions) and keeps `cfg.p`.

## Motion and geometry
- `propagate` (p0 + v t + a t²/2), `attitude` (nose along velocity), `bodyAxes` (right, nose, up;
  frame of `ref/ClassDefs/Platform`), `losKinematics` (R, Ṙ, R̈, az, el, u = sin az cos el, f_d).
- `trajectory(cfg)`: pulse times t0 + n·PRI, CPI centre, ownship track, per-target `kin` and `kinC`
  ([[scene-two-level-time]]).

## Echo model
- `arrayGains`: uniform, phase-steered to the beam; G_t = N_e g_e |AF|², G_r = M g_e |AF_sub|².
- `rangeEquation`: SNR per channel per pulse (linear form of `ref/RadarRangeEquation.m`).
- `swerling` ([[swerling-per-cpi]]); `dataCube`: `[N_PRI × N × N_c]`, frequency-domain delay,
  phase −4πR_n/λ, channel phase 2π y_c (u − u_b)/λ, unit noise (RandStream mrg32k3a, substream 1
  noise, 1+k target k), eclipse zeros; `truth`: per-pulse history, CPI-centre values, folding.

## Conventions
- Body frame: x right, y nose, z up; az = atan2(right, nose) > 0 to the right.
- Ṙ > 0 opening, f_d = −2Ṙ/λ > 0 closing; folded f_d in [−PRF/2, PRF/2).
- Range axis R = c·m·dt/2 from transmit start (same as [[units-and-time]]).
