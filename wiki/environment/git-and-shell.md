---
status: active
updated: 2026-12-06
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
  This hits git too: after a few idle days `.git/logs/HEAD` and `.git/logs/refs/heads/main` were
  evicted and `git commit` failed with "unable to append to '.git/logs/HEAD': Resource deadlock
  avoided" (2026-12-05). Fix: `device_stage_files` on both files (hydrates them), remove the
  leftover `.lock` files, commit again.
  By 2026-12-06 about 310 repo files had been evicted (226 git objects, `refs/heads/main`,
  `wiki/index.md`, `wiki/log.md`, code): `git status` said "your current branch appears to be
  broken". Faster fix than staging 50 at a time: read every file on the Mac through MATLAB,
  `system('cd ~/Documents/ClaudeProjects/RadarApps && brctl download . ; find . -type f
  -not -path "./ref/*" -print0 | xargs -0 cat > /dev/null')` (the MCP call timed out at 140 s
  but finished; all files were back a minute later). Lasting fix is Blaine's: turn off
  "Optimize Mac Storage" or keep repos outside iCloud-synced Documents (see [[roadmap]]).
- `.gitignore`: `out/`, `scripts/out/`, `*.asv`, `*.mat`, `.DS_Store`, `ref/*` except
  `WaveformGenerator.m`, `.obsidian/`.
