---
status: active
updated: 2026-11-27
verified: 2026-11-19
files: [ref/WaveformGenerator.m, +core/makeWaveform.m]
tags: [shared-code, ref, waveform]
---
# ref/WaveformGenerator.m (Blaine's, read-only, published)

- Handle class; constructor takes a struct: `pulse_width_s`, `bw_hz`, `sample_freq_hz` (required),
  `prf_hz` | `pri_s`, `waveform_type` {'LFM', 'NLFM' (power law), 'TANNLFM'}, `window_type`,
  `a_tanfm`, `g_tanfm`, `up_or_down`, `nlfm_parameter`.
- Output `Waveform`: complex baseband column, sweep −B/2 … +B/2, phase reference at pulse
  **start** (t = 0), window applied to the **transmit** pulse, then normalized to unit energy
  (Σ|s|² = 1). TANNLFM formula: [[lfm-and-tangent-nlfm]].
- Used through `core.makeWaveform`, which rescales to |s| = 1 ([[units-and-time]]).

## Quirks (worked around in the wrappers; the ref is not modified)
1. ACF keeps only n lags (±n/2) though the comment says 2n−1 → far sidelobes dropped. Compute our own.
2. `NumSamples` uses ceil(T·fs) but `MatchedFilter` uses round(T·fs). Require T·fs to be an integer.
3. `MatchedFilter` is sized for linear convolution (nextpow2(PRI)) and scaled 1/sqrt(Ntx); the app
   needs circular filtering over one PRI. Not used.
4. The window is applied on transmit, so its filter is matched to a tapered pulse, not a
   receive-only mismatched window ([[mfe-window-placement]]).
5. Its windows (hamming, taylorwin, chebwin, …) need the Signal Processing Toolbox.
