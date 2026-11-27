---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [ref/GetParams.m, +core/getParamsDefaults.m]
tags: [shared-code, ref, params]
---
# ref/GetParams.m (Blaine's, read-only, local only)

- `params = GetParams()` returns one struct of subsystem structs: `sim`, `waveform`, `sigproc`,
  `antenna`, `platform`, `target`, `command`, `postproc` (Pfa, Pd, M-of-N, gates), `rand`, plus
  `truth`. ~480 lines. Version history notes a 2026-10-29 update for the progressive-PDI (MPNCI)
  chain (Blaine's radar detection work, outside this repo).
- Multiple PRF "looks": `waveform` and `sigproc` are arrays indexed by look (`iPrf`), as
  [[doppler-filter]] expects.
- **Can't be called here**: it depends on `narwal_acc`, `Platform`, `Target`, `calcPdPfa`, `cf`, …
  which aren't in ref/. Values are copied into `+core/getParamsDefaults.m` with comments citing
  the field ([[mfe-defaults-from-getparams]]).
- Values used so far: PRF 580–820 Hz (9 looks), duty 0.15, B 0.5 MHz, fs 2B, TANNLFM a = 0.5
  g = 1.5, up-chirp, pc_taper Chebyshev 60 dB, RF 470–550 MHz, CPI 0.2 s per look.
