---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/MatchedFilterExplorer.m, apps/ArrayPatternExplorer.m, apps/FFTExplorer.m]
tags: [convention, ui, style]
---
# UI style

What Blaine has asked for across the three apps. New apps should start from this, and look like
the existing ones ("a similar user interface and overall style" — Blaine, FFT request).

## Patterns to reuse
- **Slider + number box pairs** for every continuous parameter (the slider shows the effect of
  sweeping a value; the box takes an exact value). Layout: label line, then sub-grid
  [slider | 70 px box]. Presets may stay as dropdowns next to them.
- **Linked parameters** update each other (MFE d = T·PRF; FFT fs ↔ Δt, spacing ↔ M). Say in the
  label/tooltip what is held fixed.
- **Related controls sit together**, in the order of the physics (e.g. duty factor above T).
- **Tab groups** to give the main plots vertical room: one always-visible "main illustration"
  plot, secondary plots as tabs beneath it; tables/readouts as tabs at the bottom.
- **Presets**, each demonstrating one teaching point, named after that point.
- **Mouse-wheel zoom and drag-pan** on plots, with a **Reset zoom** button; zoom survives
  ordinary updates and resets only when the natural window changes.
- **Slider ticks** spaced from the slider's pixel width (1/2/5 × 10^k), recomputed on resize, so
  labels never crowd.
- **Readouts** with units, next to what they describe; true vs measured values labelled
  separately when both are shown.
- State buttons for mutually exclusive views (Re | Im, Linear | dB) instead of drawing both.
- Display units chosen in the app (km / nmi), converted at one point.
- Angle or value boxes beside important sliders (APE steering) and a one-click reset to the
  natural state (Broadside, Reset).

## Rejected or removed (don't propose again without a new reason)
- **Showing Re and Im at once** — cluttered (v1).
- **A slider for lag τ** — confusing; Blaine imagined sliding *time* (2026-11-20).
- **Numeric x axis on the receiver/product lanes** once they show the echo moving through the
  filter — it lost meaning (2026-11-20).
- **The purple transmitted-pulse overlay and a slider starting at −T** — "really confused";
  removed 2026-11-23 ([[mfe-time-convention]]).
- **A separate pulse panel** — folded into the plot tabs (2026-11-23).
- **PRF as a dropdown of GetParams looks** — replaced by slider + box (2026-11-20).
