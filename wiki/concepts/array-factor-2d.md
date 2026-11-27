---
status: active
updated: 2026-11-27
verified: 2026-11-21
files: [+core/+array/arrayFactor.m, +core/+array/elementPattern.m, +core/+array/simulate.m, +core/+array/patternMetrics.m]
tags: [concept, array]
---
# The 2-D array factor and directivity

- Geometry in the y–z plane facing +x ([[units-and-time]]). AF(u) = Σ w_n exp(j k r_n·u); steering
  weights w_n = exp(−j k r_n·u_0) times taper; toolbox `Weights` = conj(w).
- Fast evaluation: AF over unique y and unique z coordinates, AF = sum((Ey·W).*Ez, 2) → M·Ny·Nz
  work (ring arrays: direct sum).
- Total pattern = element pattern × AF. Element responses are **field** patterns as in the toolbox:
  cosine = cos(az)^m cos(el)^n, zero for |az| > 90°; sinc uses sin(Ks)/(Ks) (toolbox form), not
  MATLAB's `sinc` (which is sin(πx)/(πx)) — see [[array-ref-functions]].
- **Directivity (dBi):** peak intensity over average over the sphere. Total power from a
  front-hemisphere quadrature (rings around +x, ~8 samples per beamwidth); the back hemisphere is
  folded in because AF(u) = AF(mirror u) when all x = 0. Isotropic case exact vs closed form
  (2e-3).
- Steering an array of directive elements pulls the beam toward broadside: 8×8, cos², steered −30°
  → beam at −28.45°, 22.88 dBi (toolbox 22.88) (2026-11-21).
- Scan loss: compared against the broadside reference.
