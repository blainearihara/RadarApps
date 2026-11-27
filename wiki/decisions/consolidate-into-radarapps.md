---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [.gitignore, CLAUDE.md, wiki/]
tags: [decision, repo, process]
---
# One working copy (RadarApps) and a wiki for continuity

- **Decided:** 2026-11-27.
- **Before:** apps were developed in `ClaudeProjects/MatlabApp` and copied into the
  `RadarApps` git repo, so the two drifted (RadarApps ended up newer for every shared file;
  FFT Explorer was first built in MatlabApp).
- **Choice:**
  - all work happens in `ClaudeProjects/RadarApps`; MatlabApp renamed `MatlabApp_archive`.
  - private `ref/` files live in `RadarApps/ref/` but are gitignored except `WaveformGenerator.m`.
  - the wiki may describe private ref functions and findings about them (Blaine, 2026-11-27).
  - adopt the LLM-wiki pattern (Karpathy): `CLAUDE.md` = rules, `wiki/` = knowledge, so
    requirements, styles and lessons carry across sessions without being repeated.
  - Blaine reads the wiki in Obsidian (vault = `wiki/`); `.obsidian/` is gitignored.
