---
status: active
updated: 2026-12-07
verified: 2026-12-07
files: [+core/+beam/jdl.m, +core/+beam/config.m, +core/+beam/cellResponse.m, tests/BeamCoreTest.m]
tags: [decision, stap, jdl]
---
# JDL: one localized processing region per output beam

**Choice (Blaine, 2026-12-07):** each output beam gets its own LPR: `jdlAngBins` (3) beams one
DFT beamwidth apart **centred on that output beam**. The angle cut's scan does the same for every
steering angle.

**Why:** `ref/JdlStap.m` centres one LPR on the steering angle for every output beam. With 5
output beams and 3 LPR beams (GetParams), beams outside the LPR are orthogonal to all of it:
steering norm 2.5e-16 of the others (BeamCoreTest b01), so their AMF is 0/0 and shows noise,
never a target. Blaine's main sim has the same setup.

**Alternatives considered:** make the LPR as wide as the output fan (more weights, more
training needed); show only the beams inside the LPR. Both rejected for the per-beam LPR
(standard JDL, Wang & Cai 1994).

**Cost:** one JDL pass per output beam (~0.65 s each, 2026-12-07); the app computes only the
beams its targets need and caches them. With one LPR for every beam the code reproduces the
reference class (4.6e-13, b01).
