---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/MatchedFilterExplorer.m, +core/slidingFrame.m]
tags: [decision, matched-filter]
---
# MFE: the filter stays fixed; echoes slide through it

- **Decided:** 2026-11-19 (v1), refined 2026-11-20.
- **Choice:** the matched filter is drawn as a fixed tapped delay line; the received signal moves
  through it as **time** advances. The product of taps and signal, and the output so far, update
  with it.
- **Why:** Blaine found a lag (τ) slider confusing; he imagined sliding time, with the return
  signal moving past a filter fixed on screen (2026-11-20). This is also how a real FIR filter
  works, and it explains why the echo looks time-reversed relative to the filter.
- **Alternatives:** the textbook "flip the template and slide it over a fixed signal" view
  (v1 draft). `core.slidingFrame` still computes both views.
