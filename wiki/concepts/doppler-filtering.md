---
status: active
updated: 2026-11-29
verified: 2026-11-28
files: [+core/+doppler/, +core/+scene/, tests/DopplerCoreTest.m, tests/SceneCoreTest.m]
tags: [concept, doppler]
---
# Doppler filtering of a pulse train

Doppler filtering is the DFT filter bank of [[dft-as-filter-bank]] applied across pulses (slow
time) at each range sample: Z(m, k) = Σ_n w_n Y(m, n) e^{−j2πkn/nfft}.

## Relations
- Echo phase per pulse φ_n = −4πR_n/λ, so f_d = −2Ṙ/λ (positive closing).
- Doppler resolution PRF/N = 1/CPI; range-rate resolution λ/(2·CPI).
- Doppler folds at ±PRF/2; unambiguous range-rate interval λ·PRF/2; blind speeds k·λ·PRF/2.
- Unfolding: a target at R + k·R_unamb or Ṙ + m·λ·PRF/2 falls in the same folded cell, so the
  unfolded map over extents of interest is the folded map tiled k × m times; the number of
  intervals the extents touch is how many ambiguities a PRF leaves to resolve (App 4 Unfolded map).
- Zero padding samples the same filters more finely; it adds no resolution (d02: padded bins at
  every 4th point equal the unpadded FFT to 1e-12).
- Gain on a bin: (Σw)²/Σw² = N·(taper loss); noise stays at unit power ([[noise-normalized-processing]]).
- A range acceleration a sweeps f_d by 2·a·CPI/λ across the CPI (smears over that many Hz).
- Fast-time Doppler on an LFM moves the compressed peak by −f_d·T/B ([[range-doppler-coupling]]).

## Numbers, defaults of 2026-11-29 (520 MHz, 15 channels at 4:1, cosine elements, 22 dBsm, no target acceleration)
| Quantity | Value | Source |
|---|---|---|
| λ, Ṙ interval λ·PRF/2 | 0.5765 m; 236.3 m/s | d05 (2026-11-29) |
| Target 1 at t_c: R, Ṙ, R̈ | 111 046 m, −741.01 m/s, +0.22 m/s² (line of sight turning) | d05, t02 |
| f_d → folded | +2570.6 → +111.59 Hz (3 PRFs); Ṙ fold −32.17 m/s | d05 |
| SNR per channel per pulse / full array | −6.35 / +5.41 dB | t07 |
| Noise-free peak vs on-bin expectation | 12.07 vs 12.15 dB | d05 |
| Default noisy peak, max over 15 channels | 13.80 dB | a01 |
| Unfolded 20–100 nmi, −1029…+343 m/s | 2 range × 6 range-rate intervals | d10 |
| 0 dB beamformed CPI SNR range on the beam (22 dBsm, rx taper) | 417.1 km; target at 111.1 km: +23.89 dB | d11 (2026-11-30, before tx default) |
| Same with the tx taper (default from 2026-11-30) | 359.1 km (382.1 km without atmosphere); target +21.12 dB | d11 |
| PC taper loss, Chebyshev 60 dB: tx / rx | −4.60 / −1.83 dB; far sidelobes −57.4 / −41.3 dB | d12 |
| Default noise-free peak per channel (tx) | 9.31 dB (expected 9.37) | d05, a11 |

## Numbers (earlier defaults: 470 MHz, 20 channels, 30 dBsm, 18 m/s² E/N; MATLAB 2026-11-28)
| Quantity | Value | Source |
|---|---|---|
| λ at 470 MHz | 0.6379 m | d05 |
| PRF (snapped), N, nfft | 819.67 Hz, 164, 256 | d02 |
| Doppler res. / Ṙ res. (unpadded) | 5.0 Hz / 1.6 m/s | PRF/N, by hand |
| Ṙ interval (unambiguous) | 261.4 m/s (±130.7) | d05 |
| Range bin, R_unamb, blank | 149.9 m, 182.9 km, 27.4 km | d05, t10 |
| Target 1 at t_c: R, Ṙ, R̈ | 111 046 m, −742.08 m/s, −10.55 m/s² | d05 |
| f_d → folded (PRFs) | +2326.8 → −132.23 Hz (3) ; Ṙ fold +42.17 m/s | d05 |
| SNR per channel per pulse / full array (M1: 10 ch, 9 dBsm) | −23.51 / −13.51 dB | t07 (M1) |
| Same with the M2 defaults (20 ch, 30 dBsm) | −5.52 / +7.49 dB | t07 |
| Noise-free peak vs on-bin expectation (M1 defaults) | −5.36 vs −5.02 dB | d05 (M1) |
| Default noisy peak, max over 20 channels | 15.33 dB (on-bin expectation 12.97) | a01 |
| Noise-free errors at t_c | −0.004 range bins, −0.003 Doppler bins | d05 |
| Chebyshev 60 dB taper loss, PC / DF | −1.83 / −1.83 dB | d04 |
| Sweep at 50 m/s², centroid vs f_d(t_c) | 31.4 Hz; −208.37 vs −208.16 Hz | d06 |
| Unfolded extents 0–300 km, ±1000 m/s | 2 range × 9 range-rate intervals; true cell = folded peak 15.33 dB | d10 (2026-11-29) |
| LFM peak shift at f_d = 20.0 kHz | −7.337 samples (pred. −7.325) | d08 |
