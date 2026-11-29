---
status: active
updated: 2026-11-28
verified: 2026-11-27
files: [runTests.m, tests/]
tags: [convention, testing]
---
# Testing

- Run: `setupPaths; runTests` (headless: `matlab -batch "runTests"`). 109 tests, all pass
  (2026-11-29, run in three batches: see [[matlab-mcp]]). `runTests` errors if any test file fails to load (MATLAB only warns otherwise).
- Show the numbers: tests print measured values, so a run doubles as a report.

## What the tests check
Results you can predict on paper, or match against a MathWorks toolbox:
- Matched filter (`CoreFilterTest`, `WaveformTest`, `EclipseTest`, `SnrDopplerCodeTest`): sliding
  sum = full filter output; peak at t_k for every modulation, including near the PRI edges;
  rectangular → triangle; LFM PSLR ≈ −13.2 dB (−13.40 at BT 100), width ≈ 1/B; NLFM below LFM;
  Barker-13 sidelobes 1/13; LFM Doppler shift f_d·T/B with sign; peak = pulse energy × amplitude;
  LFM vs `phased.LinearFMWaveform` (7.8e-14); Monte Carlo SNR gain within confidence; passband
  envelope; measured peak shift.
- Array (`ArrayCoreTest`): directivity within 0.05 dB of `pattern()` for URA, triangular + sinc +
  tapers, ULA, ring, circular aperture off-frequency; isotropic total power exact vs closed form
  (2e-3).
- FFT (`FftCoreTest`): bank = FFT on its grid, finer bank = zero padding, bank peaks at any tone
  frequency, bad values rejected, window metrics.
- Scene (`SceneCoreTest`): narwal placement to 0.01 m, kinematics vs hand calc and finite
  differences, t0 propagation, range equation by hand, Swerling means, unit noise, eclipse
  fraction, phase −4πR/λ (vs the ref formula's drift), fractional delay vs analytic LFM, channel
  phases, bad values rejected.
- Doppler (`DopplerCoreTest`): axis fix (N = 8 and 7), zero-padding stops and interpolation,
  noise at unit power after every stage, gains through the chain (none / Chebyshev), default
  scenario folding and errors, acceleration centroid, stage switches, fast-time Doppler shift,
  timing.
- App smoke tests (`AppSmokeTest`, `ArrayAppSmokeTest`, `FftAppSmokeTest`, `DopplerAppSmokeTest`): build the app hidden,
  drive it through its public methods (presets, tabs, sliders), check results and timings.

## Rules of thumb
- Don't name test helper methods `run` (sealed in `matlab.unittest`).
- Snapshot tests need an awake display ([[matlab-mcp]]).
- Noise uses seeded `randn` (no Communications Toolbox, so no `awgn`).
