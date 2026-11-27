---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [.gitignore]
tags: [environment, git]
---
# Git and the desktop-app shell

- Repo: private `github.com/blainearihara/RadarApps`, local clone `~/Documents/ClaudeProjects/RadarApps`.
- Commit as `Blaine Arihara` (email from the previous commit), messages ending with the session's
  Co-Authored-By line.
- **Pushing:** Claude's shell on the Mac is blocked from `git push` (403). Ask Blaine to run
  `git push` in Terminal. (Earlier sessions pushed via a git bundle and Claude's workspace; that
  route needs repo access that isn't granted — don't rely on it.)
- **Delete permission:** in the desktop-app shell, deletion is off by default, and git deletes its
  own lock files, so commits leave `.lock` files without it. Request delete permission for
  `ClaudeProjects` once per session before committing.
- `device_commit_files` may write a stale cached copy when re-committing the same staged path:
  copy to a **new** file name before each commit, then check the device copy.
- iCloud "cloud-only" files can't be read from the shell (`Resource deadlock avoided`, or a 0-byte
  copy). Staging them downloads them; then the shell can copy them.
- `.gitignore`: `out/`, `scripts/out/`, `*.asv`, `*.mat`, `.DS_Store`, `ref/*` except
  `WaveformGenerator.m`, `.obsidian/`.
