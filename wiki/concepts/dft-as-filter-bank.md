---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/+fft/, apps/FFTScript.m, tests/FftCoreTest.m]
tags: [concept, fft, dft]
---
# The DFT as a filter bank, and the FFT

- One DFT filter: Y(f_m) = Σ x[n] w[n] e^{−j2π f_m n/fs} — multiply by a complex sinusoid and add.
  The cumulative sum is a "phasor walk" (FFT Explorer bin explorer; `FFTScript` §4).
- A bank: f_m = f_min + m·Δf_bank, M = span/spacing + 1. The **FFT** computes exactly the bank with
  f_m = m·fs/N, m = 0 … N−1, in (N/2)log₂N multiplies instead of M·N
  ([[fft-dft-as-filter-bank]]).
- Resolution is 1/T = fs/N; finer spacing (or zero padding) samples the same DTFT more densely
  without improving resolution; coarser spacing can miss a tone entirely.
- Only frequencies with a whole number of cycles per record land on the FFT grid.

## Numbers (FFT Explorer README and tests, 2026-11-27; fs = 1 kHz, T = 64 ms, N = 64, bins 15.625 Hz)
- A tone on bin 8 (125 Hz) reads its amplitude exactly; every other bin is 0.
- Bank on the FFT grid = FFT bins (max difference ~1e-13). Bank 4× finer = 4× zero padding.
  Bank 2 bins apart with the tone midway → every output ≈ 0.
- 700 Hz sampled at 1 kHz gives the same samples as 300 Hz (aliasing).
- Cost at N = 64: DFT 4096 complex multiplies, radix-2 FFT 192 (21× fewer); at 4096 points 683×.
- Windows, scalloping, ENBW: [[windows-and-mismatch-loss]]. Parseval holds; processing gain grows
  with N.
