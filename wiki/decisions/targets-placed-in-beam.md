---
status: superseded
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/targetSchema.m, +core/+scene/config.m, +core/+scene/makeTarget.m]
tags: [decision, targets, beam]
---
# Targets are placed in the beam by range and azimuth offset

- **Decided:** 2026-11-28. Blaine: added targets always default to the same angle, which aligns
  them in the beam, with an input to offset each by a definable azimuth (e.g. +0.4° or −1.2°).
- **Implementation (Claude):** a target's t = 0 position is `range_m`, `azOffset_deg` (from the
  beam centre `beamAz_deg`) and `el_deg`, relative to the ownship's body axes at t = 0; ENU
  position is derived (`cfg.tgt(k).pos0`). Velocity and acceleration are absolute ENU.
  Consequence: moving or turning the ownship's initial state carries the targets with the beam.
  The UI (M2) will also show and accept ENU positions, converting back.
- **Default beam:** 20° right of the nose = narwal_acc Target 1's azimuth (GetParams
  `command.steering_angle_deg` = target 1 azimuth); 60 nmi reproduces narwal_acc's startEnu to
  0.01 m (t01). Three targets with offsets 0, 0, −1.2 sit at 20, 20, 18.8° (t06).
- Targets drift apart in angle as t0 advances; that is physics, shown in the read-outs.

**Superseded 2026-12-01** (Blaine): target azimuth and elevation are now offsets from the ownship
heading θ and pitch φ, independent of the beam; see [[doppler-filter-revisions]] (eighth round).
