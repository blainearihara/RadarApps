---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/+fft/filterBank.m, +core/+fft/dftBin.m, apps/FFTExplorer.m]
tags: [decision, fft]
---
# FFT Explorer: the DFT taught first as a filter bank

- **Decided:** 2026-11-27 (v3), Blaine's direction after the first version.
- **Choice:** the default transform is a **DFT filter bank**: M correlators at frequencies the user
  places (from, to, spacing ↔ count). The FFT is shown as the fast algorithm for one particular
  bank (spacing fs/N over 0 … fs), selectable as the second method.
- **Why:** it is how the DFT is best understood (each output = signal × complex sinusoid, summed),
  and it makes zero padding (finer bank), missed tones (coarser bank), zooming (narrow fine bank)
  and cost (M·N vs (N/2)log₂N) visible as consequences of where the filters sit.
- **Also decided:** "number of samples per second" in Blaine's request was read as the sample
  interval Δt = 1/fs (linked to fs). Claude flagged this reading; no correction came.
- Sets up the Doppler app: Doppler filtering is this bank applied across pulses ([[doppler-filter-app]]).
