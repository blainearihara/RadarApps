---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [+core/validateParams.m, +core/buildEchoes.m, +core/matchedFilter.m, apps/MatchedFilterExplorer.m]
tags: [convention, units, matched-filter]
---
# Units, time and normalization

## Units
- SI in all code, with unit suffixes (`pw_s`, `bw_hz`, `fs_hz`, `pri_s`, `range_m`, `snr_db`).
- Display units converted at one point (`app.distU()`: 1000 m per km or 1852 m per nmi).

## Matched-filter sampling
- fs = osf·B for every modulation. T is snapped to N_T = round(T·fs) samples; PRI to
  N_PRI = round(N_T/d) samples; the reported duty is N_T/N_PRI.
- Target delays are snapped to whole samples; delays ≥ PRI wrap (circular over one PRI).
- Doppler phase is continuous along each echo; per-target f_d = global f_d + the row's f_d.

## Time convention (since 2026-11-23; [[mfe-time-convention]])
- t = 0 at the **start of transmission**. The slider runs 0 … PRI.
- The output at t is y(t) with the filter's causal latency T removed (range-gate convention), so a
  target's peak sits at t_k = 2R/c and **R = c·t/2** everywhere (slider label, axis, markers).
- Internally the causal taps are h[m] = r*[N_T−1−m]; a causal output would peak (N_T−1)·dt after
  t_k. `core.matchedFilter` returns the corrected y(τ) (FFT, circular).

## Amplitude and normalization
- Pulse drawn at unit amplitude |s| = 1 (the ref generator's unit-energy output is rescaled).
- y = Σ(h·x)·dt, so a matched, unwindowed peak = a_k·T.
- The output is normalized to the noise-free peak of a full 0 dB target, not to the current
  maximum, so target levels, eclipse loss and mismatch loss read directly in dB.
- SNR: input SNR is per sample, noise bandwidth fs. Gain 10log10(T·fs) = 10log10(BT) +
  10log10(fs/B).

## Arrays
Toolbox convention, `ArrayNormal = 'x'`: array in the y–z plane facing +x; columns along y, rows
along z; u = [cos el cos az, cos el sin az, sin el]; AF(u) = Σ w_n exp(j k r_n·u); toolbox
`Weights` = conj(w). See [[array-factor-2d]].
