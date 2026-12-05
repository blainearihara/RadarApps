---
status: active
updated: 2026-11-29
verified: 2026-11-29
files: [+ui/SignalChainAppBase.m, apps/DopplerFilterExplorer.m]
tags: [shared-code, ui, layout]
---
# ui.SignalChainAppBase

Layout and controls for the signal-chain apps (App 4 first; Blaine wants the series built on
it, 2026-11-28). Subclass of [[teaching-app-base]].

- `buildFrame(title, vis)`: top bar (`L.top`), left accordion (`L.left`, scrollable), scenario
  panel (`L.scene`), map panel (`L.map`), bottom tab group (`L.bottom`).
- **Views** (2026-11-29): the main row holds several views in one cell, one visible at a time
  (`addView(name)`, `showView(name)`, hook `onViewShown(name)`). `buildFrame` makes views 'scene'
  (`L.scene`) and 'rdm' (`L.map`), each full width (2026-12-05). Opening a section no longer
  switches the view (2026-12-05).
- `addSection(title, expanded, view)`: header button + content grid (label | slider | box); the
  header folds the section; opening it shows its view, and the sections of the visible view are
  highlighted.
- `addNumberBox(G, label, lim, fmt, cb, tip)`: one-row labelled box (e.g. λ linked to f_c).
- `styleAxes(ax)`: hold, box, grid and minor grid on all axes, `Layer` top; default zoom/pan/
  rotate interactions left on (Blaine 2026-11-29).
- Schema-driven controls: `addSlider(G, name, label, o)` (o: scale = SI per display unit, fmt,
  lim, box, step, target, tip; snaps to the schema `step`), `addDropdown`, `addCheck`,
  `addReadout`, `addSubhead`, `addRowGrid`. Target fields use keys `t_<name>`.
- Subclasses implement `onControl(key, valueSI, dragging)` and `schemaRows(isTarget)`; hooks
  `onViewShown(name)`, `onSubOpened(tag)`, `derivedValue(key)` (controls that show a computed
  value, e.g. target ENU; pass `o.row` = min/max/step/desc instead of a schema row).
- **Sub-panels** (2026-11-29): `addSubSection(G, title, expanded, tag, colour)` makes a
  collapsible panel inside a section (header button + its own grid); `setSubShown(sub, show,
  open)` hides or shows a whole panel (row heights set only when they change).
- **Distance unit:** `o.dist = true` on a slider makes it follow `setDistUnit('km'|'nmi')`
  (limits, step, box and the `%s` in its label are re-scaled from the SI bounds); plots read
  `app.DistU` (m per unit) and `app.DistName`.
- **Held axis limits:** `holdLim(ax, key, x, y, z)` grow-only limits per plot key (keeps a user
  zoom until growth is needed), `holdCLim(ax, key, lo, hi)`, `releaseHeld()`; `niceUp(v)` rounds
  to 1–2–5 × 10^k. Target keys are `t<k>_<name>` (was `t_<name>` with a selector).
- `syncControls()` sets controls from `app.P`, skipping those whose shown value is unchanged
  (`Shown` cache); `setEnable(keys, on)`.
- `snapshot` override: warm-up `exportapp` for hidden figures ([[matlab-mcp]]).
