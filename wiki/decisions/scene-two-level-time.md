---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [+core/+scene/trajectory.m, +core/+scene/propagate.m, +core/+scene/losKinematics.m]
tags: [decision, motion-model, time]
---
# Two time scales: scene time t0, then pulse by pulse across the CPI

- **Decided:** 2026-11-28, Blaine (after Claude's first "longer track" idea was unclear to him).
- **Scene level:** a slider `t0_s` (0–30 s, 0.2 s steps) moves every object forward from its
  t = 0 state with constant ENU acceleration. Where it stops is the truth state and the moment
  the single CPI starts transmitting.
- **CPI level:** pulse n is sent at t_n = t0 + n·PRI; ownship-relative LOS kinematics (R, Ṙ,
  az, el, u) at every t_n give the temporal and spatial steering for the cube (stop-and-hop:
  range at the transmit time).
- **Inputs are the t = 0 state** (Blaine): editing a kinematic input while the slider is at
  e.g. 2 s keeps the slider at 2 s and the scene shows the propagation to 2 s from the new
  initial conditions. Every object (ownship included) has ENU position, velocity and acceleration.
- **Truth reference:** the CPI centre t_c = t0 + (N−1)/2·PRI (midpoint of the pulse times);
  measured errors use truth at t_c (t04 checks t0 propagation, d06 that the Doppler centroid of
  an accelerating target is f_d(t_c)).
- **Scope:** one CPI. Consecutive CPIs over different PRFs in a dwell, then dwell-to-dwell track
  updates, come later (Blaine).
- **Rejected:** Claude's first proposal, a t0 slider over a long (0–120 s) track drawn in the
  scene, framed as a way to see the CPI move along it; Blaine wants single-CPI focus now.
