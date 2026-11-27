---
status: active
updated: 2026-11-27
verified: 2026-11-21
files: [ref/ComputeArrayFactor.m, ref/ComputeElementGains.m, ref/GenerateElementGains.m, ref/GetElementGains.m]
tags: [shared-code, ref, array]
---
# ref array functions (Blaine's, read-only, local only)

`ComputeArrayFactor.m`, `ComputeElementGains.m`, `GenerateElementGains.m`, `GetElementGains.m`.
Not used by the app ([[array-own-core-vs-toolbox]]) because of these findings (2026-11-21):
- `ComputeArrayFactor` mixes conventions: its steering assumes boresight along z ([0 sin cos]) but
  its pattern grid treats x as boresight.
- `ComputeElementGains` / `GenerateElementGains` sinc uses MATLAB `sinc(K s)` = sin(πKs)/(πKs);
  the toolbox uses sin(Ks)/(Ks) (`phased.internal.sincpattern`). The app's core uses the
  toolbox form.
- A 2025 chat review (Claude's suggestions, not verified here) flagged: dB→amplitude should use /20 consistently; steering phase should
  use element positions, not the spacing.
