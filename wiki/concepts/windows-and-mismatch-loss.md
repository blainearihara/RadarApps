---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/makeWindow.m, +core/+fft/window.m, +core/+fft/windowMetrics.m]
tags: [concept, windows]
---
# Windows: sidelobes vs mainlobe vs loss

Same trade-off in both places it appears:
- **Range (MFE):** a window on the receive filter (mismatched) lowers range sidelobes, widens the
  mainlobe and costs SNR (mismatch loss); a window on transmit (as `ref/WaveformGenerator.m` does)
  keeps the filter matched but tapers the transmitted pulse. Numbers in [[pulse-compression]];
  decision in [[mfe-window-placement]].
- **Frequency (FFT Explorer):** a window lowers leakage sidelobes, widens the bin, lowers coherent
  gain and raises ENBW.

## Window figures (FFT Explorer README, 2026-11-27)
- ENBW (bins): rectangular 1.00, Hann 1.50, Hamming 1.36, Blackman 1.73, Blackman-Harris 2.00.
- Scalloping (half-bin tone, pure): rectangular −3.92 dB, Hann −1.42 dB, flat top −0.01 dB.
  A *real* tone with a rectangular window reads −3.73 dB because its mirror at −f leaks in.
- Coherent gain S1/N: Hann 0.5. A tone on a bin gives |X| = A·S1/2 (real signal); noise
  E|X|² = σ²·S2. ENBW = N·S2/S1².
- Windows other than Hann (hamming, taylorwin, chebwin, …) need the Signal Processing Toolbox;
  the companion scripts stick to closed-form windows.
