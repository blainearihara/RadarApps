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

## Signal-chain layout (App 4 on, Blaine 2026-11-28; [[signal-chain-app-base]])
- Top bar with the key variable (carrier f_c and λ) and stage switches; left accordion of
  grouped panels (waveform · processing · kinematics · simulation); scenario beside the processed
  map; cuts in tabs below.
- **Every slider is discrete** (snaps to the schema `step`), always paired with a box.
- Stage on/off checkboxes to see each stage's effect; Max | Mean toggle for combining channels.
- (2026-11-29) Section order: Simulation, Antenna, Waveform, Signal processing, Kinematics.
  Opening a section switches the main figures to that section's view.
- (2026-11-29) Range–Doppler maps: **range rate across, range up from 0**; 2D image or 3D surface
  (shading interp) toggle; markers truth = white square, measured = filled red circle, with a legend.
- (2026-11-29) **Global Plot dimension (2D | 3D) and Plot scale (dB | linear)** toggles apply to
  every plot that has both forms; plots with one form keep it. **Grid + minor grid on every plot,
  every plot zoomable.** Antenna figures follow APE's tab set: geometry, element pattern, u-v,
  array pattern (2D = az cut above el cut, ±180°).
- (2026-11-29) **Fixed scales:** axis limits are held (grow-only) while parameters change, so
  plots don't jump; a **Rescale plots** button refits; a look change (dimension, scale, unit)
  refits. **Global distance unit (km | nmi)** in the top bar for every range/position plot and
  control. Per-object settings live in **collapsible sub-panels** (Ownship, Target k); target
  truth markers use the target's scenario colour.

## Rendering costs measured (2026-11-28, App 4)
- Minor grid on a 3-D uiaxes: ~50 ms per frame (measured 2026-11-28); Blaine then asked for minor
  grids on every plot (2026-11-29), so they are back. WordWrap on labels ~14 ms each.
- Changing titles, legends and colour limits every update forces axes re-layout: keep titles
  static (dynamic text as an in-axes `text`), avoid legends on fast-updating axes, step CLim.

- (2026-11-30) The app never sets a slider's thumb while it is being dragged (it stops the drag).

## Rejected or removed (don't propose again without a new reason)
- **Scene zoom selector (Scene / Ownship / Target k)** in App 4 — removed 2026-11-29; the legend
  identifies objects and the axes zoom instead.
- **Showing Re and Im at once** — cluttered (v1).
- **A slider for lag τ** — confusing; Blaine imagined sliding *time* (2026-11-20).
- **Numeric x axis on the receiver/product lanes** once they show the echo moving through the
  filter — it lost meaning (2026-11-20).
- **The purple transmitted-pulse overlay and a slider starting at −T** — "really confused";
  removed 2026-11-23 ([[mfe-time-convention]]).
- **A separate pulse panel** — folded into the plot tabs (2026-11-23).
- **PRF as a dropdown of GetParams looks** — replaced by slider + box (2026-11-20).
