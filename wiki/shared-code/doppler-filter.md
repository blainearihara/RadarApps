---
status: active
updated: 2026-11-28
verified: 2026-11-27
files: [ref/DopplerFilter.m]
tags: [shared-code, ref, doppler]
---
# ref/DopplerFilter.m (Blaine's, read-only, local only)

The basis for the planned [[doppler-filter-app]]. Added 2026-11-27.

## Interface
- Value class. `df = DopplerFilter(simParams, iPrf)` reads `simParams.waveform(iPrf)` and
  `simParams.sigproc(iPrf)` (GetParams layout, [[getparams]]):
  `num_pulses = sigproc.num_dop_bins`, `doppler_fft_size = 2^nextpow2(num_pulses)`,
  `prf = waveform.prf_hz`, `carrier_frequency = waveform.center_freq_hz`,
  `window_type = sigproc.df_taper`, `doppler_resolution_hz = prf / num_pulses`.
- `X_df = dopplerProcess(X)`: X is [samples × pulses × channels]; applies the window along pulses,
  `fft(·, num_pulses, 2)`, then `fftshift(·, 2)` (zero Doppler centred).
- `getDopplerFrequencies()`, `getDopplerVelocities()` (v = f_d·λ/2).
- Windows: none, hamming, hann, blackman, taylor (`taylorwin(n,5,−30)`), chebyshev
  (`chebwin(n,60)`) — Signal Processing Toolbox.

## Findings (confirmed in MATLAB 2026-11-27; the ref is not modified)
1. **Frequency/velocity axis is double-shifted.** The axis is `fftshift(freq_norm − 0.5)`, but
   `freq_norm − 0.5` is already centred, so the extra `fftshift` scrambles it against the
   fftshifted data. Test (N = 8, tone at +0.25·PRF): peak lands at index 7; the ref axis labels it
   **−0.25**, the correct centred axis (−N/2:N/2−1)/N labels it +0.25. Sign and order are wrong.
2. **FFT length vs axis length.** `dopplerProcess` uses `fft(X, num_pulses, 2)` (output length
   num_pulses), while the axes are built from `doppler_fft_size = 2^nextpow2(num_pulses)` and
   `X_df` is preallocated at that size (then overwritten). They agree only when num_pulses is a
   power of 2.
- Also: the commented-out "Analysis" blocks compute processing gain vs 10log10(num_pulses) — a
  ready-made teaching check for the app.
- **Resolved 2026-11-28 (Blaine):** not wrapped. `core.doppler.dopplerFilter` +
  `core.doppler.dopplerAxis` are a fresh implementation: axis k·PRF/nfft centred for even and odd
  nfft (d01: +0.25 PRF tone reads +0.25), FFT length = axis length, zero padding N / next 2^k /
  2× / 4× / 8× (d02). See [[scene-fresh-motion-model]].
