---
status: active
updated: 2026-12-07
verified: 2026-12-07
files: [apps/RadarAppExplorer.m, +core/+radar/, +core/+beam/, +core/+scene/clutterCube.m, tests/BeamCoreTest.m, tests/RadarAppSmokeTest.m]
tags: [app, beamforming, stap, clutter]
---
# Radar App Explorer (App 5, in progress)

**What it is:** the one-stop app: branched 2026-12-07 from [[doppler-filter-app]] (which had grown
into motion model + IQ cube + PC + DF) and extended with ground clutter and beamforming. The
Doppler Filter Explorer stays as it was. Launch: `setupPaths; app = RadarAppExplorer;`.

Status: **M0 branch done, M1 beamforming core + clutter done (2026-12-07).** Next: M3 UI
(method selector, map per beam, Angle cut tab, read-outs, caching), then presets, README, guide.

## What Blaine asked for (2026-12-06 / 07)
- Four beamformers selectable under Signal processing: conventional, MVDR, multi-bin
  post-Doppler STAP, JDL STAP, adapted from his classes (now in `ref/`).
- All four operate on the **same input** (the cached Doppler-filtered cube), so toggling compares them.
- New bottom tab **Angle cut** beside Range cut / Doppler cut, for the selected target: both the
  response across steering angle and the adapted pattern.
- Parameters from his files and `ref/GetParams.m` (2026-12-06 version).
- Ground clutter from his `ref/GenerateClutterCube.m` (+ `plotClutterRangeDoppler.m`).
- STAP extended to the zero-padded Doppler FFT (not forced to nfft = N).
- The map shows the beam nearest the selected target.
- **No companion script** for this app (exception to CLAUDE.md §3/§4).

## Design (M1) — code map
- `core.radar.paramSchema` = Doppler schema + clutter rows (clutterOn, clutterGamma_db −10,
  flatEarth) + beamforming rows (bfOn, bfMethod 'jdl' (GetParams jdlstap), numBeams 5, bfTaper
  none, mvdrLoad 1e-3, mb* 3/90/2/450/1, jdl* 3/5/60/2/0.3, bfStat AMF|ACE).
- `core.radar.simulate` → cube (targets + `core.radar.clutter` + noise) → PC → DF →
  `core.radar.mapAndMeasure` (beam nearest each target; expected peak = pre-BF expected +
  ideal untapered beam gain toward the target, so peak − expected = the method's loss).
- `core.beam.config`: output beams one DFT beamwidth apart around the beam azimuth
  (du = λ/(Nc·d_ch), as JdlStap's LPR beams; Blaine's `SimConfig.beamAngles` not seen yet);
  STAP Doppler banks take bins s = round(nfft/N) apart (s = 2 by default: 164 → 256).
- `core.beam.process` (conventional, MVDR), `core.beam.multiBin`, `core.beam.jdl`,
  `core.beam.cellResponse` (angle cut: scan + adapted pattern, per-cell covariance built directly).
- `core.beam.steering`: channel sums S_c/√M_c of `core.scene.arrayGains`. The cube's element
  phase shifters steer every element to the beam (phase referenced to the array centre), so a
  wave from the beam azimuth is in phase on all channels; Blaine's model references each
  subarray to absolute geometry. The two differ by a fixed phase per channel, which no
  beamformer sees once its steering vector uses the same convention.
- Claude's choices: conventional weights unit-norm; MVDR output ÷ w'w (noise at 0 dB, the
  [[noise-normalized-processing]] convention; ref leaves |w'x|²); STAP outputs as in ref.
- `core.scene.clutterCube`: GenerateClutterCube on this app's grid and scale (rings of one range
  bin to the 357 km horizon, 0.25° patches, CN(0,1) per patch per CPI, FFT convolution with the
  pulse); drops patches below −60 dB per channel and the half-space behind the array when the
  element has no back lobe; no fast-time Doppler for clutter.

## Findings (BeamCoreTest, 2026-12-07) — numbers in [[stap-and-clutter]]
- **JDL outer beams are empty:** with 5 output beams and a 3-beam LPR, beams 1 and 5 are
  orthogonal to every LPR beam: steering norm 2.5e-16 (b01), AMF = 0/0 (noise-like map, no
  target). Same in Blaine's main sim (GetParams num_beams 5, jdl_num_angle_bins 3). *Open: ask Blaine.*
- **JDL self-nulls the target with 2 guard cells:** the compressed NLFM + Chebyshev pulse is
  −3 dB at ±3.5 samples, so training cells 3–6 samples away hold the target at 15–20 dB. Peak
  13.7 dB vs 21.1 expected (guard 2), 18.5 (4), 21.2 (6). *Open: default stays 2 (GetParams).*
- Training cells are correlated over the compressed pulse, so STAP AMF noise means sit above 1
  (multi-bin 1.35, JDL 1.0; unloaded multi-bin 5.9).
- MVDR's single CPI-wide covariance costs 12 dB of white-noise gain against clutter from all angles.
- Multi-bin leaves 54–62 dB residue inside 50 km (450-cell training spans 67 km where the ridge
  moves), clean beyond 72 km; JDL ≤ 18 dB everywhere — Blaine's own header note, reproduced.
- Subarrays are 4 elements = 1.92 λ apart: scanning digital beams far from the beam azimuth
  finds the target at grating lobes (−44°, −10°, 59°). M3: angle cut defaults to the subarray
  field of view; JDL's scan is meaningful only inside its LPR.

## Open
- Run time: clutter 1.6–1.8 s, multi-bin 0.6 s, JDL 0.8 s, conventional 9 ms, MVDR 17 ms
  (b06/b07, 2026-12-07). M3 plan: cache clutter by its inputs (it does not change with target
  edits, nor with t0 at constant altitude and velocity) and each method's output by its input.
