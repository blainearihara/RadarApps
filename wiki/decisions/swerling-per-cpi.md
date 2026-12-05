---
status: active
updated: 2026-12-05
verified: 2026-11-28
files: [+core/+scene/swerling.m, ref/utils/calcPdPfa.m, ref/utils/verify_calcPdPfa.m]
tags: [decision, swerling, rcs]
---
# Swerling: one draw per CPI (Blaine's calcPdPfa convention)

- **Decided:** 2026-11-28, Blaine: follow `ref/utils/calcPdPfa.m` (vetted against MATLAB's
  `shnidman`) and match `verify_calcPdPfa.m`.
- The CPI is the unit. RCS is constant across the pulses of a CPI for every model; 1/3 hold it
  across the CPIs of a look, 2/4 decorrelate it CPI to CPI. A single-CPI scene draws one factor.
- Distribution: F = −ln U (exponential power, mean 1) for models 1–4; 0 → F = 1. Models 3/4 use
  the exponential too, as the verify file does (t08: means 1.004, 0.999, 1.004, 0.995).
- UI (2026-11-28): model dropdown + **Randomize RCS draw** button; draws use their own seed
  `rcsSeed` (noise keeps `seed`).
- **Rejected:** textbook pulse-to-pulse decorrelation for 2/4 inside the CPI; chi-square-4
  (mean-1) draws for 3/4; `ref/SwerlingFactor.m` (its 3/4 branch has mean 0.56).

- **2026-12-05 (Blaine):** the Swerling model and the RCS draw are per target (each target's own
  model and seed), see [[doppler-filter-revisions-2]]. The one-draw-per-CPI rule is unchanged.
