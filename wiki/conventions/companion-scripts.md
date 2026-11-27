---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/FFTScript.m, apps/MatchedFilterScript.m, apps/ArrayPatternScript.m]
tags: [convention, companion-script, study]
---
# Companion scripts

The standard is `CLAUDE.md` §4. This page records where it came from and what the three existing
scripts look like.

## Origin (2026-11-27, v3)
After seeing `FFTScript.m`, Blaine: "That's a great script — exactly the rudimentary,
bare-minimum style of implementation to concisely demonstrate the math that underlies the core
ideas in the application." He then asked for `MatchedFilterScript` and `ArrayPatternScript`, and
made the script a requirement for every app (2026-11-27, wiki planning): bare-minimum, concise and
comprehensive, making the math transparent so it can be studied.

## What the model script does (`apps/FFTScript.m`)
- §0 parameters with unit comments, defaults equal to the app's (fs 1 kHz, T 64 ms, one 1 V tone
  on bin 8 = 125 Hz).
- One section per idea, titled with its equation: sampling (dt = 1/fs, N = T fs) → signal →
  window (with S1, S2, coherent gain, ENBW) → **one DFT filter by hand** (multiply by a complex
  sinusoid and add; the cumulative sum is the phasor walk the app draws) → the DFT bank as a loop,
  then as one matrix product → FFT → … → check → minimal plots.
- The radix-2 FFT is a local function at the bottom, because the algorithm is itself the lesson.
- The check section calls `core.fft.simulate` with the same parameters and prints the error
  (~1e-14 to the app), plus textbook numbers (scalloping −1.42 dB, ENBW 1.5 for Hann).

## Status
| Script | Runs clean | checkcode | Checked vs core |
|---|---|---|---|
| `FFTScript.m` | yes (2026-11-27) | 0 | yes |
| `MatchedFilterScript.m` | yes (2026-11-27) | 0 | yes (against the newer `buildEchoes`) |
| `ArrayPatternScript.m` | yes (2026-11-27) | 0 | yes |

Audit against every bullet of `CLAUDE.md` §4: not yet done (first wiki lint).

## Gotcha
Each script starts with `clear`, so it wipes the caller's variables — run each one in its own
MATLAB call ([[matlab-mcp]]).
