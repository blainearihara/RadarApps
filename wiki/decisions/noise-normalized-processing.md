---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/dataCube.m, +core/+doppler/pulseCompress.m, +core/+doppler/dopplerFilter.m]
tags: [decision, snr, normalization]
---
# Unit noise per sample, and every stage keeps the noise at 0 dB

- **Decided:** 2026-11-28. Blaine: keep per-sample noise power = 1 if that is conventional
  (it is: common practice in radar simulation; also how `ref/utils/verify_calcPdPfa.m` works).
- Signal per sample: A² = SNR·F/N_T with SNR from the range equation (pulse energy P_t·T, i.e.
  already the matched-filter output SNR) and F the Swerling factor.
- Pulse compression divides by √Σ|r|², Doppler filtering by √Σw², so noise stays at unit power
  through every stage (d03: 0.9994 / 1.0001 / 1.0022) and **a peak's height in dB is its SNR**.
- Gains, on a bin (d04, 2026-11-28): raw SNR − 10log N_T → PC: SNR + 10log G_pc → DF:
  + 10log((Σw)²/Σw²). Untapered: G_pc = 1, DF = 10log N = 22.15 dB (N = 164). Chebyshev 60 dB:
  PC −1.83 dB, DF 20.32 dB (taper loss −1.83 dB).
- Differs from App 1's convention (y = Σ h x dt, normalized to a 0 dB target's peak;
  [[units-and-time]]); App 4 reads directly as SNR instead.
