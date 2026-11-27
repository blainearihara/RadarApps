---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/makeWindow.m, +core/makeWaveform.m]
tags: [decision, matched-filter, windows]
---
# MFE: offer window placement on receive or transmit

- **Decided:** 2026-11-19.
- **Choice:** a control offers both — receive filter only (mismatched filter, the usual radar
  practice) and transmit pulse (what `ref/WaveformGenerator.m` does).
- **Why:** the ref generator applies the window on transmit, so its matched filter is matched to a
  tapered pulse; showing both makes the loss/sidelobe trade-off visible. Numbers in
  [[windows-and-mismatch-loss]].
