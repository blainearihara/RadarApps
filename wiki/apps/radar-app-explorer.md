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

Status: **M0 branch, M1 core (beamforming + clutter) and M3 UI done (2026-12-07).** Next: presets
(one teaching point each), README section, guide. No companion script (Blaine).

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
- Decisions 2026-12-07: JDL's 3 LPR beams centred on **each** output beam ([[jdl-lpr-per-beam]]);
  JDL guard cells default **6** (GetParams 2 self-nulls the target); output beams **half a 3-dB
  beamwidth apart** (in azimuth, measured on the conventional beam); heavy updates (clutter,
  STAP) on slider **release**, not while dragging.

## Layout (M3)
- Simulation panel: Beamforming on/off (beside PC and DF), Ground clutter on/off, γ, flat earth.
- Signal processing panel: Beamforming subhead: method dropdown, output beams, STAP statistic
  (AMF | ACE); one sub-panel per method, only the selected method's shown (Conventional and
  MVDR: taper, MVDR loading; Multi-bin; JDL); read-out (weights, beams, 3-dB width, computed
  beams and time, clutter, subarray field of view).
- Above the map: Conventional | MVDR | Multi-bin | JDL toggle (same parameter as the dropdown).
  Map title: method, beam k of n at az, statistic; 0 dB = the noise power (beamforming on);
  Combine-over-channel toggles are disabled while beamforming is on.
- Bottom tab **Angle cut**: left axis = the method's output steered across azimuth at the
  selected target's peak cell (map scale), right axis = adapted pattern of the map's beam (dB re
  peak); ▼ output beams (filled = map's), truth az dashed red, JDL processing region shaded.
  Span toggle: Subarray view (default, the subarray's 3-dB field of view: no grating lobes of
  the 4-element channel spacing) | Full ±90°. Drawn only when the tab is shown.
- Caching: clutter keyed on waveform/antenna/clutter settings, seed and the ownship's altitude,
  velocity and attitude at the CPI start (not horizontal position); each method's output keyed
  on the cube version and its own settings (JDL adds only missing beams). Drags that need clutter
  or STAP show "Release the slider to update" (status line).
- API: `showTab('angle')`, `angleCut()`, `setParam('bfMethod', ...)` etc.

## Design (M1) — code map
- `core.radar.paramSchema` = Doppler schema + clutter rows (clutterOn, clutterGamma_db −10,
  flatEarth) + beamforming rows (bfOn, bfMethod 'jdl' (GetParams jdlstap), numBeams 5, bfTaper
  none, mvdrLoad 1e-3, mb* 3/90/2/450/1, jdl* 3/5/60/2/0.3, bfStat AMF|ACE).
- `core.radar.simulate` → cube (targets + `core.radar.clutter` + noise) → PC → DF →
  `core.radar.mapAndMeasure` (beam nearest each target; expected peak = pre-BF expected +
  ideal untapered beam gain toward the target, so peak − expected = the method's loss).
- `core.beam.config`: output beams half a 3-dB beamwidth apart (θ3 = 1.87° at 20°: beams
  18.13 … 21.87°, BeamCoreTest b05); JDL LPR beams one DFT beamwidth (du = λ/(Nc·d_ch)) apart
  around each output beam;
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
- **JDL outer beams were empty** with one LPR around the steering angle (ref/JdlStap): beams
  outside it have steering norm 2.5e-16 (b01), AMF = 0/0. Same in Blaine's main sim. Fixed here
  by [[jdl-lpr-per-beam]]; a target in beam 4 now peaks at 19.1 dB (exp 18.0) (b08).
- **JDL self-nulls the target with 2 guard cells:** the compressed NLFM + Chebyshev pulse is
  −3 dB at ±3.5 samples, so training cells 3–6 samples away hold the target at 15–20 dB. Peak
  13.7 dB vs 21.1 expected (guard 2), 18.5 (4), 21.2 (6) → default 6 (Blaine). A strong target
  (38 dB) still loses 13.5 dB with 6 guards: its range sidelobes reach the training cells.
- With 6 guards JDL's noise mean rises to 1.67 (+2.2 dB) and its near-range clutter maximum to
  37.8 dB (17.7 with 2): with 2 guards the training overlapped the cell's own range-correlated
  noise and clutter, which nulled part of both.
- Training cells are correlated over the compressed pulse, so STAP AMF noise means sit above 1
  (multi-bin 1.35, JDL 1.0; unloaded multi-bin 5.9).
- MVDR's single CPI-wide covariance costs 12 dB of white-noise gain against clutter from all angles.
- Multi-bin leaves 54–62 dB residue inside 50 km (450-cell training spans 67 km where the ridge
  moves), clean beyond 72 km; JDL ≤ 18 dB everywhere — Blaine's own header note, reproduced.
- Subarrays are 4 elements = 1.92 λ apart: scanning digital beams far from the beam azimuth
  finds the target at grating lobes (−44°, −10°, 59°). M3: angle cut defaults to the subarray
  field of view; JDL's scan is meaningful only inside its LPR.

## Update rates (hidden figure, 2026-12-07)
- Open: 3.0 s (clutter 1.8 s, JDL 0.67 s). Method switch, cached: 21–28 ms; first time:
  conventional 90 ms, MVDR 47 ms, multi-bin 0.73 s, JDL ~0.65 s per beam.
- t0 step with clutter cached, conventional: 156–173 ms (compute ~75–100 + drawing);
  JDL ~0.74 s (on release while dragging). Ownship speed change: 1.7 s (clutter recomputed).

## Open
- Presets with one teaching point each (e.g. JDL guard cells, strong-target self-nulling, MVDR
  vs clutter, multi-bin near range), README section, guide.
- Idea (not requested): overlay the clutter model's mainlobe-clutter ridge on the map, as
  `ref/plotClutterRangeDoppler.m` does.
