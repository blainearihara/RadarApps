---
status: stub
updated: 2026-11-27
verified: never
files: [ref/DopplerFilter.m]
tags: [app, doppler, planned]
---
# Doppler filtering app (App 4, planned)

Blaine's plan: a Doppler filtering teaching app **after** [[fft-explorer]], based on his own
`ref/DopplerFilter.m` (added 2026-11-27). Nothing is designed yet.

Before proposing a design, read:
- [[doppler-filter]] — the ref class's interface and two confirmed issues (axis double-shift,
  FFT length vs axis length). The app must not inherit them silently; ask Blaine how to handle.
- [[fft-explorer]] and [[dft-as-filter-bank]] — Doppler filtering is the DFT across pulses, so the
  new app can build on that vocabulary (filter bank, windows, scalloping, processing gain).
- [[app-architecture]], [[ui-style]], [[companion-scripts]] — the standards every app meets.

Ideas from the original series plan that overlap: Doppler / blind-speed explorer.
