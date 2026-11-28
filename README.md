# RadarApps

Interactive MATLAB teaching apps for radar signal processing. Each app is a programmatic
`uifigure` (no App Designer files); all signal math lives in plain functions under `+core`,
and every app can also be driven from scripts and tests.

| App | What it teaches |
|---|---|
| [Matched-Filter Explorer](#matched-filter-explorer-radar-teaching-app-1) | Pulse compression: an echo sliding through the matched filter's delay line, LFM / NLFM / phase codes, windows, eclipsing, range ambiguity, SNR gain, Doppler coupling, baseband vs passband |
| [Array Pattern Explorer](#app-2--array-pattern-explorer) | 2-D phased arrays: array factor, element patterns, steering and scan loss, grating lobes in sine space, lattices, tapers, beam squint, phase quantization, subarrays, failed elements |
| [FFT Explorer](#app-3--fft-explorer) | The DFT as a bank of filters and the FFT that computes it: sampling, aliasing, magnitude/phase, power and PSD scaling, windows, leakage, scalloping, zero padding, Parseval, processing gain |

Each app has a companion **script** (`apps/MatchedFilterScript.m`, `apps/ArrayPatternScript.m`,
`apps/FFTScript.m`): the bare-minimum math under the app, in `%%` sections with plainly named
variables, so you can set breakpoints and inspect the signal, filters and outputs step by step.
Each ends by checking its numbers against the app's own core.

## Guided tours
Student walkthroughs of each app: what to look at, the physics behind it, and short experiments
with the numbers you should see. Each is in Markdown (reads on GitHub) and PDF.

| App | Markdown | PDF |
|---|---|---|
| Matched-Filter Explorer | [MatchedFilterExplorer_Guide.md](docs/guides/MatchedFilterExplorer_Guide.md) | [MatchedFilterExplorer_Guide.pdf](docs/guides/MatchedFilterExplorer_Guide.pdf) |
| Array Pattern Explorer | [ArrayPatternExplorer_Guide.md](docs/guides/ArrayPatternExplorer_Guide.md) | [ArrayPatternExplorer_Guide.pdf](docs/guides/ArrayPatternExplorer_Guide.pdf) |
| FFT Explorer | [FFTExplorer_Guide.md](docs/guides/FFTExplorer_Guide.md) | [FFTExplorer_Guide.pdf](docs/guides/FFTExplorer_Guide.pdf) |

![Matched-Filter Explorer](docs/images/matched_filter_explorer.png)
![Array Pattern Explorer](docs/images/array_pattern_explorer.png)

## Requirements
- MATLAB R2023b or later (developed on R2026b).
- Signal Processing Toolbox (windows).
- Phased Array System Toolbox: only for the array tests, which check the 3D pattern against
  `pattern()` (see `docs/images/array_vs_toolbox.png`); the apps themselves do not need it.

## Quick start
```matlab
setupPaths
app1 = MatchedFilterExplorer;
app2 = ArrayPatternExplorer;
app3 = FFTExplorer;
MatchedFilterScript                   % or ArrayPatternScript, FFTScript (step through with breakpoints)
runTests                              % all test suites (tests/*Test.m)
```

## Layout
| Folder | Contents |
|---|---|
| `apps/` | `MatchedFilterExplorer.m`, `ArrayPatternExplorer.m`, `FFTExplorer.m` and the companion scripts `MatchedFilterScript.m`, `ArrayPatternScript.m`, `FFTScript.m` |
| `+core/` | Matched-filter math (waveforms, echoes, filtering, metrics) |
| `+core/+array/` | Array math (geometry, element patterns, tapers, weights, directivity, grating lobes) |
| `+core/+fft/` | DFT/FFT math (tones, windows and their metrics, filter bank, radix-2 FFT, spectrum scaling) |
| `+ui/` | Shared app base class and the toolbox-style 3D pattern renderer |
| `ref/` | `WaveformGenerator.m` (pulse generator used by `core.makeWaveform`) |
| `tests/` | `matlab.unittest` suites for all three apps |
| `scripts/` | Environment check, test runners, render and timing helpers |

---

# Matched-Filter Explorer (radar teaching app 1)

An interactive MATLAB app that shows how a pulse-compression matched filter works. A received echo
slides through the filter's tapped delay line; the product of filter taps and delay-line contents
is shown sample by sample, and its sum builds the matched-filter output point by point.

## Launch
```matlab
cd RadarApps                          % the cloned repo
setupPaths
app = MatchedFilterExplorer;          % hidden for scripts: MatchedFilterExplorer('Visible','off')
```
Run the tests with `runTests`. Requires MATLAB R2026b (R2023a+ likely fine) and the Signal
Processing Toolbox (windows). Phased Array System Toolbox is used only for a cross-check test.

## Signal model
- Complex-baseband pulse s(t), 0 <= t < T, unit amplitude, sampled at fs = osf * B.
  PRI = T / d (duty cycle d). Rectangular, LFM (up/down) and tangent NLFM (ref/WaveformGenerator).
- Received signal over one PRI:
  x(t) = sum_k a_k e^{j phi_k} e^{j 2 pi f_dk t} s(t - t_k) + n(t),  R_k = c t_k / 2.
  The scene is periodic with period PRI (a pulse train): an echo running past the PRI end wraps
  to the start (range ambiguity), and the output is a circular convolution over one PRI.
- Matched filter h(t) = s*(-t); the plotted causal version h(u) = s*(T - u) on [0, T) is the tapped
  delay line a receiver implements. Its output y_c(tau) = sum_u h(u) x(tau - u) dt equals the
  correlation sum_t x(t + tau) s*(t) dt delayed by T ((N_T - 1) samples in discrete time). The app
  removes that delay so output peaks sit at the target delays t_k.
- Optional receiver eclipsing: x is zeroed on [0, T + t_rec) of every PRI before filtering.
- Optional noise: complex AWGN; SNR is the per-sample input SNR of a 0 dB target.

## Why the echoes look time-reversed (fixed-filter view)
At output time tau the delay line holds x(tau - u): tap u contains the sample that arrived u
seconds ago, so the earliest part of an echo has travelled furthest down the line. On the u axis
the echo is therefore drawn reversed. The filter is the reversed conjugate pulse, so only a reversed
echo lines up with it; at alignment the product is |s|^2 everywhere and the area (the output) peaks.
Drawing the filter reversed but the echo un-reversed would show products that do not form the
output. The "Correlation form" view shows the equivalent picture with s*(t) fixed (not reversed)
and x(t + tau) sliding; both give the same y(tau) (unit test 2).

## The time slider
The main slider is time t since transmission STARTS (t = 0 is the leading edge of the transmitted
pulse) and runs from 0 to the end of the PRI. Echoes flow into the filter from the left.

The output shown at time t is y(t) with the filter's latency removed. A causal delay line only
finishes the sum for an echo arriving at t_k when the whole echo is inside it, T later; radars
remove that fixed delay when they label range gates, and so does the app. An echo from range R
therefore peaks exactly at t = 2R/c, and R = c t / 2 everywhere (slider label, output axis, markers).
In the Receiver plot this means the filter at time t holds the received samples from t to t + T.

## Plots
The Receiver plot is always shown; below it one tabbed panel holds the output, the product, and
the instantaneous frequency with the spectrum (one tab). The Targets / Readout tabs span the full width at the bottom.
1. Receiver: the fixed filter (upper lane) and the received signal flowing through its delay line
   (lower lane). No numeric axis: left of the filter = not yet received, inside = in the delay
   line, right = already passed through. Eclipse shading moves with the signal.
2. (tab) Product of filter taps and delay-line contents, shaded; its area is the output now (title).
3. (tab, default) Output built up to the current time (erases when moving back), full-output ghost, a red dashed
   line at each target's true delay 2R_k/c (true range) and an orange dash-dot line where its output
   actually peaks (measured range), receiver-blanked times shaded. Without Doppler the two lines
   coincide; with Doppler the measured line moves off the true one (range-Doppler coupling). Each line is
   labelled with its range in its own colour, on opposite sides; the labels swap sides when the
   lines cross, so they never overlap. Levels are relative to the
   peak of a full 0 dB target. The **Linear | dB** switch above the plot sets the scale (dB plots
   20log10|y|, so choosing it switches Re/Im to |y|; unavailable in the passband view).
4. (tab, shared with 5) Instantaneous frequency f(t) of the transmitted pulse (chip phase for phase
   codes), on the left third.
5. (same tab) Spectrum |S(f)| of the transmitted pulse, on the right two thirds.

## Waveform controls
Duty factor d, pulse width T and PRF are linked by d = T * PRF. The PRF and pulse-width T sliders
(and boxes) keep d fixed; the duty-factor slider (and box) keeps the PRF fixed. Drag any of them to
watch the waveform change gradually. Sliders move in fixed steps (PRF 10 Hz, T 10 µs, d 0.01,
B 0.01 MHz, Doppler 0.5 kHz, SNR 1 dB); type into the box for any other value. When one control
changes a linked one (e.g. T changes the PRF), the linked one shows its exact value, off the step
grid if need be. NLFM a (mix) and g (steepness) have
sliders and boxes; the NLFM preset list sets both.

## Controls
| Control | What it does |
|---|---|
| Modulation | Rectangular, LFM, tangent NLFM, or phase code (Barker / Frank) |
| Duty factor d | Slider (steps of 0.01) + box. d = T/PRI. Changing d keeps the PRF and changes T (phase codes: T fixed, PRF changes) |
| Pulse width T | Slider (10-1000 µs, steps of 10 µs) + box (any 1-2000 µs). Pulse length. Keeps d, so the PRF follows (disabled for phase codes: T = N/B) |
| PRF slider / box | Pulse repetition frequency (slider in 10 Hz steps); keeps d, so T = d/PRF. GetParams looks are 580-820 Hz |
| Bandwidth B | Slider (0.05-5 MHz, steps of 0.01 MHz) + box (0.01-50 MHz). Swept bandwidth (chips of width 1/B for phase codes). Sets fs = osf*B. Lowering B pulls the global Doppler in to +-B/2 if needed |
| Chirp direction | Up or down sweep (LFM/NLFM) |
| Phase code, code length | Barker 2-13 chips, or Frank M^2 chips (M = 2..8) |
| NLFM preset, a, g | Tangent-NLFM mix a (0 = LFM) and steepness g; presets give -22 to -45 dB PSLR |
| Oversampling fs/B | Samples per 1/B. "2 (as processed)" matches GetParams; 8 is the display default |
| Doppler, all tgts | Slider (spans -B/2 to +B/2, steps of 0.5 kHz) + box, in kHz. Doppler added to every target; per-target Doppler (Hz) is in the table |
| Window, applied to | Amplitude taper on the receive filter only (mismatched, SNR loss) or on the transmit pulse |
| Eclipsing, t_rec | Receiver off during transmit [0, T + t_rec) of every PRI |
| Noise, input SNR, new realization | Complex white noise; SNR per sample of a 0 dB target (slider in 1 dB steps + box, -30 to 40 dB); reseed |
| View | Fixed filter (delay line, echo time-reversed) or correlation form (reference fixed, no reversal) |
| Signal component | Re or Im of the complex signal in plots 1-2 |
| Output component, dB | |y|, Re{y} or Im{y}; dB only for |y| (same as the Linear / dB switch on the output tab) |
| Ghost, show filter | Full-output ghost curve; hide/show the filter lane |
| Output axis | Time since transmit start t (same as the slider) or range R = c t/2 |
| Distance unit | km (small distances in m) or nmi (1 nmi = 1852 m): slider label, range axis, target labels, target table and range sliders, readouts |
| Zoom z, margin | Output window [-margin, z*PRI] (in delay); plots 1-2 use the same width |
| Passband view, f_c/B | Real RF signals with a scaled-down display carrier; output envelope = baseband |y| |
| Time slider, Play/Pause, Speed, Reset | Time since transmit start, 0 to the PRI end; animate at Speed (simulated us per real second) |
| Targets tab: table, Add/Remove, Presets | Delay or range (either column), amplitude, phase, Doppler; six teaching presets |
| Targets tab: target range sliders | One slider (and km box) per target, within one PRI: drag a target toward another to see their responses overlap and interfere |
| Readout tab | Waveform readout and the per-target SNR / eclipse table |
| Mouse wheel / drag on plots | Zoom / pan. Plots 1-2 zoom together in time only; the output, instantaneous-frequency and spectrum plots zoom in both axes. Zoom is kept while you move time or targets; Reset zoom restores the full view |

## Readouts
BT, compression gain 10log10(BT), theoretical resolution c/(2B), measured -3 dB width, PSLR / ISLR,
window SNR loss, matched-filter SNR gain 10log10(T fs) = 10log10(BT) + 10log10(fs/B), PRI/PRF/duty,
unambiguous range c*PRI/2, sampling, blind ranges, the measured Doppler peak shift of target 1 (any waveform: where the noise-free
output of that echo actually peaks, minus its true delay) and, for LFM, the theory -f_d T/B (sign
included). Per target: input SNR, predicted output SNR (input + gain + window, eclipse and Doppler
losses), measured output SNR from the current noise realization, eclipsing loss, and the measured
peak shift.

Note on SNR: input SNR is per sample, with noise in the sampled bandwidth fs (spec definition).
The matched-filter gain is then 10log10(T*fs), i.e. 10log10(BT) plus 10log10(fs/B) because the
noise bandwidth fs is osf times the signal band. At osf = 1 the gain is exactly 10log10(BT)
(test 9 checks both).

## Parameters (internal SI units; full schema with sources in +core/paramSchema.m)
| Name | Unit | Default | Range | Source |
|---|---|---|---|---|
| modulation | - | LFM | Rect, LFM, NLFM, PhaseCode | spec |
| pw_s (T) | s | 182.9e-6 (= 0.15 / 820 Hz) | 1e-6 to 2e-3 | GetParams look 1 |
| duty (d) | - | 0.15 | 0.01 to 0.5 | GetParams pulse_duty |
| bw_hz (B) | Hz | 0.5e6 | 1e4 to 50e6 | GetParams bw_hz |
| chirpDir | - | up | up, down | GetParams up_or_down |
| nlfm_a, nlfm_g | - | 0.5, 1.5 | [0, 1], [0.05, 1.55] | GetParams a_tanfm, g_tanfm |
| code, codeLen | - | Barker, 13 | Barker 2-13; Frank M^2, M = 2..8 | spec |
| osf | - | 8 | integer (UI 2-32) | display choice (GetParams: 2) |
| fd_hz | Hz | 0 | abs <= B/2 | spec |
| mfWindow, windowPlacement | - | none, rx | 8 windows; rx / tx | ref WindowType; GetParams pc_taper |
| eclipseOn, trec_s | -, s | off, 0 | trec 0 to T | spec |
| noiseOn, snr_db, seed | -, dB, - | off, 0, 1 | snr -30 to 40 | spec |
| margin_s, zoom | s, - | 0, 1 | margin <= PRI/2; 0 < z <= 1 | spec |
| passband, fcRatio | -, - | off, 2 | f_c/B 1 to 10 | spec |
| playRate | 1/s | 0.125 (PRI per second) | 0.001 to 2 | spec |
| targets | s, dB, deg, Hz | one 0 dB target at 0.4 PRI | delays past the PRI wrap | spec |

## Suggested experiments
1. **Watch compression happen.** LFM, single target. Drag time slowly through the echo. The product
   in plot 2 oscillates (area ~ 0) until the echo lines up with the filter, then becomes all positive
   and the output jumps to 0 dB. Switch to Correlation form and repeat: same output, no reversal.
2. **Why compression matters.** Preset "Two targets, unresolved", then "Two targets, resolvable"
   (2 resolution cells apart). LFM separates them with a deep dip; switch to Rectangular with the
   same T and they merge, because a rectangular pulse's resolution is c*T/2, not c/(2B).
3. **Sidelobe masking.** Preset "Strong + weak": the -30 dB target sits under the LFM sidelobes.
   Add a Hamming or Taylor window (receive filter) and watch it appear; note the wider mainlobe and the
   ~1.3 dB SNR loss in the readout. Try the NLFM presets instead: low sidelobes without a window.
4. **Where to put the window.** Same scene, toggle "Window applied to" between receive filter and
   transmit pulse. Compare PSLR, mainlobe width and the SNR loss in the readout.
5. **Compression gain against noise.** Noise on, input SNR -10 dB. The echo is invisible in plot 1
   but the output peak stands ~18 dB above the noise floor. Compare predicted and measured output SNR
   and press "New noise realization" a few times. Halve B and watch the gain drop by 3 dB.
6. **PRF, duty factor and blind ranges.** Turn eclipsing on and drag the PRF slider: T, the PRI,
   the unambiguous range and the blind ranges all move. Try the "Eclipsed target" preset and read the
   eclipsing loss; the output is lower by exactly the lost energy.
7. **Range ambiguity.** Preset "Range-ambiguous target": a target at 1.25 PRI shows up at 0.25 PRI.
   Lower the PRF until it lands where it belongs.
8. **Range-Doppler coupling.** LFM, set Doppler to +20 kHz: the peak (orange measured line) moves
   earlier than the true range (red dashed line) by f_d T/B (7.3 us here) and drops by 20log10(1 - f_d/B). Flip the chirp direction: the shift reverses. Try a phase
   code: no shift, but the peak collapses much faster with Doppler.
9. **Phase codes.** Barker-13: sidelobes exactly 1/13 (-22.3 dB) and compression gain 10log10(13).
   Step through the chips with the slider and see the +/- products sum to 1/13. Frank codes: larger
   gains, periodic sidelobes that vanish.
10. **Baseband vs passband.** Turn on the passband view and zoom in (z ~ 0.05 around a target): the
    real RF output oscillates at the (scaled-down) carrier, but its envelope is exactly the baseband
    |y|. That is why the processing can be done at baseband without the carrier.
11. **Targets interfering.** Preset "Two targets, resolvable", then drag T2's range slider toward
    T1. Watch the dip between peaks fill in as they approach one resolution cell, and the beat in the
    product plot. Change T2's phase in the table (0 vs 180 deg) at ~1 cell: in phase they merge into
    one bigger peak, out of phase they cancel between them. Zoom into the output with the mouse wheel.
12. **Sampling.** Set oversampling to "2 (as processed)": the output is coarser and the sampled peak
    can fall between samples (straddle loss); compare with 8.

---

# App 2 — Array Pattern Explorer

```matlab
setupPaths
app = ArrayPatternExplorer();          % opens the window
```

An interactive 2-D phased-array pattern tool. Its 3D plot is drawn exactly like the Phased Array System
Toolbox's `pattern()` / Sensor Array Analyzer: parula colours, matte gouraud lighting, a fixed light from above,
x/y/z and az/el axis markers.

**Coordinates (toolbox convention, ArrayNormal = x).** The array lies in the y-z plane and faces +x. Columns run
along y and rows along z. Azimuth is measured from +x toward +y; elevation is measured up from the x-y plane.

## Window
| Area | What it shows |
|---|---|
| 3D Directivity Pattern | Radius and colour = directivity (dBi) over a 50 dB range (Display → Dynamic range). Drag to rotate; *Reset view* returns to [135 20]. |
| Steer Az / Steer El sliders | Move the beam live. While dragging, the 3D grid drops to 2° and snaps back to 1° on release. |
| ▶ Scan (Az/El, ±limit, °/s) | Animates the beam back and forth. Visible grating lobes get red **GL** markers with their level on the 3D plot, a red warning line under the title, red triangles on the cuts, and a red trail in the u-v tab. |
| Array geometry tab | Face view (y right, z up) in wavelengths. Colours show the amplitude weights or the applied phase. Grey boxes are subarrays. **Click an element to fail or restore it** (red ×). |
| Sine space (u-v) tab | Directivity over the visible disk (v = cos el sin az, w = sin el). It marks the commanded (+) and actual (o) beam, the grating lobes (red = visible, grey = outside) and the dashed grating-lobe-free scan limit. |
| Element pattern tab | The element alone, in the same 3D style. |
| Azimuth / Elevation cut tabs | Cuts through the beam peak: **total = element × array factor**. In dB the curves add, so you can see which factor makes each feature. |
| Array Characteristics | Peak directivity and where it points, pointing error, broadside directivity, scan loss, the aperture limit 4πA/λ²·cosθ, element directivity, elements on, taper efficiency, HPBW, FNBW, SLL, span, grating-lobe-free scan, visible lobes. |

## Controls
- **Array:** Rectangular / Linear / Circular aperture / Ring; rectangular or triangular lattice; rows, columns, dy, dz (λ); ring N and radius; design frequency fc.
- **Element:** Isotropic (optional back baffle), Cosine cos(az)^m cos(el)^n, or Sinc with 3-dB beamwidths. These are the toolbox definitions (field patterns).
- **Amplitude taper:** separate column (az) and row (el) tapers: None, Taylor (SLL, nbar), Chebyshev (SLL), Hamming, Hann, Blackman.
- **Steering hardware:**
  - Phase shifters are set at fc, so the beam squints when f ≠ fc; true time delay does not squint.
  - Phase bits quantise the phase shifters (0 = ideal).
  - The f/fc slider sets the operating frequency.
- **Subarrays:** rows × columns per subarray. With *Phase applied per = Subarray*, each subarray gets one phase (its centroid's), which creates quantization lobes.
- **Failed elements:** *Fail 10%* (random), *Restore all*, or click elements. Any geometry change clears the failures.
- **Presets:** Textbook 8x8, Uniform/Taylor 16x16, Grating lobes (1 λ), Triangular lattice, Circular aperture, Ring, Linear 32, GetParams radar (60-element linear, 510 MHz, λ/(1+sin 75°) spacing), Wideband squint, Subarray quantization lobes, 3-bit phase shifters.

## Scripting
```matlab
app.steer(-30, 10); app.toggleElement(20); app.failRandom(0.1)
app.setParams(struct('nRows',16,'nCols',16,'colTaper','Taylor'))
app.applyPreset('Grating lobes (1 lambda)'); app.showTab('uv')
app.startScan(); pause(10); app.stopScan()
r = app.result();        % core.array.simulate output (D_dbi, peak, m, gl, uv, cut ...)
app.snapshot('out/figs/x.png')
```
Walkthrough: [Array Pattern Explorer: A Guided Tour of 2-D Phased Arrays](https://claude.ai/artifact/GBWKggs427sqwFQe8auWiH).

The 3D shading is computed per vertex (`ui.PatternSurface3D`, Lighting 'baked'), because MATLAB's live lighting was too slow for real-time updates; it reproduces the toolbox look.

The core is `+core/+array`. Tests: `tests/ArrayCoreTest.m` (against the toolbox and closed forms) and `tests/ArrayAppSmokeTest.m`.

---

# App 3 — FFT Explorer

A textbook primer on the discrete Fourier transform and the FFT, laid out as three steps:
build a signal, sample it, transform it. The DFT is shown first as what it is, a bank of
correlators ("filters") at frequencies you choose; the FFT is then the fast algorithm for one
particular bank. All math is in `+core/+fft` and checked in `tests/FftCoreTest.m`.

```matlab
setupPaths
app = FFTExplorer;                    % hidden for scripts: FFTExplorer('Visible','off')
app.applyPreset('Coarse bank: filters miss the tone');
app.matchFftGrid();                   % bank spacing fs/N over the full band = the FFT's bins
```

## The three steps (left panel)
| Step | Controls |
|---|---|
| 1. Signal | Real cosines or complex exponentials; *Add a tone* (up to 8; frequency, amplitude, phase in the Tones tab, each with a frequency slider in 1/20-bin steps); DC offset; white noise with SNR slider. |
| 2. Sampling | Duration T (slider + box, ms), sample rate fs (Hz) and sample interval Δt = 1/fs (ms), linked both ways; N = T fs is shown. *Show* continuous signal x(t) and/or discrete samples x[n] = x(nΔt) in the top plot. |
| 3. Transform | *DFT (filter bank)*: bank from / to (Hz), filter spacing and number of filters M (linked: M = span/spacing + 1), *Match FFT grid*, *Full band*, overlay the FFT bins, draw each filter's response. *FFT*: zero padding, one-/two-sided range. Window applies to both. |

Each DFT-bank output is Y(f_m) = Σ x[n]w[n] e^{-j2π f_m n/fs}: the signal multiplied by a complex
sinusoid at f_m and summed. It is large where a filter matches a tone. The FFT computes exactly
the bank with f_m = m fs/N, m = 0 ... N-1, in (N/2)log₂N multiplies instead of the bank's M·N.

## What the presets show (fs = 1 kHz, T = 64 ms, N = 64, record bins 15.625 Hz)
| Preset | Lesson |
|---|---|
| DFT bank on the FFT grid | Bank spacing fs/N over 0 … fs: the bank's outputs and the FFT bins are the same numbers (max difference ~1e-13 in the readout). The upper half (fs/2 … fs) mirrors the lower half for a real signal. |
| Finer bank = zero padding | Spacing fs/(4N) gives the same values as a 4× zero-padded FFT: more points on the same DTFT, same resolution 1/T. |
| Coarse bank: filters miss the tone | Spacing 2 bins with the tone exactly between two filters: every output is ~0 although the DTFT peaks at the tone. Turn on the filter responses to see the gap. |
| Zoom: narrow band, fine spacing | 201 filters on 80–180 Hz: a bank can put all its filters where you look; the FFT cannot (its grid is fixed by N_FFT). The peak filter reads the tone's full amplitude. |
| Tone between bins, Hann, two tones, strong + weak, aliasing, square wave, complex/real, noise, phase, DC | Leakage, windows, resolution, dynamic range, aliasing, harmonics, mirror image, processing gain, phase, bin 0, on either transform. |

## Other tabs
Magnitude & phase; *Bin explorer* (one filter or FFT bin as a correlation: basis, products, and
the phasor walk to its output; shows f_m in cycles per record, a whole number only on the FFT
grid); *Window* (shape, spectrum, ENBW, scalloping, sidelobes); *How the FFT works* (8-point
radix-2 butterfly, stage by stage, and N² vs (N/2)log₂N with your bank's M·N marked); Readout
(sampling, bank, bank-vs-FFT check, operation counts, window figures, per-tone readings).

## Numbers worth checking
- A tone on bin 8 (125 Hz) reads its amplitude exactly; every other bin is 0.
- Half-bin tone: pure scalloping loss −3.92 dB rectangular, −1.42 dB Hann, −0.01 dB flat top
  (a real tone with a rectangular window reads −3.73 dB: its mirror image at −f leaks in too).
- ENBW: rectangular 1.00, Hann 1.50, Hamming 1.36, Blackman 1.73, Blackman-Harris 2.00 bins.
- 700 Hz sampled at 1 kHz gives the same samples as 300 Hz.
- N = 64: DFT 4096 complex multiplies, radix-2 FFT 192 (21× fewer); at 4096 points, 683× fewer.
