---
status: active
updated: 2026-11-29
verified: 2026-11-29
files: [apps/DopplerFilterExplorer.m, +ui/SignalChainAppBase.m, +core/+doppler/, +core/+scene/]
tags: [app, doppler, requirements, history]
---
# Doppler Filter Explorer: Blaine's revision rounds

Split from [[doppler-filter-app]] (2026-11-29, page past 150 lines). What Blaine asked for in
each round, what was built, and choices Claude made that he may revisit.

## Decided 2026-11-28 after M1 (Blaine)
- Receive channels default **20** (a slider: lower it if updates lag). *Claude read "elements to
  20" as channels; flag if he meant array elements.* Target RCS adjustable; default raised to
  **30 dBsm** so the target shows per channel before beamforming.
- **Max / mean over channels** toggle for the map (channels now, beams after beamforming).
- Swerling model dropdown (default 0) and a **Randomize RCS draw** button (own seed `rcsSeed`, so
  the noise stays put).
- Confirmed: PRF snapped to whole samples; nose follows velocity; channel phase relative to the
  beam ([[scene-fresh-motion-model]]).

## Revisions Blaine asked for after using M2 (2026-11-29)
- Datacube map: **x = range rate, y = range** (0 at the bottom); **2D (imagesc) / 3D (surf, shading
  interp)** toggle; a legend; truth = **white square**, measured = **solid red circle**.
- f_c and λ moved from the top bar into the **Waveform** section.
- Sections reordered: **Simulation** first, **Antenna** (its own section) second, then Waveform,
  Signal processing, Kinematics. (Claude also moved the beam azimuth into Antenna.)
- **Main figures follow the open section:** Simulation/Kinematics → scene + datacube;
  Waveform/Signal processing → the pulse (s(t), f(t), spectrum, as in MFE; plus the two tapers);
  Antenna → array and element patterns (PatternSurface3D, as in APE) and an azimuth cut.

## Second round of revisions (Blaine, 2026-11-29)
- "Datacube plot" became **Plot dimension (2D | 3D)** for every plot that has both: datacube
  (image / surface), array geometry (face-on / 3-D), element and array patterns (az + el cuts /
  3-D surface). Default **3D** (Blaine named 3D the default for the patterns; Claude applied it to
  the global toggle). Plots with one form (scene, u-v, cuts, pulse) stay as they are.
- **Plot scale (dB | linear)** for every power or gain plot (datacube, cuts, spectrum, tapers,
  patterns, u-v, gains along azimuth).
- Every plot zoomable (default interactions kept on all axes) with **grid and minor grid**.
- Antenna view: **two panels** — left: tabs 1. Array geometry (metres) 2. Element pattern
  3. Sine space (u-v) 4. Array pattern (az cut over ±180° on top, el cut below in 2D); right:
  gains along azimuth (Claude's choice for the second panel).
- Scenario: the View dropdown (Scene / Ownship / Target k) and its Reset zoom **removed**; the
  legend identifies the objects. Each target has a dashed line of sight to the ownship in its own
  colour, drawn above the beam-centre line (not in the legend, by request).

## Third round of revisions (Blaine, 2026-11-29)
- **Fixed plot scales:** axes keep their scale while parameters change ("reasonable assumptions
  are sufficient"). Implemented as held, grow-only limits: they widen only when the data needs
  more room, are dropped when plot dimension, scale or distance unit change, and a **Rescale
  plots** button (top bar) fits them again. A user zoom is kept until the limits must grow.
  Scene box = all tracks over 0…30 s (+10 km); dB limits in 5 dB steps; linear to 1–2–5 × 10^k.
- **Kinematics sub-panels:** Ownship and one Target k panel each, collapsible; Add target
  spawns a panel, Remove hides it (panels are reused). Opening a target panel selects it
  (cuts, highlight). The target selector dropdown is gone.
- **Target Position East / North / Up** (t = 0, km or nmi) after range / azimuth offset /
  elevation; editing ENU recomputes range, offset and elevation (`core.scene.relativeRae`), editing
  those moves ENU. ENU is derived (not stored): the placement stays relative to the beam.
- Datacube map has grid + minor grid; truth squares are drawn in each **target's colour** (white
  halo behind) to match the scenario markers.
- **Subarray ratio r:1** (1–10, default 3) replaces the channel count: consecutive elements,
  a partial last group is its own channel (61 at 4:1 → 16 channels, last with 1).
- Antenna: grid + minor grid on the 3-D patterns too (box shown, tick labels hidden);
  **3-D pattern grid step** (0.5–10°, default 2°, from APE); **failed elements (%)** with a
  **Randomize failed elements** button (failed elements are silent on transmit and receive; red ×
  in the geometry); **element pattern** Isotropic / Cosine roll-off / Sinc roll-off with its
  shape sliders (from APE, `core.array.elementPattern`).
- **Distance unit km | nmi** moved to the top bar, global: scene axes, map, range cut, read-outs
  and every distance slider (ownship and target ENU, target range).

## Fourth round (Blaine, 2026-11-29)
- **Bug:** the scene-time slider failed on open ("No target 0"): its key `t0_s` matched the target
  key pattern `t<k>_<name>`. Target controls are now recognised from their control spec
  (`Spec.(key).target > 0`), not the key text. Smoke test a10 now drives sliders through their
  own callbacks (earlier tests only called `setParam`, which is why this slipped through).
- **Faint grey plane at R_unamb** on the 3-D folded map (FaceAlpha 0.07, edges at 0.3).
- **Extents of interest** under Signal processing: min/max range (default 0–300 km) and min/max
  range rate (default −1000…+1000 m/s, + opening). Defaults are Claude's choice (unconfirmed).
  Editing one switches to the scene view and the Unfolded map (Claude's choice).
- **Folded | Unfolded** map toggle: unfolded tiles the folded RDM every R_unamb in range and
  every λ·PRF/2 in range rate, trimmed at both ends to the extents, drawn like the folded map.
  Default scene: 2 range × 9 range-rate intervals (d10). Claude's choices: truth drawn at the true
  range and range rate; the measured-peak marker hidden (the replicas of the peak are the point);
  eclipse bands repeated at each interval start; ambiguity edges as dashed lines and faint planes.
- Display: the tiling is max-pooled to ≤ 900 × 900 (2D) or ≤ 700 × 500 (3D) cells without building
  the full tiling (running max over the wrapped folded map). Lesson: at full resolution (2002 × 1959)
  the renderer dropped the single-cell peaks; pooling keeps them but raises the apparent noise floor
  (Mean over channels shows the replicas more clearly).

## Fifth round (Blaine, 2026-11-29)
- Pulse compression / Doppler filtering checkboxes moved into Simulation; the top-bar toggles
  shifted left. "Combine channels" → **Combine-over-channel** with **Max | Mean**; Main figures
  "Scene & datacube" → **Scene**.
- New top-bar toggle **White Gaussian: Noise | No noise** (between Distance unit and Main
  figures; Blaine wrote "Guassian", spelled Gaussian). It drives the existing `noiseOn` (full
  recompute, every stage without noise); the Simulation checkbox it replaces is gone, and New noise
  greys out. Noise-free display: dB floor = peak − 60 dB on the map (cells below sit on the floor
  instead of −300 dB), peak − 70 dB on the cuts; toggling noise refits the plots.
- **Map limits exactly the data extent:** folded = 0…R_unamb × one range-rate interval; unfolded =
  exactly the extents of interest. Cause of the old behaviour: the held-limit logic treated the
  limits left from the other view as a user zoom and kept them. Now x/y are set whenever the
  required extent changes (a user zoom survives other updates); only the colour/height range is held.
- **New defaults:** extents 20–100 nmi and −1029 (Mach 3 closing) … +343 m/s (Mach 1 opening);
  subarray ratio 4:1; cosine element pattern; 200 W per element; element gain −4 dB; f_c 520 MHz;
  target 1: no acceleration, 22 dBsm.

## Sixth round (Blaine, 2026-11-30)
- **Heading E/N/U** for the ownship and every target (direction components, normalized; default =
  the velocity direction), with an **Align velocity to heading** button per object (velocity turned
  onto the heading, same speed: the heading has priority). Heading ≠ velocity = crabbing. Blaine
  chose (question 2026-11-30): the t = 0 crab angle is kept as the track turns (`core.scene.attitude`).
  The ownship heading is the array boresight, so the beam, the body az/el and the target placement
  follow it. `ownHeading_deg` (only used at rest) was replaced by the heading vector.
- Scenario: a **dashed arrow** per object for the heading (nose), the solid arrow stays the velocity.
- **Antenna-pattern overlay** on the scenario, scaled so a direction's radius is the range where
  the post-beamformed single-CPI SNR is 0 dB (`core.doppler.zeroDbRange`): mainlobe tip past a
  target = target above the noise after processing. Blaine chose: the **selected target's RCS**
  sets the scale; the controls sit in a **row above the Scenario plot** (On | Off, opacity slider,
  read-out "0 dB SNR on the beam: 417 km (22 dBsm) / Target 1 at 111 km: +23.9 dB"). Default very
  translucent (FaceAlpha 0.06, outline 3x that).
- Claude's choices: the **azimuth cut** (level plane through the beam) is drawn, not the 3-D
  pattern: the linear array has no elevation focus, so its 3-D pattern is a tall fan that showed up
  as a wall over the whole scene (tried, 2026-11-30). The cut is sampled every 0.25° plus the beam
  azimuth (mainlobe ≈ 1.8° wide). Gains: all channels beamformed (G_r = G_t), the configured
  tapers' PC and Doppler gains whether or not the stages are on, mean RCS. The scene box grows to
  hold the cut (≈ 830 km across by default, so the tracks look small; zoom is kept).
- Discarded: the first bullet ("2D datacube still ...") was a leftover (Blaine).

## Seventh round (Blaine, 2026-11-30)
- **nmi locked the target Range slider.** Not reproducible headless; likely cause: in nmi the
  value the app puts back (m → nmi) differs from the thumb in the last bits, so `syncControls` set
  the slider's Value during the drag, which stops a drag in the UI. Now the dragged slider's thumb is
  never set by the app until release, and a thumb within 1e-9 is left alone (a13).
- Target panels: **Align velocity to heading (left) | Remove target k (right)** at the top, above
  the range slider.
- **Pattern overlay as a dB polar plot** (Blaine chose from 3 options): radius(az) = R_t (1 +
  M(az) / 20 dB), M = post-beamformed single-CPI SNR at the selected target's range R_t in that
  direction (`core.doppler.cpiSnr`). Tip on the target at 0 dB margin, +20 dB = one more R_t,
  −20 dB = centre. Default: +21.1 dB → tip at 2.06 R_t (was 417 km = 3.8 R_t on the R⁴ law).
  Sidelobes show their own margin, so they look fat (≈ 0.9 R_t). Read-out above the plot.
- Datacube truth markers: coloured square smaller and thinner (11.5 pt, 1.5 / 2.5 px), white halo
  unchanged.
- **"Humps" in the noise-free range cut** = far range sidelobes of the receive-only (mismatched)
  Chebyshev taper: −41 dB at 0.3–0.9 T. ref/PulseCompression + ref/WaveformGenerator taper the
  *transmitted* pulse and filter with its time-reversed conjugate (matched); that is our 'tx'
  placement, now the App 4 default. d12 reproduces the ref steps (FFT 2^nextpow2(N_PRI), first
  N_PRI outputs) and matches the app to 5.6e-16 after the N_T − 1 delay; far sidelobes −57.4 dB.
  Cost: the Chebyshev 60 dB taper on transmit loses 4.60 dB of energy (vs 1.83 dB mismatch on
  receive), so the default target is 9.3 dB per channel noise-free (was 12.1). 'rx' stays selectable.

## Eighth round (Blaine, 2026-12-01)
- **km → nmi still locked** the target Range and Position E/N/U sliders (round 7's mid-drag fix
  did not help). New suspect: the converted step and limits (100 m = 0.0539957 nmi; limits
  0.0539957 … 215.98) are not round; the km ones (0.1, 0.1 … 400) are. Distance sliders now get a
  round step (nearest 1-2-5: 0.05 nmi) and limits on that grid (0.1 … 215.95 nmi). Not reproducible
  headless; Blaine to confirm. Fallback if it still locks: no uislider Step on distance sliders
  (snap only on release).
- **Heading as angles:** θ from true North on the North-East plane (+90 = East, −90 = West;
  default = the velocity direction: ownship −90°, target 1 143.13°) and φ = elevation above the
  North-East plane (default 0), for the ownship and every target. Replaces the normalized E/N/U
  components (confusing). Align velocity to heading kept (button).
- **Targets decoupled from the beam:** target azimuth = offset from the ownship heading θ on the
  North-East plane, elevation = offset from the ownship pitch φ (`az_deg`, `el_deg`; was
  `azOffset_deg` from the beam). Default az 20° keeps the narwal_acc geometry. The beam azimuth is
  now "from the antenna boresight" (= the ownship heading) and moves only the beam (t06 checks the
  targets stay put when the beam moves). Add target copies the selected target 5 km further out.

## Ninth round (Blaine, 2026-12-01)
- **Cuts: Folded | Unfolded** toggle in both cut tabs (one parameter `cutFold`). Folded: range
  cut 0 … R_unamb, Doppler cut −PRF/2 … +PRF/2 as range rate (±λ·PRF/4). Unfolded: the response
  repeated over every ambiguity interval of the extents of interest and trimmed to them; light
  dashed lines at the interval edges, each interval labelled with its fold (k = range fold,
  m = Doppler fold); truth at the true range / range rate. Meant to show the ambiguities change
  with PRF: default extents need 2 range × 6 Doppler folds at 819.7 Hz, 3 × 4 at 2000 Hz (a14).
  x limits are exactly the interval / extents; y only grows.
- **Pulse view in two tabs:** "Single PRI" (the four plots as before) and "Single CPI": top, the
  transmitted pulse train over the whole CPI with the receive windows shaded (N × N_PRI samples,
  zoom to see each pulse). Bottom (Claude's proposal, accepted for review): **slow time** for the
  selected target: Re of the echo phasor exp(−j4πR/λ) as a continuous line at the true Doppler, the
  one sample each pulse takes of it, the slower sinusoid those samples trace (the folded Doppler:
  2570.6 Hz at PRF 819.7 Hz appears at +111.6 Hz), and the Doppler taper ±w_n. Ties the pulse train
  to the Doppler filter (a DFT across exactly these samples) and shows Doppler aliasing.

## Tenth round (Blaine, 2026-12-01)
- Top bar: **Main figures** moved left of Combine-over-channel; buttons now **Scene | Antenna |
  Pulse**.
- **Pattern overlay reverted from the dB polar plot** (round 7) to the physical scale: the mainlobe
  tip on the beam sits at the 0 dB post-beamformed single-CPI SNR range (359 km by default with
  the tx taper; target 1 at 111 km is +21.1 dB). Its **shape is now tab "4. Array pattern"** as a
  **3-D shell** (transmit gain; dB scale: radius ∝ gain in dB over 40 dB like ui.PatternSurface3D,
  linear scale: ∝ gain), plain translucent faces, no colour scale, lighting or edges; opacity slider
  kept. Grid: the 3-D pattern step plus 0.25° steps within ±4° of the beam so the 1.8° mainlobe tip
  is drawn. The linear array has no elevation focus, so the shell is a cone about the array axis as
  tall as it is long; the scene box now holds the whole shell (±200 km in Up by default), which
  flattens the tracks; Off restores the box. The azimuth-cut choice of round 6 is superseded.

