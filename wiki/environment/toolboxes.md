---
status: active
updated: 2026-11-27
verified: 2026-11-19
files: [scripts/envCheck.m]
tags: [environment, matlab]
---
# Toolboxes on Blaine's Mac

MATLAB R2026b (`/Applications/MATLAB_R2026b.app`). Installed (2026-11-19, `scripts/envCheck.m`):
Signal Processing, Phased Array System, Radar, DSP System, Parallel Computing, Statistics and
Machine Learning. **Not installed:** Communications Toolbox (no `awgn`; noise via seeded `randn`).

README minimum: R2023b; apps need Signal Processing (windows); Phased Array only for the array
tests. Companion scripts use plain MATLAB. APE sets slider steps only on versions that support it.
