# NOTES — Radar teaching apps (App 1: matched-filter sliding-convolution explorer)

## Status (2026-11-19)
- Milestone 1 (core) DONE 2026-11-19: tests 1-6, 8, 11, 13.
- Milestone 2 (static app) DONE 2026-11-20: apps/MatchedFilterExplorer.m + +ui/TeachingAppBase.m,
  target + NLFM presets, AppSmokeTest. 18/18 tests pass. Snapshots: scripts/m2Snapshots.m -> out/figs/m2_*.png.
  Slider already live (ValueChanging/ValueChanged); Play/Pause + visible-figure benchmark are milestone 3.
- Milestones 3-5 remainder DONE 2026-11-20 (evening): Play/Pause + speed (timer), noise-free
  reference lines, measured/predicted SNR per target (core.snrTable), Doppler shift readout with
  verified sign, phase codes (core.phaseCode: Barker, Frank), passband view (core.passband),
  README controls/params/experiments. 24/24 tests pass (adds tests 7, 9, 10, 12, 14 passband).
  Visible-window timing (full drawnow every update): 33 ms (30/s) default, 39 ms (25/s) passband,
  after replacing the integrand `area` (51 ms/redraw) with patch+line (17 ms).
- 2026-11-21 pm (Blaine): right column = Receiver plot (own panel) | tab group [Matched-filter output |
  Product of filter taps and signal] (app.showPlot('output'|'product')) | time-slider row | Targets/
  Readout row (195 px). Time readout moved into a 2-line label left of the slider so the slider gets the
  spare width (was ~20 px on a 1260-pt window). Slider ticks: 1/2/5 x 10^k chosen from the slider's
  pixel width (updateTimeTicks), refreshed 0.3 s after a window resize (one-shot timer). Shorter axis
  labels/titles so nothing clips at ~1260x740.
- 2026-11-21 (Blaine's requests): bottom row = tab group (Targets | Readout) + Pulse panel; per-target
  range sliders (Targets tab, rebuilt when the target count changes; app.moveTarget(k, R_km, dragging));
  mouse-wheel zoom/pan (plots 1-2 linked, x only; output x+y), zoom kept across refreshes unless the
  natural window changes; Reset zoom button. Speed work: pulseMetrics skipped for scene-only changes,
  legends rebuilt only when entries change, sset/setX set graphics/controls only when values change,
  tables not updated while a target slider is dragged. Visible: time slider ~28-30/s, target drag
  ~7.6/s (render-bound: each changed object costs ~9-25 ms in a uifigure).
- 2026-11-20 revision (Blaine's requests): PRF slider+box replaces the GetParams-look dropdown;
  "Duty factor d" moved above T; NLFM a and g are slider+box pairs (preset dropdown kept);
  main slider is now TIME SINCE TRANSMIT t (setTime); plots 1-2 have no numeric x axis.
- MATLAB runs through the MATLAB MCP Server extension in Claude Desktop (session mode `new`,
  matlab-root /Applications/MATLAB_R2026b.app, working folder = this repo).
- Installed: MATLAB R2026b, Signal Processing, Phased Array, Radar, DSP System, Parallel, Stats/ML.
  NOT installed: Communications Toolbox (no awgn -> noise via seeded randn).
- Headless: uifigure('Visible','off') works. exportgraphics(ax) on a hidden uifigure is BLANK;
  use exportapp(fig) for app snapshots (includes controls) or exportgraphics(fig).
  First drawnow on a new figure ~90 ms; steady-state YData+drawnow ~2.6 ms (hidden).

## How to run
- In MATLAB from the repo root: `setupPaths` then `runTests` (prints all numbers; errors on failure).
- Headless: `matlab -batch "runTests"` (nonzero exit on failure).
- Env report: `scripts/envCheck.m`. Core diagnostic figure: `scripts/m1Snapshot.m` -> out/figs/m1_core.png.

## Layout
- `setupPaths.m`, `runTests.m`, `NOTES.md`, `ref/` (read-only), `out/figs/` (generated)
- `+core/`: paramSchema, getParamsDefaults, defaultParams, validateParams, applyLook, makeTargets,
  makeWindow, makeWaveform, buildEchoes, matchedFilter, slidingFrame, pulseMetrics, simulate
- `tests/`: CoreFilterTest (1,2,3,11), WaveformTest (4,5,6,13), EclipseTest (8)
- `+ui/TeachingAppBase.m`: generic base (setParam/setParams/setLag/snapshot/close/timeLagUpdates).
- `apps/MatchedFilterExplorer.m`: the app. Launch: `setupPaths; app = MatchedFilterExplorer;`
- `scripts/`: envCheck, m1Snapshot, m2Snapshots, m45Snapshots.
- `tests/`: + SnrDopplerCodeTest (7, 9, 10, 12, passband envelope), AppSmokeTest.  (`scripts/out/` is a stray from the first envCheck run; safe to delete.)

## Conventions (core)
- SI units, unit suffixes. fs = osf*B for every modulation; T snapped to N_T = round(T*fs) samples,
  PRI to N_PRI = round(N_T/d) samples (reported duty = N_T/N_PRI).
- Pulse unit amplitude |s| = 1 (ref's unit-energy output is rescaled). y = sum(...)*dt, so a
  matched no-window peak = a_k*T. Reference r = w.*s (rx placement) or transmitted w.*s (tx).
- Target delays snapped to integer samples; delays >= PRI wrap (circular over one PRI).
  Doppler phase uses time continuous along each echo. Per-target fd = global + row fd.
- Matched filter: causal taps h[m] = r*[N_T-1-m]; causal output peaks (N_T-1)*dt after t_k;
  core.matchedFilter returns the corrected y(tau) (FFT, circular). slidingFrame gives both views.
- Eclipse: blank [0, T+t_rec) of the PRI (signal and noise). Periodicity makes echo tails that
  run past the PRI end blanked too. Loss reported as energy fraction and dB.
- pulseMetrics: linear response at osf >= 16; mainlobe to first local minima; -3 dB by interpolation.

## App conventions (milestone 2)
- Plots 1-3 live in one tiledlayout so plot boxes align (plots 1-2 share the u axis).
- Plot 1 lanes: filter at +1.2, signal at -1.2 (amplitude scale: 0 dB target = 1). u axis width =
  output window width (margin + zoom*PRI), centred on the filter window [0, T).
- Output normalized to the noise-free peak of a full 0 dB target |sum s_tx r* dt| (not to the
  current max), so target levels, eclipse and mismatch losses read directly in dB.
- Param changes: display-group params only rebuild display arrays; others rerun core.simulate +
  pulseMetrics. Lag changes only index cached arrays (no plot/cla).
- Target presets: core.targetPreset (spacings in 1/B cells; strong+weak = -30 dB at 5.5 cells;
  eclipsed preset turns eclipse on). NLFM presets: core.nlfmPresets (Blaine OK'd 2026-11-20).
- Hidden-figure slider update: ~12.5 ms (80/s) in AppSmokeTest.

- Time slider: t = tau + (N_T-1)*dt (filter latency). app.setTime(t) / app.time(); setLag(tau)
  still exists (tests). Output axis 'time' = time since transmit (same as slider; peak at t_k + T,
  dotted marker at echo arrival t_k); 'range' = c*tau/2 with the filter delay removed.
  Eclipse shading on the output: receiver-off times (time axis) or eclipsed ranges (range axis).
- T / d / PRF coupling: PRF slider and T box keep d (T = d/PRF); the duty box keeps the PRF.
  Slider rows: label line + sub-grid (slider, 70 px box); Interruptible off + BusyAction cancel
  drops drag events while a recompute runs. PRF step ~100-130 ms (simulate + metrics + redraw).

- SNR: input per sample, noise in fs. Gain 10log10(T*fs) = 10log10(BT) + 10log10(fs/B); predicted
  per target = |y_alone(t_k)|^2 / (sigma^2 sum|r|^2 dt^2) (includes window, eclipse, Doppler);
  measured = |y(t_k)|^2 / mean|y_noise|^2 for the current realization.
- Phase codes: chip width 1/B, T = N/B (validateParams uses an effective T; p.pw_s is kept so
  switching back restores the user's T). PRF slider changes d for phase codes.
- Passband: core.passband regenerates the scene on a fine grid (U*fs, >= 10 samples/cycle) with the
  snapped delays and the same noise realization (interpft); returns 2*y_p (envelope = |y|). Phase-code
  envelope identity is approximate at sharp corners (wide chip spectrum), max err ~4% at fc = 2B.
- Play: MATLAB timer (fixedSpacing 30 ms, BusyMode drop) advancing playRate*PRI per real second;
  app.close() stops/deletes it. Before re-running in the MCP session: delete(timerfindall).

## Workflow gotchas (Claude)
- device_commit_files may write a stale cached copy when re-committing the same stagedPath:
  copy to a NEW file name in /mnt/user-data/outputs before each commit, then grep the device copy.
- MATLAB keeps an old classdef while instances exist: `delete(findall(groot,'Type','figure')); clear all; rehash`
  before re-running (`clear classes` is blocked by lingering onCleanup objects in the MCP session).
- Don't name test helper methods `run` (sealed in matlab.unittest); runTests now errors if a file is excluded.

## Measured (milestone 1)
- LFM BT=100: PSLR -13.40 dB, ISLR -9.78 dB, -3 dB width 0.884/B, null-null 2.00/B.
- LFM + Hamming rx: PSLR -40.7 dB, width x1.47, mismatch loss 1.35 dB. Hamming tx: -49.6 dB, x1.95, 0 dB.
- LFM + Chebyshev(60) rx at default BT 91.5: PSLR -41.4 dB (rx-only taper can't reach -60 on an LFM).
- NLFM (BT=100, no window) PSLR dB; rows a, cols g = 0.8 1.0 1.2 1.3 1.4 1.5
  0.3: -14.6 -15.5 -16.7 -17.3 -17.7 -16.8 | 0.5: -15.7 -17.5 -20.7 -23.1 -25.3 -22.2
  0.7: -16.9 -20.4 -27.0 -29.3 -32.4 -31.6 | 0.8: -17.6 -22.5 -26.1 -25.2 -35.3 -32.6
  0.9: -18.3 -24.0 -23.9 -34.4 -35.8 -42.0 | 1.0: -19.2 -23.8 -21.1 -32.1 -39.4 -44.5
  Width cost vs LFM grows with a,g: (0.5,1.5) x1.57, (0.7,1.4) x1.58, (0.9,1.3) x1.56, (0.9,1.5) x2.95.
- LFM matches analytic chirp (3.5e-16) and phased.LinearFMWaveform Symmetric (7.8e-14), up and down.

## ref/WaveformGenerator.m (read-only) — findings
- handle class; ctor takes struct: pulse_width_s, bw_hz, sample_freq_hz (required), prf_hz|pri_s,
  waveform_type {'LFM','NLFM'(power law),'TANNLFM'}, window_type, a_tanfm, g_tanfm, up_or_down, nlfm_parameter.
- Output `Waveform`: complex baseband column, sweep -B/2..+B/2, phase ref at pulse START (t=0),
  window applied to the TX pulse, then normalized to unit energy (sum|s|^2 = 1).
- TANNLFM: f(t) = B/2·[a·tan(2g·t/T)/tan(g) + (1-a)·2t/T], t centered; a∈[0,1], g∈(0,π/2).
  Down-chirp = negated B. Phase via cumtrapz.
- Quirks (worked around in wrappers, ref not modified):
  1. ACF keeps only n lags (±n/2) though comment says 2n-1 → far sidelobes dropped. Compute our own.
  2. NumSamples uses ceil(T·fs), MatchedFilter uses round(T·fs). Require T·fs integer.
  3. MatchedFilter is linear-conv sized (nextpow2(PRI)) and scaled 1/sqrt(Ntx); app needs circular over one PRI. Not used.
  4. Window is applied on TX (so filter is matched to a tapered pulse), not a receive-only mismatched window.
  5. Window functions (hamming, taylorwin, chebwin, ...) need Signal Processing Toolbox.
- Preliminary numpy port, BT=100, fs=40 MHz, no window: LFM PSLR -13.5 dB, -3 dB width 0.175 us.
  TANNLFM PSLR (dB): (0.5,1.5) -22.4 | (0.7,1.4) -32.4 | (0.9,1.3) -34.4 | (1.0,1.5) -44.7.
  Surface is non-monotonic in (a,g); confirm in MATLAB (test 6).

## Decisions (2026-11-19)
- Folder layout approved (+core, +ui, apps/, tests/, scripts/, out/).
- Pulse drawn at unit amplitude |s|=1; y = sum(h.*x)*dt so peak = a_k*T.
- Window: offer BOTH placements as a control: receive-filter only (mismatched) and transmit pulse (ref behaviour).
- ref/GetParams.m: use its waveform/sigproc values where possible. It can't be called directly
  (depends on narwal_acc, Platform, Target, calcPdPfa, cf, ... not in ref/), so values are copied
  into +core/defaultParams.m with comments citing the GetParams field.
  Key values: PRF 580..820 Hz (9 looks), duty 0.15, B 0.5 MHz, fs 2B, TANNLFM a=0.5 g=1.5, up-chirp,
  pc_taper 'chebyshev' (ref chebwin(n,60)), rf 470..550 MHz.
- NLFM default (a,g) = (0.5,1.5) per GetParams (~-22 dB PSLR in numpy port).
- Power-law NLFM: not exposed.
- Per-target Doppler = global fd + row fd.
- Default target position: keep spec (40% PRI, zoom 0.4); compressed peak marks the echo's leading edge t_k.

## Pending
- All spec milestones implemented. Possible next: Blaine's feedback; future apps (ambiguity function, Doppler/blind speeds, CFAR, STAP).

---
# App 2 — Array Pattern Explorer (started 2026-11-21)

## Decisions (user, 2026-11-21)
- Own `+core/+array` math, cross-checked against Phased Array System Toolbox `pattern()` in tests.
- v1 extras: row/column amplitude tapers, u-v grating-lobe diagram, lattice/shape options, subarrays + failed elements.
- 3D colour/radius = directivity in dBi (absolute), like Sensor Array Analyzer.
- Default: 8x8 URA, lambda/2, 300 MHz (cosine elements, toolbox default power 1.5).

## Conventions
- Toolbox convention, ArrayNormal = 'x': array in the y-z plane facing +x; columns along y, rows along z.
  u = [cos el cos az, cos el sin az, sin el]; AF(u) = sum w_n exp(j k r_n.u); toolbox Weights = conj(w).
- ref/ComputeArrayFactor.m mixes conventions: steering assumes boresight z ([0 sin cos]) but its pattern grid
  treats x as boresight. ref/ComputeElementGains & GenerateElementGains sinc uses MATLAB sinc(K s), which is
  sin(pi K s)/(pi K s); the toolbox uses sin(K s)/(K s) (phased.internal.sincpattern). New core uses the toolbox form.
- Element responses are FIELD patterns (toolbox): cosine = cos(az)^m cos(el)^n, zero for |az| > 90.

## Core design
- AF over unique y / unique z coordinates: AF = sum((Ey*W).*Ez,2) -> M*Ny*Nz work (ring arrays: direct sum).
- Total power from a front-hemisphere quadrature (rings around +x, ~8 samples per beamwidth); back hemisphere
  folded in because AF(u) = AF(mirror u) when all x = 0. Exact vs closed form for isotropic (test A3, 2e-3).
- Cache keys in core.array.simulate: geometry / display basis / quadrature / element grid. Steering, taper,
  bits, subarray, failures only change weights: ~25 ms per update for 8x8 at 1 deg grid.
- Peak: among near-equal maxima take the one nearest the commanded direction (linear arrays have a cone of maxima).

## Toolbox 3D look (measured by scripts/probeToolboxPattern.m)
- surf 181x361 (1 deg), FaceColor interp, EdgeColor none, parula(256), gouraud, Ambient 0.3, Diffuse 0.8,
  Specular 0, BackFaceLighting unlit; one infinite light at [0.0712 0.6836 0.7264]; view [135 20], orthographic,
  axis off, DataAspectRatio 1; radius = dB - (peak - 50); axis lines: x 1.44x, y/z 1.2x data extent; az/el
  arrows at 0.95 Lx, length 0.25 max X; text colour 0.13 grey, 10 pt. Implemented in +ui/PatternSurface3D.m.

## Status
- M1 done: +core/+array (16 files), tests/ArrayCoreTest.m 9/9 pass (directivity within 0.05 dB of toolbox for
  URA, triangular+sinc+tapers, ULA, ring, circular aperture off-frequency), render matches toolbox
  (out/figs/m1_ours_vs_toolbox.png, m1_gallery.png).
- Measured: 8x8 cos^2 steered -30: 22.88 dBi grid peak (toolbox 22.88), beam at -28.45 (element pulls it in).

## M2 (2026-11-21 evening)
- apps/ArrayPatternExplorer.m (subclass of ui.TeachingAppBase; lag methods are no-ops). Core additions: res.uv
  (161x161 sine-space directivity), res.cut (cuts split into total / element / AF; core.array.cutData), aperture
  limit, pointing error. tests/ArrayAppSmokeTest.m: 7/7 logic tests pass; snapshotWritesPng needs a live renderer.
- Steering update without render: 24 ms (8x8). Headless draw with an awake display: ~300 ms per steering update
  (19:38 snapshots fine). Drag mode: 3D grid 2 deg while a slider moves, 1 deg on release.
- GOTCHA (MCP): calls longer than ~80 s are killed and the MATLAB session restarts (path and figures lost). Run
  long jobs as scripts that log progressively to out/*.txt. Variables and figures do not survive between calls.
- GOTCHA: with the Mac display asleep, drawnow/exportapp on uifigures stall about 60-75 s per frame (hidden or
  visible). Profile and snapshot only while the screen is awake. Labelled xline/yline were replaced by plain lines
  anyway (one 76 s stall was first blamed on them).
- TODO when the user is at the Mac: run scripts/timeVisible.m (on-screen steering rate, logs to out/timevis.txt),
  finish scripts/m2ArraySnapshots.m (4th PNG), run snapshotWritesPng.

## M3 (2026-11-22)
- ROOT CAUSE of the ~10 s/update the user saw: MATLAB gouraud lighting of the 181x361 surface took ~42 s per
  frame on this Mac (FaceLighting 'none': 35 ms). The toolbox's own pattern() figure is equally slow here.
  Fix: ui.PatternSurface3D 'baked' lighting (default) computes parula(dB) * (0.3 + 0.8*max(0, n.L)) per vertex
  (surfnorm normals flipped outward; same fixed light) into true-colour CData, drawn unlit. Visually identical
  (out/figs/baked_ref.png vs toolbox_ref.png). 'native' mode keeps a real light.
- Visible timings: 8x8 full grid 170 ms, drag (2 deg grid + 'lite' simulate + deferred table + minimal sync)
  71 ms, scan animation 10.5 fps. Hidden tabs redraw only when selected (Stale flags).
- core.array.simulate(p, cache, lite): lite skips patternMetrics, the broadside reference and scan loss.
- Main beam = the local maximum within 6 dB of the strongest one that lies nearest the commanded direction (a
  grating lobe can be +3.8 dB stronger, e.g. 1 lambda spacing steered 45 deg). gl.az/el/D_dbi/rel_db per visible lobe.
- Grating-lobe display: red GL markers + level on the 3D tips, red subtitle, red triangles on the cuts, u-v
  trail during the scan (startScan/stopScan/scanStep; Scan button, Az/El, +-limit, deg/s).
- Walkthrough doc: "Array Pattern Explorer: A Guided Tour of 2-D Phased Arrays"
  https://claude.ai/artifact/GBWKggs427sqwFQe8auWiH (numbers from scripts/docNumbers.m -> out/docnumbers.txt).
- Tests: ArrayCoreTest 9/9, ArrayAppSmokeTest 9/9 (adds scanAnimationSteps; snapshot test passed on the user's run).

## MFE layout update (2026-11-23)
- Output tab: Linear | dB state buttons above the plot (app.setOutputScale('linear'|'dB'); dB forces outComp = abs;
  disabled in passband). Synced with the Controls-panel checkbox.
- Pulse panel removed: "Instantaneous frequency" and "Frequency spectrum" are tabs 3-4 of the plot tab group
  (app.showPlot('finst'|'spectrum')). Targets / Readout span the full width; target table columns stretch.
- All 25 MFE tests pass (scripts/runMfeTests.m -> out/mfe_tests.txt).

## MFE time convention change (2026-11-23, user request)
- t = 0 at transmit START; slider = output lag tau (no + latency); R = c t/2 everywhere. The output at t is y(t)
  with the causal filter latency T removed (range-gate convention), so peaks sit at t_k = 2R/c.
- Slider pre-rolls from -margin (default -T): the transmitted pulse (purple line, s_tx at source times [0, T) of
  every PRI; core.passband now also returns sTxP) slides into the filter and fills it at t = 0.
- Receiver plot at time t shows received samples [t, t+T) in the filter (unchanged internally).
- Output markers: one line per target at t_k (arrival = peak); label "(transmit starts in ...)" for t < 0.
- zoom default 1 (was 0.4). All 25 MFE tests pass.
- 2026-11-23 evening (user found it confusing): purple transmitted-pulse overlay removed; slider runs 0..PRI
  (clampLag lower bound 0); margin_s default 0 (output axis starts at t = 0). R = c t/2 convention kept.
- 2026-11-24: distUnit display param ('km' | 'nmi'); app.distU() is the single conversion point (u.m = 1000 or
  1852 m per unit; small distances in m or nmi). moveTarget(k, R) takes R in the current unit. 26/26 MFE tests.
