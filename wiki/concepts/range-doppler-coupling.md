---
status: active
updated: 2026-11-27
verified: 2026-11-25
files: [+core/buildEchoes.m, tests/SnrDopplerCodeTest.m]
tags: [concept, doppler, matched-filter]
---
# Range–Doppler coupling (LFM)

- A Doppler shift f_d on an LFM echo moves the compressed peak in time by −f_d·T/B (earlier for
  positive f_d on an up-chirp) and lowers it by about 20log10(1 − f_d/B). Flipping the chirp
  direction reverses the shift. (Theory: phase codes are Doppler-intolerant instead — the peak collapses rather than shifts.)
- MFE README experiment #8: LFM at +20 kHz → peak moves earlier by 7.3 µs at the default
  parameters. Tested with sign (test 10); `buildEchoes` also computes each echo's actual peak
  offset (`peakShift_s`, parabolic sub-sample refinement), tested in t15 — the app draws true vs
  measured peak lines.
