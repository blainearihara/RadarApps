---
status: active
updated: 2026-11-29
verified: 2026-11-29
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
- `propagate` (p0 + v t + a t²/2), `attitude(obj, vel)` (nose = heading `hdg0` at t = 0; the crab angle to
  the track is kept as the velocity turns; Blaine 2026-11-30), `bodyAxes` (right, nose, up;
  frame of `ref/ClassDefs/Platform`), `losKinematics` (R, Ṙ, R̈, az, el, u = sin az cos el, f_d).
- `trajectory(cfg)`: pulse times t0 + n·PRI, CPI centre, ownship track, per-target `kin` and `kinC`
  ([[scene-two-level-time]]).

## Echo model
- `arrayGains(cfg, az, el)` (2026-11-29, was `(cfg, u)`): uniform, phase-steered to the beam,
  element pattern E² from `core.array.elementPattern` (isotropic / cosine / sinc);
  G_t = g_e E² |Σ_alive e^{jφ}|² / N_alive (P_t = N_alive P_e), per channel S_c over its working
  elements, reference receive gain = one full healthy subarray M g_e E² |AF_sub|².
- Subarrays (2026-11-29): ratio r = `subarrayRatio` consecutive elements per channel,
  N_c = ceil(N/r), a partial last group is a channel (`chan`, `Mfull`, `Malive`, `chanMat`).
  Failed elements: round(failPct·N/100) drawn with threefry seed `failSeed` (`failed`, `alive`).
- `core.doppler.cpiSnr(cfg, R, az, el, rcs)`: post-beamformed single-CPI SNR (dB); drives the
  dB-polar pattern overlay (radius = R_t (1 + SNR/20 dB)).
- `core.doppler.zeroDbRange(cfg, az, el, rcs)`: range of 0 dB post-beamformed single-CPI SNR per
  direction (bisection on log R, atmospheric loss included); scales the scenario pattern overlay.
- `relativeRae(cfg, pos0)`: ENU at t = 0 → range, azimuth from the ownship heading θ, elevation
  from the ownship pitch φ (the inverse of the target placement; round trip exact, t17).
- `rangeEquation`: SNR per channel per pulse (linear form of `ref/RadarRangeEquation.m`).
- `swerling` ([[swerling-per-cpi]]); `dataCube`: `[N_PRI × N × N_c]`, frequency-domain delay,
  phase −4πR_n/λ, channel phase 2π y_c (u − u_b)/λ, unit noise (RandStream threefry, seed `seed`;
  RCS draws threefry `rcsSeed`, substream k), eclipse zeros; `truth`: per-pulse history, CPI-centre values, folding.

## Conventions
- Body frame: x right, y nose, z up; az = atan2(right, nose) > 0 to the right.
- Ṙ > 0 opening, f_d = −2Ṙ/λ > 0 closing; folded f_d in [−PRF/2, PRF/2).
- Range axis R = c·m·dt/2 from transmit start (same as [[units-and-time]]).
