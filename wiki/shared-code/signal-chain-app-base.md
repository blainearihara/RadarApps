---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+ui/SignalChainAppBase.m, apps/DopplerFilterExplorer.m]
tags: [shared-code, ui, layout]
---
# ui.SignalChainAppBase

Layout and controls for the signal-chain apps (App 4 first; Blaine wants the series built on
it, 2026-11-28). Subclass of [[teaching-app-base]].

- `buildFrame(title, vis)`: top bar (`L.top`), left accordion (`L.left`, scrollable), scenario
  panel (`L.scene`), map panel (`L.map`), bottom tab group (`L.bottom`).
- `addSection(title, expanded)`: header button + content grid (label | slider | box); the header
  folds the section ('fit' ↔ 0 row height).
- Schema-driven controls: `addSlider(G, name, label, o)` (o: scale = SI per display unit, fmt,
  lim, box, step, target, tip; snaps to the schema `step`), `addDropdown`, `addCheck`,
  `addReadout`, `addSubhead`, `addRowGrid`. Target fields use keys `t_<name>`.
- Subclasses implement `onControl(key, valueSI, dragging)` and `schemaRows(isTarget)`; may override
  `selectedTarget()`.
- `syncControls()` sets controls from `app.P`, skipping those whose shown value is unchanged
  (`Shown` cache); `setEnable(keys, on)`.
- `snapshot` override: warm-up `exportapp` for hidden figures ([[matlab-mcp]]).
