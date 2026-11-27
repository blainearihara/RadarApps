---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/defaultParams.m, +core/getParamsDefaults.m, +core/paramSchema.m, ref/GetParams.m]
tags: [decision, matched-filter, defaults]
---
# MFE defaults copied from ref/GetParams.m

- **Decided:** 2026-11-19.
- **Choice:** use GetParams waveform/sigproc values where possible, copied into
  `+core/getParamsDefaults.m` / `defaultParams.m` with comments citing the GetParams field.
- **Why copied, not called:** GetParams depends on functions not in ref/ (`narwal_acc`, `Platform`,
  `Target`, `calcPdPfa`, `cf`, …), so it can't run here ([[getparams]]).
- **Values used:** PRF 580–820 Hz (9 looks), duty 0.15, B 0.5 MHz, fs 2B (in GetParams), TANNLFM
  a = 0.5, g = 1.5, up-chirp, pc_taper Chebyshev (`chebwin(n,60)`), RF 470–550 MHz.
- NLFM default (a, g) = (0.5, 1.5) per GetParams (~−22 dB PSLR). Power-law NLFM: not exposed.
- Later (2026-11-20) the PRF dropdown of looks became a free slider + box ([[ui-style]]).
