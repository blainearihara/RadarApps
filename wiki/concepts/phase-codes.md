---
status: active
updated: 2026-11-27
verified: never
files: [+core/phaseCode.m, tests/SnrDopplerCodeTest.m]
tags: [concept, phase-code]
---
# Phase codes (Barker, Frank)

- `core.phaseCode`: Barker (e.g. 13) and Frank codes. Chip width 1/B; T = N/B, so for phase codes
  T is set by the code length (validateParams uses an effective T; the user's T is kept for when
  you switch back) and the PRF slider changes the duty factor instead.
- Barker-13: peak sidelobe exactly 1/13 of the peak (−22.3 dB) — tested (test 12).
- Passband view of phase codes: the envelope identity is approximate at sharp chip transitions
  (wide chip spectrum), max error ~4% at fc = 2B.
- Frank code property values: *unverified* here; read them from `SnrDopplerCodeTest` before quoting.
