---
status: active
updated: 2026-11-27
verified: 2026-11-19
files: [ref/WaveformGenerator.m, +core/makeWaveform.m, +core/nlfmPresets.m, tests/WaveformTest.m]
tags: [concept, waveform, nlfm]
---
# LFM and Blaine's tangent NLFM

- **LFM:** instantaneous frequency sweeps −B/2 … +B/2 linearly over T. Down-chirp = negated B.
- **Tangent NLFM (TANNLFM)**, from `ref/WaveformGenerator.m` ([[waveform-generator]]):
  f(t) = (B/2)·[a·tan(2g·t/T)/tan(g) + (1 − a)·2t/T], t centred on the pulse;
  a ∈ [0, 1] mixes tangent and linear; g ∈ (0, π/2) sets steepness. Phase via `cumtrapz`.
  Spending more time near the band edges tapers the spectrum, which lowers range sidelobes without
  a mismatched window (no SNR loss), at the cost of a wider mainlobe.
- App: *a* and *g* are slider + box pairs; presets in `core.nlfmPresets` (Blaine OK'd 2026-11-20).
  Default (0.5, 1.5) from GetParams.

## PSLR (dB), BT = 100, no window (MATLAB, milestone 1, 2026-11-19)
| a \ g | 0.8 | 1.0 | 1.2 | 1.3 | 1.4 | 1.5 |
|---|---|---|---|---|---|---|
| 0.3 | −14.6 | −15.5 | −16.7 | −17.3 | −17.7 | −16.8 |
| 0.5 | −15.7 | −17.5 | −20.7 | −23.1 | −25.3 | −22.2 |
| 0.7 | −16.9 | −20.4 | −27.0 | −29.3 | −32.4 | −31.6 |
| 0.8 | −17.6 | −22.5 | −26.1 | −25.2 | −35.3 | −32.6 |
| 0.9 | −18.3 | −24.0 | −23.9 | −34.4 | −35.8 | −42.0 |
| 1.0 | −19.2 | −23.8 | −21.1 | −32.1 | −39.4 | −44.5 |

- The surface is **not monotonic** in (a, g) — a good teaching point.
- Mainlobe width cost vs LFM: (0.5,1.5) ×1.57, (0.7,1.4) ×1.58, (0.9,1.3) ×1.56, (0.9,1.5) ×2.95.
