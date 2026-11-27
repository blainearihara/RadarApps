---
status: active
updated: 2026-11-27
verified: 2026-11-19
files: [+core/buildEchoes.m, +core/targetPreset.m, tests/EclipseTest.m]
tags: [concept, eclipse, ambiguity]
---
# Eclipsing and range ambiguity

- **Eclipsing:** the receiver is blanked during transmit and recovery, [0, T + t_rec) of each PRI
  (signal and noise). Because the signal is periodic over the PRI, an echo tail running past the
  PRI end is blanked too. Loss is reported as an energy fraction and in dB.
- **Range ambiguity:** delays ≥ PRI wrap into the PRI (unambiguous range c·PRI/2; 183 km at the
  default 820 Hz). A range-ambiguous target shows at its wrapped range; dragging its slider places
  it inside the PRI.
- Presets: "eclipsed target" (turns eclipse on), "range-ambiguous target".
