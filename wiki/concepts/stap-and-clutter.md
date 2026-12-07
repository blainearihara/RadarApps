---
status: active
updated: 2026-12-07
verified: 2026-12-07
files: [+core/+beam/, +core/+scene/clutterCube.m, tests/BeamCoreTest.m]
tags: [concept, beamforming, stap, clutter, mvdr]
---
# Beamforming, STAP and ground clutter

Used by [[radar-app-explorer]]. Default scene (App 4 defaults): 520 MHz, PRF 820 Hz,
164 pulses → 256 Doppler bins, 1220 range samples of 150 m, 15 channels of 4 elements; ownship
at 10 km flying West at 343 m/s, beam 20° right of the nose, target at 60 nmi.

## Ground clutter (constant gamma, Ward 1994)
σ = γ sin(graze) R Δφ ΔR per patch; CNR from the range equation with the transmit gain toward
the patch; per-channel field as a target's; f_d = 2 v·û/λ. Mainlobe clutter (MLC) at 50 km:
20.5°, 1091.2 Hz (formula 1092.1 Hz); 2316 rings to the 357 km horizon; cube power vs the sum
of ring CNRs × mean|s_tx|² (−4.6 dB Chebyshev transmit taper): +0.28 dB (b06, 2026-12-07).

## Methods (one CPI, map of the beam on the target)
| | conventional | MVDR | multi-bin STAP | JDL STAP |
|---|---|---|---|---|
| weights | Nc, fixed | Nc, one R per CPI | Nc × 3 bins, R per 90-cell block | 3 beams × 5 bins, R per cell |
| training | — | every cell | 450 cells beside the block | ±60 cells, 2 guards |
| target peak, dB (exp 21.14) | 21.05 | 9.00 | 20.31 | 13.91 |
| clutter p99.9, dB | 57.2 | 46.5 | 51.3 | 11.2 |
| max inside 50 km / beyond 72 km | 64.8 / 52.0 | 54.9 / 41.6 | 62.4 / 19.6 | 17.7 / 11.5 |
| run time | 9 ms | 17 ms | 0.6 s | 0.8 s |
(b07, 2026-12-07.) Noise-only means: 1.004, 1.002, 1.347, 1.005 (b03).

## Checks
- Against Blaine's classes in `ref/` (nfft = N): conventional 0, MVDR 1.5e-15, multi-bin
  4.9e-12, JDL 4.6e-13 relative (JDL beams inside the LPR) (b01).
- Per-cell covariance (cellResponse) vs the fast map code, padded FFT s = 2: ≤ 1e-13 (b02).
- Padded-bin Doppler response D(:,k) vs the filter: 5.1e-14 (b04). Output beams orthogonal (b05).

## Lessons
- A target's own pulse-compression mainlobe in the training window nulls it (JDL guard cells).
- Pulse compression correlates the noise in range: training cells are not independent, so the
  sample covariance is worse than K cells suggest; loading carries it.
- MVDR with one covariance per CPI cannot null clutter that comes from every angle; it trades
  white-noise gain instead.
- Testing ref classes: their direction is [u, √(1−u²), 0] in body axes then `tBody2Sensor`;
  with the array on the sensor y axis the shim needs T = [0 1 0; 1 0 0; 0 0 1].
