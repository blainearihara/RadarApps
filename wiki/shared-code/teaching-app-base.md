---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+ui/TeachingAppBase.m]
tags: [shared-code, ui]
---
# ui.TeachingAppBase

Abstract base class of every app (`+ui/TeachingAppBase.m`).
- Properties: `Figure`, `P` (validated params), `Cache`, `Lag_s`, `Headless` (true when built with
  `'Visible','off'`; errors are rethrown).
- Public: `setParam(name, value)`, `setParams(struct)`, `setLag(lag_s)`, `snapshot(png)`
  (`exportapp`, works for hidden figures — `exportgraphics(ax)` on a hidden uifigure is blank),
  `timeLagUpdates(lags)` (ms per update incl. rendering), `close`, `delete`.
- Subclasses implement `applyParams(newP, changed)`, `updateLag()`, `clampLag(lag)`. Apps without
  a lag (APE) implement them as no-ops.
- Pattern: parameter change → recompute into `Cache`; lag change → index the cache, update
  `XData`/`YData` ([[app-architecture]]).
