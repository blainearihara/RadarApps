---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/MatchedFilterExplorer.m, apps/MatchedFilterScript.m, +core/, tests/CoreFilterTest.m, tests/WaveformTest.m, tests/EclipseTest.m, tests/SnrDopplerCodeTest.m, tests/AppSmokeTest.m, docs/guides/MatchedFilterExplorer_Guide.md]
tags: [app, matched-filter, pulse-compression]
---
# Matched-Filter Explorer (App 1)

**Teaches:** pulse compression. The matched filter is drawn as a fixed tapped delay line; the
received echoes slide through it as the time slider moves, and the output builds up (and erases
when you move back). Controls and experiments: README "Matched-Filter Explorer" section and
`docs/guides/MatchedFilterExplorer_Guide.md`. Math: `+core/` (top level). Launch:
`setupPaths; app = MatchedFilterExplorer;`.

## What Blaine asked for (requirements)
- Selectable modulation: rectangular, LFM, NLFM (his tangent NLFM with *a*, *g*), then phase codes
  (Barker, Frank). Use his `ref/WaveformGenerator.m`, don't re-implement it ([[waveform-generator]]).
- **Fixed filter, echoes slide through it** ([[mfe-fixed-filter-sliding-echoes]]).
- Multiple targets in an editable table, with presets: resolvable / unresolved pairs, strong + weak
  sidelobe masking, eclipsed, range-ambiguous ([[eclipsing-and-range-ambiguity]]).
- Receiver eclipsing during transmit; periodic (wrapping) signal over one PRI, not zero-padded.
- Baseband and passband (scaled-carrier) views; noise toggle; Doppler.
- Re / Im shown one at a time via buttons (not both at once, to avoid clutter) — v1.
- Duty factor is a parameter (realistic duty makes the pulse tiny; zoom handles it).
- 2026-11-20: PRF as slider + box (was a GetParams look dropdown); rename "duty cycle" to
  **"duty factor"** and put it above pulse width T; NLFM *a*, *g* as slider + box (presets kept);
  the main slider is **time**, not lag τ; plots 1–2 lose their numeric x axis.
- 2026-11-21: tick labels on the time slider must not crowd at any PRF (spacing chosen from the
  slider's pixel width); more vertical room — Receiver plot alone on top (the main illustration),
  output and product as tabs below; per-target range sliders; mouse-wheel zoom/pan + Reset zoom.
- 2026-11-23: linear | dB buttons above the output; pulse panel folded into plot tabs
  (instantaneous frequency, spectrum); **no transmitted-pulse overlay, slider starts at t = 0**
  ([[mfe-time-convention]]).
- 2026-11-24: distances in km or nmi.
- 2026-11-25/26 (git log): duty, T, Doppler, B and SNR sliders; Doppler in kHz; true vs measured
  peak lines with separate labels; zoomable f(t)/spectrum, later combined into one tab; stepped
  sliders.

## Layout (current)
Left: controls. Right, top to bottom: **Receiver** plot (filter lane at +1.2, signal lane at −1.2)
| tab group [Matched-filter output | Product of filter taps and signal | f(t) and spectrum] |
time slider row (2-line time/range label left of the slider, Play/Pause, Speed, Reset zoom) |
tab group [Targets | Readout] spanning the full width.

## Key behaviours
- Output normalized to the noise-free peak of a full 0 dB target, so levels, eclipse loss and
  mismatch loss read directly in dB ([[units-and-time]]).
- Parameter change → `core.simulate` + `pulseMetrics` once; slider → index the cache only.
- Rates measured with the window visible: time slider ~28–30 updates/s; dragging a target
  ~7.6/s (render-bound: 9–25 ms per changed graphics object) (2026-11-21).
- PRF / T / duty coupling: PRF slider and T box keep d (T = d/PRF); duty box keeps PRF. Phase
  codes fix T = N/B, so the PRF slider changes d.

## Defaults
GetParams look 1: PRF 820 Hz, duty 0.15, B = 0.5 MHz, LFM up-chirp, one 0 dB target at 40% of the
PRI (488 µs → 73.15 km), zoom 1, oversampling fs = 8 B (the companion script states these as the app's defaults)
([[mfe-defaults-from-getparams]]).

## Numbers and checks
See [[pulse-compression]], [[lfm-and-tangent-nlfm]], [[phase-codes]], [[range-doppler-coupling]].
Guide fix 2026-11-27: the default peak is at **488 µs** (filter latency removed), not 671 µs
(an old value from before [[mfe-time-convention]]).

## Open issues
- 5 Code Analyzer warnings (see [[roadmap]]).
