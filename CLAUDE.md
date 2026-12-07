# RadarApps — rules for Claude

Read this file first in every session. It holds the **rules**: how to work in this repo and keep
its wiki. The **knowledge** (what was decided and why, conventions in detail, status, verified
numbers, lessons learned) lives in `wiki/`. Blaine (the owner) should never have to repeat a
requirement, preference or lesson that is written down here or in the wiki.

The repo is a series of interactive MATLAB teaching apps for radar signal processing, each paired
with a bare-minimum math script and a guide. Apps so far: Matched-Filter Explorer, Array Pattern
Explorer, FFT Explorer, Doppler Filter Explorer (paused; see `wiki/roadmap.md`). Next: beamforming.

Change this file only with Blaine's OK. Propose the exact edit when a session shows a rule is
wrong or missing.

---

## 1. Session routine

**Start** (or when Blaine says "wiki start"):
1. Read this file, `wiki/index.md`, `wiki/roadmap.md`, and the last five log entries:
   `grep "^## \[" wiki/log.md | tail -5`.
2. Before touching an app or concept, read its wiki pages (`wiki/apps/`, `wiki/concepts/`) and
   `wiki/conventions/`.
3. Don't ask Blaine anything the wiki already answers. If the wiki is silent or unclear, ask, and
   record the answer at wrap-up.

**During:** Track everything Blaine states (requirements, preferences, decisions, rejections,
corrections) and every lesson learned (a bug's cause, a MATLAB gotcha, a number you measured).
These are what the wiki exists to carry forward.

**End** (when Blaine says "wiki wrap-up", or before finishing any session that changed code or
decisions):
1. Update every affected page: app pages, concept pages, `decisions/`, `conventions/`,
   `environment/`, and `roadmap.md` (status and next steps).
2. Add new pages to `wiki/index.md` (one line each).
3. Add an entry to `wiki/log.md`:
   `## [YYYY-MM-DD] <type> | <subject>` with type one of `session`, `ingest`, `lint`,
   `decision`. Below it, 2–6 bullets: what changed, what was decided, what's left. Use Blaine's
   local date (Los Angeles).
4. Commit the code and wiki changes (section 7), then ask Blaine to push.
5. Tell Blaine in two or three lines which pages changed.

## 2. Sources of truth

1. **Code and tests**: what the apps actually do.
2. **Blaine in the current session.**
3. **`wiki/`**: why things are the way they are, conventions, status, verified numbers.
4. **Old chats**: only for filling gaps, and attribute carefully (Claude's past suggestions are
   not Blaine's decisions unless he accepted them).

- If a wiki page disagrees with the code about what the code does, the code wins: fix the page
  and note the drift in the log.
- If the code breaks a convention or decision recorded in the wiki, don't quietly change either
  one. Point it out to Blaine and ask.
- `ref/` is Blaine's own reference code. Never modify it. Wrap or adapt it, don't re-implement
  its algorithms. Only `ref/WaveformGenerator.m` is tracked in git; everything else in `ref/` is
  local only. The wiki may describe any `ref/` function and record findings about it.

## 3. Definition of done for an app

An app is done only when all of these exist and pass:

- [ ] Core math in its own package, `+core/+<app>/` (`+core/` itself for the matched-filter app):
      `paramSchema`, `defaultParams`, `validateParams`, `simulate`, plus pure helper functions.
- [ ] `apps/<Name>Explorer.m`: a `classdef` subclass of `ui.TeachingAppBase`.
- [ ] Tests in `tests/`:
  - core tests that check results you can predict on paper or match against the toolbox, and
    print the numbers;
  - an app smoke test that runs the app with `'Visible','off'` and drives it through its public
    methods.
- [ ] `apps/<Name>Script.m`: the companion math script (section 4).
- [ ] `docs/guides/<Name>Explorer_Guide.md` and `.pdf`: a guided tour whose numbers come from a
      script, not typed by hand.
- [ ] A README section: what the app teaches, how to launch it, controls, parameters, and
      suggested experiments.
- [ ] `wiki/apps/<name>.md` plus any new `wiki/concepts/` pages.
- [ ] `setupPaths; runTests` passes in full, the companion script runs top to bottom, and
      `checkcode` reports no warnings for new files.

## 4. Companion script standard

Every app has a companion script, `apps/<Name>Script.m`. Blaine's words for what it should be:
the "rudimentary, bare-minimum style of implementation to concisely demonstrate the math that
underlies the core ideas in the application." It is for **studying** the math: concise, complete
for the app's core ideas, and transparent. `apps/FFTScript.m` is the model to follow.

- **Header:** `%% <Name>Script - the math under <App>, step by step`, followed by 3–5 comment lines:
  - it is the bare-bones companion to the app;
  - set breakpoints, or run it one section at a time;
  - the defaults match the app's defaults (name them).

  Then `clear; close all;`.
- **Section 0, Parameters:** one per line, each with a units comment. Defaults match the app.
- **One idea per section.** Sections are numbered `%%` blocks, and each title states the equation
  it computes, e.g. `%% 3. Window: w[n], then xw[n] = x[n] w[n]`.
- **Plain names that follow the textbook symbols** (`fs`, `dt`, `N`, `df`, `B`, `T`, `w`, `xw`,
  `AF`), with units in the comments. No cryptic abbreviations, no structs where a plain variable
  will do.
- **Show the idea before the shortcut.** When a loop makes the idea clearer (e.g. one DFT filter
  per pass), write the loop first, then the vectorized or library form, and check that they agree.
- **Plain MATLAB.** No toolboxes, unless the concept itself needs one (say so in the header).
- **No app machinery:** no UI, caching, input validation or parameter schema.
- **Local functions** only for the algorithm that is itself the subject (e.g. `radix2` in
  `FFTScript.m`), placed at the bottom with explanatory comments.
- **Next-to-last section, the check:** compare against the app's own `+core` (agreement to around
  1e-14) and against textbook values (e.g. Hann ENBW 1.5, scalloping −1.42 dB), and print them.
- **Last section:** a few minimal plots, no styling.
- **Keep it in step with the app:** when an app's core math changes, update its script in the same
  session and re-run it.

## 5. Architecture and code conventions

Details and the reasons behind them are in `wiki/conventions/`. The rules themselves:

- **Build the UI in code:** a `classdef` around `uifigure` + `uigridlayout` + `uiaxes`. Never use
  App Designer `.mlapp` files: they're binary and can't be diffed or edited as text.
- **Keep the math out of the UI.** `+core` functions are pure: no graphics, deterministic,
  unit-tested. The app only indexes results that were already computed.
- **All defaults and limits live in `paramSchema`** (name, unit, default, min, max, choices,
  group, description), read through `defaultParams` and checked by `validateParams`. No magic
  numbers anywhere else.
- **SI units in the code**, with unit suffixes on names (`pw_s`, `bw_hz`, `fs_hz`, `range_m`).
  Display units are converted at one point in the app (e.g. km/nmi via `app.distU()`).
- **Live updates:**
  - a parameter change recomputes once into `app.Cache`;
  - a slider move only indexes the cache and updates `XData`/`YData` of existing graphics;
  - create graphics handles once, and never call `plot` or `cla` inside a callback;
  - target about 30 updates per second at default sizes. Measure and report the rate. If it's
    too slow, show fewer points; don't compute less.
- **Every app can be driven without clicking,** using `setParam`, `setParams`, `setLag`,
  `snapshot`, `close`, plus app-specific methods (presets, `showTab`/`showPlot`, …). Tests and
  scripts use these.
- **Comment the physics** at each computation, with the equation and its units.
- **Cross-check against MathWorks toolboxes** wherever they cover the same thing (e.g. `pattern()`,
  `phased.LinearFMWaveform`), inside the tests.
- **Visual style follows the existing apps:** slider + number-box pairs, tab groups to save space,
  presets that demonstrate one teaching point each, Reset buttons, readouts with units. See
  `wiki/conventions/ui-style.md`.

## 6. Working with Blaine

- **Propose before building.** For a new app or a big change, propose the parameter schema, the
  UI layout (an ASCII sketch is fine) and the milestones, and wait for his OK.
- **Ask before any design choice the wiki hasn't settled.** Give options, with your
  recommendation first.
- **Work in milestones.** After each one, stop with a short summary and PNG snapshots. A
  milestone isn't done until its tests pass.
- **Stay in scope.** Don't fix unrelated things without asking: note them in `wiki/roadmap.md`
  instead. Don't delete files without asking.
- **Explain in plain language with actual numbers.** Blaine is learning some of these topics
  (e.g. 2-D arrays). The apps and guides are for teaching, so clarity beats completeness.

## 7. Environment and gotchas

Full list in `wiki/environment/`. The ones that bite most often:

- **Setup:** Mac with MATLAB R2026b, driven through the MathWorks MATLAB MCP server. Repo at
  `~/Documents/ClaudeProjects/RadarApps`. Tests: `setupPaths; runTests`, run in batches
  (core tests, then one smoke-test file per call): one full `runTests` call has crashed MATLAB.
- **Never run `restoredefaultpath`:** it breaks the MATLAB MCP link until MATLAB restarts.
- **Before re-running a changed `classdef`:**
  `delete(findall(groot,'Type','figure')); delete(timerfindall); clear all; rehash`.
- **The companion scripts start with `clear`,** which wipes the caller's variables. Run each one
  in its own call, or keep no loop variables around it.
- **If the Mac display is asleep,** `drawnow`/`exportapp` on a uifigure stalls for about a minute
  per frame. Take snapshots and timings only while the screen is awake.
- **Git:**
  - commit as `Blaine Arihara`, ending commit messages with the session's Co-Authored-By line;
  - Claude can't push from the Mac shell, so ask Blaine to run `git push`;
  - in the desktop-app shell, git needs delete permission on the folder (for its lock files),
    so request it once per session.

## 8. Wiki rules

Layout:

```
wiki/
  index.md      one line per page, grouped by folder
  log.md        append-only, newest at the bottom
  roadmap.md    status per app, next steps, noted-but-unfixed issues
  apps/         one page per app: purpose, features, decisions, open issues
  concepts/     the radar/DSP math, with verified numbers
  conventions/  architecture, UI style, companion scripts, testing, units & time
  decisions/    one page per significant choice: the choice, alternatives, why, date
  shared-code/  ref/ and shared core functions: interface, quirks, findings
  environment/  MATLAB/MCP/git/macOS gotchas and workarounds
  history/      retired source notes (e.g. the old MatlabApp NOTES.md), read-only
```

- **What the wiki records:** what the code can't tell a new session — why, what Blaine wants, what
  he rejected, conventions, status, lessons learned, verified numbers. Never restate code line by
  line; link to the file instead.
- **Page header** (YAML frontmatter, so Obsidian's Dataview can read it):
  `status` (active | stub | superseded), `updated`, `verified` (date the page was last checked
  against code or MATLAB, or `never`), `files` (repo paths the page describes), `tags`.
- **Every number** carries its source and date, e.g. "PSLR −13.40 dB (WaveformTest t05,
  2026-11-19)". Numbers that came from MATLAB beat numbers from memory. Mark anything not yet
  checked as *unverified*.
- **Decisions** record the alternatives that were rejected and why. Rejected ideas matter: they
  stop a later session from proposing them again (e.g. the transmitted-pulse overlay, removed as
  confusing).
- **Links:** `[[page-name]]` wikilinks by file name, one subject per page, file names in
  kebab-case.
- **Pages are never deleted.** Mark them `status: superseded` and link the replacement. `log.md`
  is append-only.
- **Keep pages short.** Split any page that grows past about 150 lines. A session should be able
  to read only what its task needs.

Commands Blaine may use:

- **"wiki start":** run section 1, Start.
- **"wiki wrap-up":** run section 1, End.
- **"wiki lint":**
  1. Report stale pages (`verified` older than the files they describe, using `git log`), orphan
     pages, broken links and missing concept pages.
  2. Re-run key numbers in MATLAB.
  3. Check every app against section 3 and every companion script against section 4.
  4. Report the findings first; fix only what Blaine approves.
