---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/]
tags: [decision, architecture]
---
# Build UIs in code, never App Designer (.mlapp)

- **Decided:** 2026-11-19 (v1 framework, Blaine approved).
- **Choice:** each app is a `classdef` around `uifigure` + `uigridlayout` + `uiaxes`.
- **Why:** `.mlapp` files are binary; Claude can't diff or edit them as text, and git can't show
  changes. Code UIs also let tests drive the app headless ([[app-architecture]]).
- **Alternative rejected:** App Designer. If App Designer ever seems necessary, ask Blaine first.
