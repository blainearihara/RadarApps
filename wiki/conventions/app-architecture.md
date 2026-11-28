---
status: active
updated: 2026-11-28
verified: 2026-11-27
files: [+ui/TeachingAppBase.m, +core/paramSchema.m, +core/+array/paramSchema.m, +core/+fft/paramSchema.m, setupPaths.m, runTests.m]
tags: [convention, architecture]
---
# App architecture

The rules are in `CLAUDE.md` §5. This page records the reasons and the details.

## Folder layout (approved 2026-11-19)
`apps/` (apps + companion scripts) · `+core/` (App 1 math), `+core/+array/`, `+core/+fft/` (one
package per later app) · `+ui/` (shared UI classes) · `tests/` · `scripts/` (snapshots, profiling,
doc numbers; each finds the repo root one level up) · `ref/` (Blaine's code, read-only) ·
`out/` (generated, gitignored) · `docs/` (guides, images) · `wiki/`.

## Why UIs are code, not App Designer
`.mlapp` files are binary: Claude can't diff or edit them reliably ([[no-app-designer]]).
Each app is a `classdef` subclass of `ui.TeachingAppBase` building `uifigure` + `uigridlayout` +
`uiaxes` in code.

- Since 2026-11-28: `+core/+scene/` is shared by the signal-chain apps (motion model, datacube;
  [[scene-core]]); `+core/+doppler/` is App 4's package.

## Parameters: schema → defaults → validate
- App 4 on: rows built by `core.scene.schemaTable` with an extra **`step`** column (sliders snap
  to discrete steps, Blaine 2026-11-28) and a `source` column; targets have their own schema.
- `paramSchema` is a cell table: name, unit, default, min, max, choices, group, description.
  Numeric values are range-checked, char values checked against choices, logicals must be
  true/false. Group names drive which work a change triggers.
- `defaultParams` reads the schema. `validateParams` checks consistency (e.g. pulse fits the
  PRI, N within limits) and returns derived quantities for display. No magic numbers elsewhere.
- Where a default comes from `ref/GetParams.m`, the schema comment cites the GetParams field
  ([[mfe-defaults-from-getparams]]).

## The live-update pattern (the reason the apps feel smooth)
- `applyParams(newP, changed)`: recompute expensive things **once** into `app.Cache` — and only
  what the changed group needs (e.g. MFE: display-group params rebuild display arrays only; scene
  changes skip `pulseMetrics`).
- Slider moves (`ValueChangingFcn` while dragging, `ValueChangedFcn` on release) only index the
  cache and set `XData`/`YData` of handles created once. Never `plot`/`cla` in callbacks.
- Set graphics/controls only when the value actually changed (MFE helpers `sset`/`setX`);
  rebuild legends only when their entries change; defer tables until a drag ends.
- `Interruptible off` + `BusyAction cancel` on sliders drops drag events while a recompute runs,
  so the slider stays under the mouse.
- Hidden tabs redraw only when selected (`Stale` flags).
- Target ~30 updates/s. If too slow, show fewer points (e.g. APE drag mode 2° grid), don't compute
  less. Measured rates are on each app page.

## Headless / scriptable
- Constructor option `'Visible','off'` → `Headless = true`, errors are rethrown (tests see them).
- Base API: `setParam`, `setParams`, `setLag`, `snapshot(png)` (uses `exportapp`; works for hidden
  figures), `close`, `timeLagUpdates`. Each app adds its own (presets, `showTab`, …).
- Tests and the snapshot scripts in `scripts/` drive apps only through these methods.

## Physics in comments
Every computation in `+core` carries its equation and units in a comment.
