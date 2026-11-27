---
status: active
updated: 2026-11-27
verified: never
files: [+core/+array/gratingLobes.m]
tags: [concept, array, grating-lobes]
---
# Grating lobes

- In sine space (u, v) the array factor of a periodic lattice repeats on the reciprocal lattice;
  steering shifts the whole pattern. Grating lobes appear when a repeat enters the visible circle
  u² + v² ≤ 1.
- Rule of thumb for a rectangular lattice (theory, not app-measured): no grating lobe for scan
  angle θ₀ if d/λ < 1/(1 + |sin θ₀|) — so λ/2 is safe to 90°, 1 λ only at broadside.
- A grating lobe can be **stronger** than the steered beam when the element pattern favours it:
  +3.8 dB at 1 λ spacing steered 45° — which is why the app's main-beam rule picks the maximum
  nearest the commanded direction ([[array-pattern-explorer]]).
- `gl.az/el/D_dbi/rel_db` per visible lobe; drawn as red markers, cut triangles and a u–v trail.
- Triangular lattices push grating lobes further out for the same element density.
