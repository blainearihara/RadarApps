---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [apps/MatchedFilterExplorer.m, +core/matchedFilter.m]
tags: [decision, matched-filter, time]
---
# MFE time convention: t = 0 at transmit start, R = c·t/2

- **Decided:** 2026-11-23 (two steps on the same day).
- **History:**
  1. Earlier: slider = time since transmit with the filter's latency included, so a peak came T
     after its echo started arriving (two markers: arrival and peak at t_k + T).
  2. 2026-11-23 (Blaine): t = 0 at transmit start, filter latency removed, so the peak is at
     t_k = 2R/c. A purple **transmitted pulse** was drawn and the slider pre-rolled from −T so you
     could watch it enter the filter.
  3. Same evening, Blaine: "I'm really confused about the purple transmitted pulse, can we do away
     with that?" and why the slider couldn't start at 0. Nothing in the physics needed either, so
     both were removed: slider 0 … PRI, output axis from 0, no overlay.
- **Now:** R = c·t/2 everywhere ([[units-and-time]]).
- **Don't reintroduce** the transmitted-pulse overlay or a negative-time pre-roll without a new
  reason and Blaine's OK.
