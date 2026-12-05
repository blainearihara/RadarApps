---
status: active
updated: 2026-12-05
verified: 2026-12-05
files: [apps/DopplerFilterExplorer.m, +ui/SignalChainAppBase.m, +core/+doppler/, +core/+scene/]
tags: [app, doppler, requirements, history]
---
# Doppler Filter Explorer: Blaine's revision rounds (6 onward)

Continues [[doppler-filter-revisions]] (rounds 1-5). App page: [[doppler-filter-app]].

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

## Eleventh round (Blaine, 2026-12-05)
- **Swerling model and Randomize RCS draw per target:** moved from Simulation into each Target
  sub-panel (after RCS). Target fields `swerling` (0-4) and `rcsSeed`; each target draws from its
  own seed (threefry, substream k), so randomizing one target leaves the others' draws alone (a15).
  The global `swerling` / `rcsSeed` parameters are gone. Still one draw per CPI ([[swerling-per-cpi]]).
- **New noise** moved to the bottom of the Simulation panel.
- **Opening a left panel no longer switches the main figures** (the round-2 "views follow the
  opened section" behaviour is removed): the figures stay put while panels are browsed; the Main
  figures toggle picks the view. Sections of the visible view are still highlighted. Also removed
  (Claude's own round-4 choice, same reason): editing an extent of interest no longer jumps to the
  scene view and the Unfolded map.

## Twelfth round (Blaine, 2026-12-05)
- **Distance unit default nmi** (was km). The smoke tests switch to km in their setup; a16 checks
  the default.
- **Data tips on the scenario markers:** position in the distance unit; ownship speed, heading,
  pitch, |a|; each target range, range rate, range acceleration, |a|, its Swerling model and
  draw, SNR per channel per pulse (with the draw), expected SNR after PC + Doppler per channel, and
  the beamformed single-CPI SNR (with the draw).
- **Labels with "(%)"** (duty cycle, failed elements) lost their end: the slider label went through
  `sprintf`, which ate "%)". Now plain `strrep` for the distance unit. Also no "-0.0" tick labels.
- **Noise floor at 0 dB on the map and cuts.** Why it sat near +5 dB: the map combines channels by
  the maximum, and the median of the max of N_c unit-power noise cells is −ln(1 − 0.5^(1/N_c)) =
  +4.91 dB for 15 channels (measured +4.68 dB). Mean over channels sits at −0.1 dB, one channel at
  −1.6 dB. As Blaine proposed, the displayed map and cuts are divided by the median noise cell
  (data median outside the eclipsed samples; without noise, the theoretical median for the view),
  so 0 dB = the median noise cell (a16: range-cut median +0.04 dB). Axis labels say "dB re the median
  noise cell"; the map title gives the offset. Read-outs and measurements keep per-channel SNR.

## Thirteenth round (Blaine, 2026-12-05)
- **Main figures: Scene | Array | Pulse | RDM**, each view full width: the scenario and the
  processed datacube (range-Doppler map) are separate views now (`ui.SignalChainAppBase.buildFrame`
  makes views 'scene' and 'rdm'); "Antenna" is labelled Array (view name still 'antenna').
- **Rescale plots and Reset all buttons removed** (not used); `rescalePlots()` stays in the API.
- **Combine-over-channel default Mean** (was Max): the default target now shows ~9.6 dB over a
  0 dB floor (a01), and the noise offset to normalize is −0.3 dB.


## Fourteenth round (Blaine, 2026-12-05)
- **Array figure: one tab group of five,** "Gains along azimuth" became tab 5 "Beam response"
  (`showTab('beam')`), so the azimuth cut gets the full width.
- **Main figures gain "Math"** (after RDM): a white page of LaTeX-rendered lines (`uilabel` with
  `Interpreter 'latex'`), two scrolling columns. Blaine's brief: "straightforward, minimal, and
  concise", not cluttered. Each line is formula = values = result.
  - Left: parameters (c, f_c, λ; PRF, PRI; N, CPI; T, B, f_s, N_T; N_el, d, N_ch); range
    (R_unamb, ΔR = c/2B, range bin, eclipse); Doppler (±PRF/2 ⇒ ±Ṙ_unamb, Δf_d = 1/CPI, blind
    speed, FFT bin); the selected target's range and Doppler folds.
  - Right, for the selected target: the radar-equation SNR_1 with its values and Swerling draw;
    processing gains G_PC = N_T·L_w (18.0 dB), G_DF = (Σw)²/Σw² (20.3 dB), G_BF ≈ N_ch (11.8 dB);
    the SNR budget per sample → after PC → after DF (9.37 dB expected, RDM peak 9.64 dB) → after BF
    (21.14 dB); medians of the noise in the RDM (mean −0.1 dB, max +4.9 dB). Default target,
    DopplerAppSmokeTest a01/a17, 2026-12-05.
  - Redrawn only when shown (Stale.math), so it costs nothing while hidden.
- Gotcha: in `sprintf` format strings every LaTeX backslash must be doubled (`\\;`, `\\quad`);
  a single `\;` gives "Escaped character '\;' is not valid" and drops the text.
- Test a17 (tab titles, Math view live update, snapshot `out/doppler_math.png`).
