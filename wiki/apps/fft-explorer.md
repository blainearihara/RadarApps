---
status: active
updated: 2026-11-28
verified: 2026-11-27
files: [apps/FFTExplorer.m, apps/FFTScript.m, +core/+fft/, tests/FftCoreTest.m, tests/FftAppSmokeTest.m, docs/guides/FFTExplorer_Guide.md, scripts/fftDocNumbers.m]
tags: [app, fft, dft]
---
# FFT Explorer (App 3)

**Teaches:** an "everything-to-know" textbook primer on the DFT and FFT: sampling, aliasing,
magnitude/phase, power and PSD scaling, windows, leakage, scalloping, zero padding, Parseval,
processing gain. Launch: `setupPaths; app = FFTExplorer;`. Controls, presets and "numbers worth
checking": README "App 3".

## What Blaine asked for (2026-11-27, v3)
- Same UI style as the other two apps.
- **No mention of Doppler filtering** — that is the next app. This one only concretizes the FFT.
- Two main plots: time domain (with several tones added together) and frequency domain.
- Illustrate magnitude, phase, power spectrum, windowing and spectral leakage.
- Refinement he proposed: show the DFT as a **filter bank** whose filters you place, with the FFT as
  the fast algorithm for one bank ([[fft-dft-as-filter-bank]]). Sliders + boxes for T, fs and
  Δt = 1/fs (fs and Δt linked); N = T·fs shown; checkboxes for continuous signal and samples.

## Layout
Left: three steps — 1. Signal, 2. Sampling, 3. Transform — then display options. Right: time-domain
plot; tabs [DFT / FFT spectrum | Magnitude & phase | Bin explorer (one filter) | Window |
How the FFT works]; a filter/bin slider row with Peak and Reset zoom; tabs [Tones | Readout].

## Key behaviours
- Bank: f_m = f_min + m·Δf_bank, M = span/spacing + 1 (spacing and count linked). "Match FFT grid"
  sets spacing fs/N over the full band; the readout then shows max |bank − FFT| ≈ 1e-13.
- Bin explorer shows f_m in cycles per record — a whole number only on the FFT grid.
- N = round(T·fs) must be in [4, 8192]; bank limited to 8192 filters and M·N ≤ 6e7.
- Scripting: `applyPreset`, `showTab`, `setBin`, `peakBin`, `matchFftGrid`, `setTone`, `result`.

## Numbers
See [[dft-as-filter-bank]] and [[windows-and-mismatch-loss]]. Processing gain: the Readout's "FFT processing
gain" is 10log10(N/ENBW) (complex-tone figure); a real tone stands 10log10(N/(2 ENBW)) above the
one-sided floor (25.3 dB for N = 1024 Hann, not 28.3) — the guide explains the 3 dB.

## Open issues
- Guide added 2026-11-28: `docs/guides/FFTExplorer_Guide.md` + `.pdf` (14 sections, 8 labs), numbers
  from `scripts/fftDocNumbers.m`. Re-run that script and re-check the guide after any change to the app.
- 3 Code Analyzer warnings.
- Core math was first checked in Octave (MATLAB was unavailable mid-session), then in MATLAB.
