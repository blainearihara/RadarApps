---
status: active
updated: 2026-11-27
verified: 2026-11-19
files: [+core/matchedFilter.m, +core/pulseMetrics.m, +core/snrTable.m, tests/CoreFilterTest.m, tests/SnrDopplerCodeTest.m]
tags: [concept, matched-filter]
---
# Pulse compression and the matched filter

- Received x(t) = Σ a_k s(t − t_k) e^{j2π f_d t} + noise. Matched filter h(t) = s*(−t);
  y(τ) = ∫ x(t) s*(t − τ) dt: slide a conjugated copy of the pulse and integrate the product.
  In the app the filter is fixed and the echoes slide through it ([[mfe-fixed-filter-sliding-echoes]]).
- Range resolution c/(2B); compression gain 10log10(BT). With oversampling, the measured gain
  over per-sample input SNR is 10log10(T·fs) = 10log10(BT) + 10log10(fs/B) ([[units-and-time]]).
- Predicted per-target SNR = |y_alone(t_k)|² / (σ² Σ|r|² dt²), which includes window, eclipse and
  Doppler losses; measured = |y(t_k)|² / mean|y_noise|² for the current noise realization.
- Metrics (`pulseMetrics`): linear response at osf ≥ 16; mainlobe to the first local minima;
  −3 dB width by interpolation; PSLR and ISLR.

## Measured (milestone 1, 2026-11-19; `WaveformTest`, `CoreFilterTest`)
| Case | PSLR | Other |
|---|---|---|
| LFM, BT = 100, no window | −13.40 dB | ISLR −9.78 dB, −3 dB width 0.884/B, null–null 2.00/B |
| LFM + Hamming on receive | −40.7 dB | width ×1.47, mismatch loss 1.35 dB |
| LFM + Hamming on transmit | −49.6 dB | width ×1.95, loss 0 dB (filter matched to the tapered pulse) |
| LFM + Chebyshev(60) receive, BT 91.5 | −41.4 dB | a receive-only taper can't reach −60 dB on an LFM |
- Rectangular pulse → triangular output of base 2T (test 3).
- LFM matches the analytic chirp (3.5e-16) and `phased.LinearFMWaveform` symmetric (7.8e-14).
See also [[lfm-and-tangent-nlfm]], [[phase-codes]], [[windows-and-mismatch-loss]].
