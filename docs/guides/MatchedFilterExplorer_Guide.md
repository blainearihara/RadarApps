# Matched-Filter Explorer: A Guided Tour for Radar Students

Nov 26, 2026 · @Blaine Arihara

## How to use this guide

This guide walks through the Matched-Filter Explorer the way an experienced radar engineer would walk a junior through it at the bench: one concept at a time, what you are looking at, why the physics makes it look that way, and an experiment that proves it. You should already know roughly what a pulse, a PRF and an SNR are; this guide fills in how they connect.

Each section has three parts: **What you see** (which plot or readout to watch), **Why** (the physics), and **Try it** (a short experiment with the result you should get). Work through sections 1 to 6 in order; after that the sections stand on their own.

To launch the app, open MATLAB in the project folder and run:

```matlab
setupPaths
app = MatchedFilterExplorer;
```

The app starts in a default scenario taken from the GetParams file (look 1). Every number in this guide comes from that scenario unless it says otherwise, so you can check each one on screen.

| Quantity | Default value | Where it comes from |
| --- | --- | --- |
| Waveform | LFM, up-chirp | Spec default |
| Pulse width T | 183.0 µs (0.15 / 820 Hz, snapped to 732 samples) | GetParams duty and PRF |
| Bandwidth B | 0.5 MHz | GetParams |
| Duty factor d | 0.15 | GetParams |
| PRF / PRI | 819.7 Hz / 1220 µs | T / d |
| Sample rate fs | 4 MHz (8 x B) | Display choice; GetParams processes at 2 x B |
| Time-bandwidth product BT | 91.5 | B x T |
| Compression gain | 19.6 dB | 10 log10(BT) |
| Range resolution c/(2B) | 300 m | Theory |
| Measured -3 dB mainlobe | 1.77 µs = 265 m | Readout tab |
| Peak sidelobe (PSLR) | -13.4 dB | Readout tab |
| Unambiguous range c x PRI / 2 | 182.9 km | Readout tab |
| Default target | 488 µs delay = 73.15 km, 0 dB | 40% of the PRI |

If you get lost, press **Reset** (returns time to the start) and **Reset zoom** (restores the full plot view). Re-launching the app restores every default.

## 1. A tour of the window

The window is built around one picture, the **Receiver** plot, and everything else either feeds it (controls) or measures it (output and readouts).

| Area | What it shows | What you do with it |
| --- | --- | --- |
| Controls panel (left) | Waveform, Filter, Receiver and Display settings | Change the radar. Every change recomputes the whole scene. Six controls have a slider and a box (table below). |
| Receiver plot (top right) | The matched filter (orange, upper lane) and the received signal flowing through it (blue, lower lane) | The main illustration. Watch the echo move into the filter as time advances. |
| Matched-filter output tab | The filter output built up to the current time, a grey ghost of the full output, and each target's true range (red dashed line) and measured peak (orange dash-dot line) | Read target peaks, sidelobes, losses and Doppler range errors here. The Linear \| dB switch above the plot sets the scale. |
| Product tab | Filter taps multiplied by the delay-line contents, sample by sample | The shaded area of this curve is the output value at this instant. |
| Instantaneous frequency and spectrum tab | Instantaneous frequency (or chip phase) of the transmitted pulse on the left third, its spectrum on the right two thirds | See what the waveform is before it is filtered. |
| Time slider row | Time since transmit start t, and the matching range R = c·t/2 | Drag time forward and back. Play animates it; Speed sets how fast. |
| Targets tab | Editable target list and one range slider per target | Add targets, move them, change amplitude, phase and Doppler. |
| Readout tab | Waveform numbers and a per-target table of SNR, eclipse loss and Doppler peak shift | Check every claim in this guide against the numbers. |

The mouse wheel zooms every plot, and dragging pans it. The Receiver and Product plots zoom together, in time only, so the filter and signal lanes stay put. The Output plot and both plots on the Instantaneous frequency and spectrum tab zoom in both axes, which helps when you inspect sidelobes in dB. A zoom is kept while you move time or targets, and resets when a change moves the plot's natural range (a new T or B). **Reset zoom** restores every plot.

**Sliders and boxes.** Duty factor, pulse width, PRF, bandwidth, Doppler and input SNR each have a slider and a box. A slider moves in fixed steps, so you can watch a parameter change gradually; type in the box for any value between the steps. When one control changes a linked one (pulse width changes the PRF, for example), the linked control shows its exact value, even off its step grid.

| Control | Slider range | Slider step | Box accepts |
| --- | --- | --- | --- |
| Duty factor d | 0.01 to 0.5 | 0.01 | 0.01 to 0.5 |
| Pulse width T | 10 to 1000 µs | 10 µs | 1 to 2000 µs |
| PRF | 200 to 3000 Hz | 10 Hz | 20 to 50 000 Hz |
| Bandwidth B | 0.05 to 5 MHz | 0.01 MHz | 0.01 to 50 MHz |
| Doppler, all tgts | -B/2 to +B/2, in kHz | 0.5 kHz | any value within ±B/2 |
| Input SNR, 0 dB tgt | -30 to 40 dB | 1 dB | -30 to 40 dB |

The Doppler slider's ends follow the bandwidth. Lowering B below twice the current Doppler pulls the Doppler in to ±B/2 rather than rejecting the change.

**One clock.** The slider is *time since transmission starts*, t; t = 0 is the leading edge of the transmitted pulse. The slider runs from t = 0 to the end of the PRI. The label next to the slider shows R = c·t/2, the range the output is reporting at that instant. Section 4 explains why no pulse width is subtracted.

## 2. The problem pulse compression solves

Pulse compression lets one pulse be long enough to carry plenty of energy and still resolve targets as if it were 1/B long: here, a 183 µs pulse that resolves 300 m instead of 27 km.

**Why.** Two requirements pull a radar pulse in opposite directions:

- **Detection needs energy.** What sets detectability is the energy on target, E = P x T: peak power times pulse length. Peak power is limited by the transmitter (GetParams has 114 W per element), so the only way to get more energy per pulse is a longer pulse.
- **Resolution needs a short pulse.** An unmodulated (rectangular) pulse of length T smears every target over a range of cT/2. At T = 183 µs that is 27.4 km: two aircraft anywhere within 27 km of each other become one blob.

The way out is to stop tying bandwidth to pulse length. Range resolution really depends on bandwidth, not length:

```latex
\Delta R = \frac{c}{2B}
```

An unmodulated pulse happens to have B of about 1/T, which is why short pulses resolve well. If instead we modulate a long pulse, for example sweep its frequency across B = 0.5 MHz, the pulse keeps its 183 µs of energy but contains 0.5 MHz of bandwidth. The matched filter then compresses each echo into a spike about 1/B = 2 µs wide. The ratio of the two widths is the time-bandwidth product:

```latex
\text{compression ratio} = \frac{T}{1/B} = BT = 91.5 \quad\Rightarrow\quad 10\log_{10}(BT) = 19.6\ \text{dB}
```

That 19.6 dB is also the SNR gain the filter buys relative to an uncompressed pulse of the same bandwidth (section 11).

**An intuition for the chirp.** In an up-chirp the low frequencies leave first and the high frequencies last. The matched filter is built to delay low frequencies more than high ones, by exactly the right amounts. Every frequency in the echo therefore arrives at the filter output at the same instant and piles up into one narrow spike.

**Try it.** Set Modulation to *Rectangular*. In the Output tab the target becomes a 366 µs-wide triangle (base 2T), and the readout's measured -3 dB width reads 107 µs, about 16 km. Switch back to *LFM*: the same echo energy now compresses to 1.77 µs (265 m). Nothing about the transmitted energy changed; only the modulation did.

## 3. Baseband signals: what the blue and orange traces are

Everything in the app is a *complex baseband* signal: the radar's real RF signal with the carrier stripped off, written as one complex number per sample.

**What you see.** The Re and Im buttons under Display switch the Receiver plot between the real part (I, in-phase) and imaginary part (Q, quadrature) of the signals. The pulse has constant amplitude |s| = 1, so neither rail alone shows the whole signal; together they describe a point spinning around the unit circle.

**Why complex.** A real signal cannot tell positive frequency from negative frequency: cos(2πft) is the same for +f and -f. The complex envelope can, and that matters everywhere in radar:

- an up-chirp (-B/2 to +B/2) and a down-chirp (+B/2 to -B/2) have identical real parts; only the imaginary part, the direction of spin, differs;
- an approaching target (+Doppler) and a receding one (-Doppler) differ only in the sign of their frequency.

The complex pulse is written as an amplitude and a phase:

```latex
s(t) = A(t)\,e^{j\varphi(t)}, \qquad f_{\text{inst}}(t) = \frac{1}{2\pi}\frac{d\varphi}{dt}
```

**The Instantaneous frequency and spectrum tab** shows what the waveform is before any filtering:

- **Instantaneous frequency f(t)**: a straight line from -0.25 to +0.25 MHz for the LFM (the sweep), an S-curve for the NLFM, and for phase codes the chip phase instead (frequency is zero between phase jumps).
- **Spectrum |S(f)|**: the LFM's spectrum is nearly flat across ±0.25 MHz with ripples at the edges (Fresnel ripples). The flatness is exactly why the LFM has -13 dB sidelobes (section 6). The NLFM's spectrum is rounded, which is why its sidelobes are lower.

**Try it.** Toggle Re and Im with an echo inside the filter: the orange and blue traces change, but the product's area (the output) does not, because the output uses both rails. Then set Chirp direction to Down and watch f(t) reverse while the output peak stays at the same place.

## 4. The matched filter as a delay line

The matched filter is a delay line of length T whose taps hold the time-reversed, conjugated pulse; at every instant it multiplies its taps by whatever signal is in the line and adds up the products. That sum is the output.

**What you see.** In the Receiver plot the orange trace is the filter, fixed inside the yellow window of length T. The blue trace is the received signal. As you drag time forward, the signal flows in from the left, through the window, and out to the right. The labels across the top name the three regions: not yet received, inside the filter, already passed.

**Why the echo looks reversed.** A tapped delay line is a queue. The newest sample enters at the left end (u = 0) and every older sample has moved further right. So the *first* part of the echo to arrive is the part that has travelled furthest along the line. On the u axis, the echo is drawn back to front.

The filter is built to match that. Its impulse response is the pulse reversed in time and conjugated:

```latex
h(u) = s^*(T-u), \qquad 0 \le u < T
```

Only a reversed echo can line up with a reversed filter. If the filter were drawn reversed and the echo forwards, the products you see would not be the ones that form the output.

**The product and its area.** Open the Product tab. It shows, tap by tap, the filter value times the signal value in that tap. The output at this instant is the sum of those products times the sample spacing:

```latex
y(t) = \sum_{u} h(u)\,x(t-u)\,\Delta t
```

The title of the Product plot prints that sum. Watch what happens as the echo slides in:

1. While the echo is only partly in the line, the product oscillates rapidly: the echo's frequency at each tap differs from the filter's, so the product spins and its positives and negatives cancel. The area is tiny.
2. When the echo exactly fills the line, every tap holds the conjugate of the sample it multiplies. Each product is s x s\* = |s|² = 1, all real and positive. The area is the whole pulse energy, T, and the output peaks.
3. As the echo leaves, the cancellation returns and the output falls away again.

**Where the filter latency went.** A causal delay line cannot know it has seen the whole echo until the echo's last sample has entered the line, so a hardware filter's output for an echo arriving at t\_k peaks at t\_k + T. That latency is a fixed, known delay, and every radar removes it when it labels its range gates. The app does the same: the output shown at time t is the sum over the received samples from t to t + T. An echo from range R therefore peaks exactly at t = 2R/c, and R = c·t/2 on the slider, the output axis and the markers, with no pulse width to subtract. You can see it in the Receiver plot: at the moment of the peak, the echo exactly fills the filter.

**Why this filter is the best one.** Of all linear filters, the matched filter gives the highest possible output SNR in white noise. The peak SNR depends only on the echo energy and the noise level, not on the waveform's shape. The waveform's shape decides only how narrow the peak is and how high its sidelobes are.

**The correlation view.** Set View to *Correlation form*. Now the conjugate pulse s\*(t) sits fixed and un-reversed, and the received signal slides past it to the left. Mathematically it is the same output, written as a correlation:

```latex
y(\tau) = \sum_{t} x(t+\tau)\,s^*(t)\,\Delta t
```

The two pictures give identical outputs; the app's unit test checks they agree to about 1e-16. The delay-line view is how a receiver is built; the correlation view is how most textbooks write it.

**Try it.** Default scene, Product tab. Drag time slowly from about 300 to 520 µs. The product goes from a fast oscillation (area near 0, output about -40 dB) to a flat, all-positive block at t = 488 µs, the echo's arrival time (area 1.000, 0 dB), then back.

## 5. Reading the output plot

The output plot is a range profile: one PRI of matched-filter output, levels measured against the peak a full-strength 0 dB target would give.

**What each mark means:**

| Mark | Meaning |
| --- | --- |
| Blue solid line | Output computed so far, up to the current time. It builds as you drag forward and erases as you drag back. |
| Grey ghost | The whole output for this PRI, so you can see where you are heading. Toggle with *Full-output ghost*. |
| Grey dashed line (left part) | Output during the first part of the PRI, produced by echoes of the *previous* pulse. A pulse train is periodic, so the end of the last PRI leaks into the start of this one. |
| Red dashed line + red label | The target's true delay t\_k = 2R\_k/c (filter latency removed), labelled with its true range, e.g. *T1 (73.15 km)*. "(wrapped)" marks a range-ambiguous target. |
| Orange dash-dot line + orange label | Where the output actually peaks: the measured range, labelled the same way. With no Doppler it sits on the red line; with Doppler it moves off it (section 12). The two labels sit on opposite sides and swap when the lines cross, so they never overlap. |
| Black vertical line | Now: the slider time. |
| Pink shading | Receiver blanked (eclipsing on). |
| Green line (noise on) | The same output without noise, as a reference. |

**The level scale.** 0 dB means "what a 0 dB target whose whole echo was received would give". The app normalizes this way, not to the current maximum, so losses read directly. A half-eclipsed echo shows -6 dB, a target you set to -30 dB in the table peaks near -30 dB, and a window's SNR loss shows as a lower peak.

**Output component.** |y| in dB is what a detector looks at, and it is the default. Re{y} and Im{y} show the raw complex output; near the peak they oscillate because the output's phase rotates across the mainlobe. Two targets that overlap add as complex numbers, so their relative phase decides whether they reinforce or cancel (section 9).

**Time or range axis.** *Time since transmit start* matches the slider exactly. *Range* is the same axis multiplied by c/2 (R = c·t/2), so on both every peak sits at its target's true delay or range. Use time to follow the filter at work; use range when you think like an operator.

**Try it.** Switch the Output axis to Range. The default target's peak moves to 73.15 km, matching the Targets table. Switch back to time: it returns to 488 µs, the echo's arrival time 2R/c.

## 6. The waveforms and what each one buys you

Every waveform trades mainlobe width (resolution), sidelobe level (how badly a strong target hides a weak one), and Doppler tolerance; no waveform wins on all three.

| Waveform | -3 dB mainlobe | Peak sidelobe (PSLR) | Character |
| --- | --- | --- | --- |
| Rectangular (T = 183 µs) | 107 µs (16 km) | none (triangle) | No compression. Resolution set by T. |
| LFM, BT = 91.5 | 1.77 µs (265 m) | -13.4 dB | Best resolution, high sidelobes, Doppler tolerant. |
| NLFM, GetParams (a 0.5, g 1.5) | 2.78 µs (x1.57) | -22.0 dB | Lower sidelobes with no SNR loss, wider mainlobe. |
| NLFM, Medium (a 0.7, g 1.4) | 2.80 µs (x1.58) | -32.4 dB |  |
| NLFM, Low (a 0.9, g 1.3) | 2.75 µs (x1.56) | -34.3 dB | Best trade of the presets. |
| NLFM, Very low (a 1.0, g 1.5) | 6.91 µs (x3.91) | -43.5 dB | Sidelobes bought with a much wider mainlobe. |
| Barker-13 (T = 26 µs at B = 0.5 MHz) | 1.17 µs (176 m) | -22.3 dB (exactly 1/13) | Short code, poor Doppler tolerance. |
| Frank-16 | similar to Barker | -21.1 dB | Polyphase; zero periodic sidelobes. |

Mainlobe widths in brackets are relative to the LFM. All values are at the default B = 0.5 MHz.

### Rectangular

An unmodulated tone. Its matched-filter output is a triangle of base 2T and has no sidelobes at all, but the triangle is 27 km wide. It is the control case: compare anything else to it to see what compression buys.

### LFM (linear FM chirp)

Frequency sweeps linearly from -B/2 to +B/2 over the pulse. Its spectrum is close to a rectangle of width B, and the Fourier transform of a rectangle is a sinc. The compressed pulse is therefore sinc-shaped: first nulls at ±1/B (±2 µs), and a first sidelobe about 13 dB below the peak. That -13 dB figure is a property of the flat spectrum, not of BT; a longer chirp does not fix it.

The LFM's great strength is Doppler tolerance: a Doppler shift just slides the peak slightly in range and costs almost no amplitude (section 12). Its weakness is those sidelobes; the standard fix is a window (section 10).

### NLFM (tangent nonlinear FM)

The NLFM in this app comes from your WaveformGenerator ('TANNLFM'). Its frequency follows a blend of a straight line and a tangent curve:

```latex
f(t') = \frac{B}{2}\left[a\,\frac{\tan(2g\,t'/T)}{\tan g} + (1-a)\,\frac{2t'}{T}\right], \qquad -\tfrac{T}{2} \le t' \le \tfrac{T}{2}
```

- **a (mix)**: 0 = pure LFM, 1 = pure tangent.
- **g (steepness)**: how much of the tangent curve is used; it must stay below π/2. Larger g makes the curve flatter in the middle and steeper at the ends.

In the Instantaneous frequency and spectrum tab the f(t) curve is flat in the middle and steep at the ends. The chirp therefore lingers near the centre frequency and races through the band edges. More time at a frequency means more energy there, so the spectrum becomes rounded, like a windowed spectrum. A rounded spectrum gives low sidelobes, exactly as a window would, but the filter is still matched, so there is no SNR loss. The price is a wider mainlobe and more sensitivity to Doppler.

The sidelobe level does not fall smoothly as a and g increase: the table above shows (0.9, 1.3) beating (1.0, 1.5) on mainlobe width by a factor of 2.5 for only 9 dB less suppression. Use the a and g sliders to explore that surface yourself.

### Phase codes (Barker and Frank)

Instead of sweeping frequency, a phase code chops the pulse into N chips of length 1/B and flips each chip's phase. Bandwidth comes from the fast phase changes. Because the chip length is 1/B, the pulse length is fixed by the code: T = N / B. For Barker-13 at 0.5 MHz that is 26 µs. In the app the pulse-width slider and box grey out for phase codes, and the PRF slider then changes the duty factor instead of T.

- **Barker codes** (lengths 2, 3, 4, 5, 7, 11, 13) are binary (+1/-1) codes whose sidelobes never exceed 1/N of the peak. Barker-13 gives -22.3 dB. A sidelobe of 1 is the smallest any binary code can have, and no Barker code longer than 13 exists.
- **Frank codes** (N = M² chips) are polyphase: chip n = iM + k gets phase 2πik/M. Their periodic autocorrelation is perfect (zero sidelobes); in the single-pulse (aperiodic) case shown here, Frank-16 reaches -21.1 dB and Frank-64 -27.8 dB.

Phase codes are poor with Doppler. A Doppler shift slowly rotates the phase across the pulse and scrambles the code (section 12).

**Try it.** Default scene. Step Modulation through Rectangular, LFM and NLFM with the Output axis on Range and zoom near the target with the mouse wheel. Watch the mainlobe width and the first sidelobe on each. Then pick NLFM and move the a slider from 0 to 1 at g = 1.3: the readout's PSLR falls from -13 dB to about -32 to -34 dB, though not steadily (it bounces back near a = 0.8), while the -3 dB width grows.

## 7. PRF, pulse width and duty factor

PRF sets how often the radar listens. Lowering it buys range coverage and, at a fixed duty factor, a longer pulse with more energy and compression gain. The price is a bigger blind zone and worse Doppler coverage.

**The three linked quantities.** The pulse repetition interval is PRI = 1/PRF. The duty factor is the fraction of each PRI spent transmitting:

```latex
d = \frac{T}{\text{PRI}} = T \cdot \text{PRF}, \qquad P_{\text{avg}} = P_{\text{peak}} \cdot d
```

The transmitter's heat and power supply limit the average power, so d is usually a hardware ceiling (0.15 in GetParams). In the app:

- dragging the **PRF slider** (10 Hz steps) keeps d and changes T = d / PRF;
- changing the **pulse width** (slider in 10 µs steps, or any value in the box) keeps d, so the PRF follows;
- changing the **duty factor** (slider in 0.01 steps, or the box) keeps the PRF and changes T.

That matches how GetParams defines its waveforms: pulse\_width = duty / PRF for each of its nine PRFs.

**What changing the PRF does, at d = 0.15, B = 0.5 MHz.** The last column assumes a 500 MHz carrier (wavelength 0.6 m) for the Doppler limit discussed below.

| PRF (Hz) | T (µs) | BT | Compression gain (dB) | Unambiguous range (km) | Blind zone cT/2 (km) | Unambiguous velocity (m/s) |
| --- | --- | --- | --- | --- | --- | --- |
| 300 | 500 | 250 | 24.0 | 500 | 75 | ±45 |
| 580 (GetParams look 9) | 259 | 129 | 21.1 | 258 | 39 | ±87 |
| 820 (GetParams look 1) | 183 | 91.5 | 19.6 | 183 | 27 | ±123 |
| 1500 | 100 | 50 | 17.0 | 100 | 15 | ±225 |
| 3000 | 50 | 25 | 14.0 | 50 | 7.5 | ±450 |

Reading the table row by row:

1. **Unambiguous range = c / (2 PRF).** The radar must hear the echo of one pulse before it sends the next. An echo from beyond this range arrives after the next pulse and is mistaken for a close target (section 8). Low PRF = long unambiguous range.
2. **Pulse energy and compression gain.** At fixed d, a lower PRF means a longer T. More energy per pulse means more SNR, and a larger BT means more compression gain: 24 dB at 300 Hz against 14 dB at 3000 Hz. Range resolution stays c/(2B) = 300 m throughout, because B did not change.
3. **Blind zone = c(T + t\_rec)/2.** The receiver is off while transmitting, so targets closer than this are partly or wholly lost. A long pulse means a big blind zone near the radar: 75 km at 300 Hz.
4. **Doppler coverage.** This app looks at one pulse at a time, but a real radar measures velocity across many pulses, sampling the Doppler at the PRF. Doppler shifts beyond ±PRF/2 fold over (alias). Converted to speed, the unambiguous span is ±λ PRF/4; at 820 Hz and 500 MHz that is only ±123 m/s. Low PRF = ambiguous velocity.

This is the classic dilemma: low PRF is unambiguous in range but ambiguous in Doppler, high PRF the reverse, and medium PRF is ambiguous in both but has fewer blind regions. GetParams' nine PRFs from 580 to 820 Hz are a medium-PRF answer. Each PRF puts its blind zones and ambiguity folds in different places, so a real target lines up consistently across several PRFs (the M-of-N rule: 3 detections out of 9 looks) while folds and blind spots do not.

**Try it.** Drag the PRF slider slowly from 3000 down to 300 Hz (it steps 10 Hz at a time) and watch:

- the f(t) plot on the Instantaneous frequency and spectrum tab stretch as T grows;
- the Readout tab: BT and compression gain rise, unambiguous range grows, resolution stays at 300 m;
- the time slider's span grow, because the PRI is getting longer;
- with eclipsing on, the pink blind region in the Output tab widen.

Then set the Range-ambiguous preset and lower the PRF until the target stops wrapping: below about 655 Hz its true 228.6 km range fits inside c/(2 PRF), and the peak moves to 228.6 km. The label still says "(wrapped)" until about 557 Hz, because the echo's tail (T long) must also end before the next pulse.

## 8. Eclipsing, blind ranges and range ambiguity

A monostatic radar cannot listen while it transmits, so echoes that overlap the transmit time are partly or wholly lost (eclipsed). Echoes that arrive after the next pulse leaves are folded back to a false short range.

**Eclipsing.** Tick *Blank during transmit*. The receiver is now off for \[0, T + t\_rec) of every PRI, where t\_rec is a recovery time (the receiver's protection switch and its settling). Three cases:

| Echo arrives | What is lost | Example (default T = 183 µs) |
| --- | --- | --- |
| Entirely inside the blank | Everything; output is exactly zero | A target closer than t\_rec |
| Starts inside the blank | The leading part of the echo | Eclipsed-target preset: echo starts at 0.5 T, half its energy lost |
| Runs past the end of the PRI | The trailing part, which lands in the next transmit | A target within cT/2 of the unambiguous range |

**How much it costs.** If a fraction f of the echo's energy is blanked, the output peak drops by 20 log10(1 - f) in amplitude. The Eclipsed-target preset loses half: the readout shows -3.0 dB of energy, and the output peak sits at -6.0 dB. The noise is blanked too, so the SNR loss is the energy loss, 10 log10(1 - f): -3 dB here. A partly eclipsed chirp also loses part of its bandwidth, so its mainlobe widens and its sidelobes rise. A blanked chirp is a shorter, narrower-band chirp.

The Readout tab lists the blind ranges: fully blind up to c t\_rec/2, partly blind out to c(T + t\_rec)/2, and partly blind again in the last cT/2 before the unambiguous range.

**Range ambiguity.** The scene in the app is periodic, like a real pulse train: the echo of pulse n from a target at 1.25 PRI arrives a quarter of the way into the PRI of pulse n+1. The radar has no way to tell which pulse the echo belongs to. It reports the target at:

```latex
R_{\text{apparent}} = R_{\text{true}} - k\,R_{\text{ua}}, \qquad R_{\text{ua}} = \frac{c}{2\,\text{PRF}}
```

The Range-ambiguous preset puts a target at 228.6 km; with R\_ua = 182.9 km it appears at 45.7 km and is labelled "(wrapped)". Changing the PRF changes where it appears. This is how multi-PRF radars unfold range: the true range is the one value that agrees across PRFs.

**Try it.** Turn eclipsing on, then use T1's range slider in the Targets tab to drag a target from 40 km down to 0 km. Watch the Readout tab's eclipse column climb from 0 dB to complete loss, and the output peak sink and broaden. Then drag the same target toward 182 km and watch its tail get cut by the next PRI's transmit.

## 9. More than one target: resolution, interference and masking

The filter is linear, so two echoes produce two compressed responses that simply add as complex numbers. Whether you see two targets depends on how far apart they are compared with the mainlobe, on their relative phase, and on their relative strength compared with the sidelobes.

**Resolution.** Load the two-target presets with the LFM (one resolution cell is 1/B = 2 µs, or 300 m):

| Preset | Spacing | LFM output | Same scene, other waveforms |
| --- | --- | --- | --- |
| Two targets, resolvable | 2 cells (600 m) | Two clean peaks, a 33 dB dip between them | Rectangular: one merged blob. NLFM GetParams: only a 0.3 dB dip, because its mainlobe is 1.57x wider. |
| Two targets, unresolved | 0.5 cell (150 m) | One merged peak | Nothing separates them; the only cure is more bandwidth. |

This is why resolution is quoted as c/(2B): spacing has to be on the order of one mainlobe width before two peaks appear. It is also why a sidelobe-reducing technique that widens the mainlobe costs you resolution.

**Interference.** Where responses overlap, phase matters. Two equal targets very close together and in phase give a peak up to twice as tall (+6 dB); 180 degrees out of phase, they cancel between them and can even produce two false-looking peaks. Real targets have random phases, which is one reason closely spaced targets fluctuate from pulse to pulse.

**Sidelobe masking.** The Strong + weak preset puts a -30 dB target 5.5 cells (1650 m) away from a 0 dB target. The LFM sidelobes there sit near -25 dB, so the weak target is buried under the strong one's sidelobes: it is in the data but you cannot pick it out. Lower sidelobes (NLFM or a window) uncover it (section 10). The same thing happens with clutter: a strong ground return's sidelobes can hide a small aircraft many cells away.

**The target range sliders.** Each target in the Targets tab has a slider (and a km box) covering one PRI. Dragging a slider moves that target while every plot updates, at about 7 to 8 updates per second with the window visible, so you can watch two responses approach, overlap and merge.

**Try it.**

1. Load *Two targets, resolvable*. In the Targets tab, drag T2's slider slowly toward T1 while watching the Output tab zoomed on the pair. The dip fills in at about one cell (300 m) and the peaks merge below that.
2. With them about 300 m apart, edit T2's phase in the table to 180. The pair now cancels in the middle; set it back to 0 and they reinforce.
3. Load *Strong + weak*, set the Output axis to Range and zoom on the two. With no window you cannot find T2 at -30 dB. Choose Window = Hamming and it appears as its own peak near -31 dB.

## 10. Tapering (windowing): trading resolution and SNR for low sidelobes

A taper weights the pulse's amplitude so its spectrum rolls off gently at the band edges; that cuts the sidelobes from -13 dB to -30 to -50 dB, at the cost of a wider mainlobe and 0.7 to 4 dB of SNR.

**Why sidelobes exist.** The compressed pulse is (roughly) the Fourier transform of the pulse's power spectrum. The LFM's spectrum is nearly rectangular, and the transform of a sharp-edged rectangle is a sinc, whose sidelobes start at -13.3 dB and decay slowly. Sharp edges in frequency become ripples in range. Round off the edges and the ripples shrink. That is all a window does.

**Why an engineer bothers.** Section 9 showed the problem: a strong target's or clutter's sidelobes hide weak targets nearby. A -13 dB sidelobe means any target more than 13 dB weaker, within a few cells, may be invisible. Surveillance radars routinely need 30 to 40 dB of dynamic range around big returns, so nearly every LFM radar tapers.

**Where the taper goes.** The *Window applied to* control offers two places:

- **Receive filter (mismatched).** The transmitter sends the plain constant-amplitude chirp, and only the filter's taps are tapered. This is the usual choice. Transmitters run most efficiently saturated at constant amplitude, and the taper can be changed in software. The filter no longer exactly matches the echo, so some SNR is lost: the *mismatch loss*.
- **Transmit pulse (matched).** The transmitted pulse itself is tapered and the filter matches it exactly. The sidelobes are lower still, but the transmitter must vary its amplitude, and it sends less energy for the same peak power. A Hamming taper on transmit costs 4.0 dB of SNR.

**The numbers** (LFM, BT = 91.5, all from the Readout tab):

| Window | Placement | PSLR (dB) | -3 dB width (µs) | Width vs no window | SNR loss (dB) |
| --- | --- | --- | --- | --- | --- |
| none |  | -13.4 | 1.77 | x1.00 | 0.00 |
| Taylor (nbar 5, -30 dB) | receive | -28.9 | 2.25 | x1.27 | 0.68 |
| Hann | receive | -31.5 | 2.88 | x1.63 | 1.77 |
| Hamming | receive | -40.4 | 2.61 | x1.48 | 1.35 |
| Blackman | receive | -41.0 | 3.29 | x1.86 | 2.38 |
| Chebyshev (60 dB design) | receive | -41.4 | 2.89 | x1.64 | 1.81 |
| Hamming | transmit | -49.6 | 3.44 | x1.95 | 4.01 |

What an engineer reads from this table:

- **Taylor** is the radar workhorse: it is designed for a specified sidelobe level (here -30 dB, and it delivers -28.9) with the smallest mainlobe and SNR penalty.
- **Hamming** gives the deepest sidelobes per dB of loss among the classic windows.
- **A design figure is not a guarantee.** The Chebyshev window is designed for -60 dB but only reaches -41 dB here. Tapering the time samples of a chirp only approximates tapering its spectrum, and the chirp's Fresnel ripples set a floor. That floor rises as BT falls, so short chirps disappoint.
- **There is no free lunch.** Every row that lowers sidelobes widens the mainlobe (worse resolution) and costs SNR. The NLFM from section 6 is the other route: it shapes the spectrum through the frequency sweep, so it gets -22 to -43 dB without any mismatch loss.

**Try it.**

1. Default scene, Output tab in dB, zoom on the target with the wheel. Cycle through the windows with *Receive filter* selected. Watch the sidelobes drop and the mainlobe fatten; read PSLR, width and SNR loss in the Readout tab each time.
2. Switch to *Transmit pulse* with Hamming. The sidelobes drop further, the peak is lower (less energy sent) and the readout's window SNR loss reads 4.01 dB.
3. Load *Strong + weak*. Find the window that reveals T2 with the smallest loss, then compare with NLFM (Low preset) and no window.

## 11. Noise and SNR: what compression gain really is

The matched filter adds up every sample of the echo coherently while noise adds up only in power. An echo 10 dB below the noise going in comes out 18.6 dB above it in the default scene.

**What you see.** Tick *Add noise* and set the input SNR. The Receiver plot now shows the noisy received signal, with the noise-free echo drawn in green underneath. The Output tab shows the noisy output with the noise-free output as a faint green reference. The Readout tab's per-target table lists, in dB, the input SNR, the predicted output SNR and the output SNR measured from the current noise realization.

**The definitions used in the app.**

- **Input SNR** is per sample: the echo's power in one sample over the noise power in the full sampled bandwidth fs. A 0 dB target has |s|² = 1, so the Input SNR slider (1 dB steps) or box sets it directly; a -6 dB target in the table gets 6 dB less.
- **Output SNR** is the peak output power over the mean output noise power.

**Why the gain is what it is.** At the peak, the filter adds N\_T = T x fs samples that all line up in phase, so the signal amplitude grows N\_T-fold and its power N\_T²-fold. The noise samples are independent, so their powers add: noise power grows only N\_T-fold. The ratio improves by N\_T:

```latex
\text{SNR}_{\text{out}} = \text{SNR}_{\text{in}} \cdot N_T = \text{SNR}_{\text{in}} \cdot T f_s \quad\Rightarrow\quad G = 10\log_{10}(BT) + 10\log_{10}(f_s/B)
```

The default gain is 19.6 + 9.0 = 28.6 dB. The second term appears only because the input SNR was defined over the sampled bandwidth fs, which is 8 times wider than the signal band B. Measured over the signal band alone, the gain would be the familiar 10 log10(BT). With oversampling set to 1 (fs = B) the two definitions agree, and the app's Monte Carlo test confirms it: 200 noise realizations at osf = 1 measured 9.51 dB against a predicted 9.59 dB (-10 dB in + 19.6 dB).

**What reduces the gain.** The predicted column subtracts everything the app knows costs SNR:

- window loss (section 10): 1.35 dB for Hamming on receive, 4.0 dB on transmit;
- eclipsing loss (section 8): the energy fraction blanked;
- Doppler mismatch (section 12): small for an LFM, large for phase codes.

**Why measured differs from predicted.** One noise realization is one roll of the dice: the peak sample is the signal plus a random noise phasor, so a single measurement scatters by roughly ±1 dB around the prediction. Press *New noise realization* a few times to see the measured column move while the predicted column stays put.

**Why this matters for detection.** A detector compares the output against a threshold set by the noise level. Single-pulse detection with high probability and a low false-alarm rate needs an output SNR of roughly 13 dB or more (the exact figure depends on the Pd, Pfa and target model you pick). Compression gain is what lets a radar reach that on echoes that are far below the noise at the antenna.

**Try it.** Noise on, input SNR -10 dB. In the Receiver plot the echo is invisible in the noise, but the Output tab shows a clear peak about 18.6 dB above the noise floor. Now set B to 0.25 MHz (halving BT): the predicted output falls by 3 dB. Set Window = Hamming: it falls by another 1.35 dB.

## 12. Doppler: why an LFM shifts and a phase code breaks

A moving target shifts the echo's frequency by f\_d = 2v/λ. An LFM turns that shift into a small range error and keeps almost all its gain. A phase code keeps its range but loses gain quickly.

**What you see.** Drag the *Doppler, all tgts* slider (in kHz, 0.5 kHz steps) to 20 kHz, or type 20000 into a target's Doppler column (Hz). On the Output tab the orange measured line moves 7.3 µs *earlier* than the red dashed true line, and the peak drops by 0.35 dB. With the Output axis on Range the labels read *T1 (73.15 km)* in red and *T1 (72.05 km)* in orange: a 1.10 km range error. The Readout tab's *Doppler peak shift, T1 (measured)* row gives -7.313 µs with its sign, the *LFM theory -f\_d T/B* row gives the formula's -7.32 µs beside it, and the per-target table's *Peak shift* column gives the shift for every target.

**Why an LFM shifts (range-Doppler coupling).** In an up-chirp, frequency and time are tied together: f(t) = -B/2 + (B/T) t. Adding f\_d to every frequency makes the echo look exactly like the chirp a little later in its sweep, as if it had started earlier. The filter therefore lines it up early:

```latex
\Delta t = -\frac{f_d\,T}{B}\ \ (\text{up-chirp}), \qquad +\frac{f_d\,T}{B}\ \ (\text{down-chirp}), \qquad \text{peak loss} \approx 20\log_{10}\!\left(1-\frac{|f_d|}{B}\right)
```

At 20 kHz: 7.32 µs = 1.10 km of range error and -0.35 dB, both of which the app's test confirms. The peak loss is small because only the part of the echo's sweep that still overlaps the filter's band, a fraction 1 - |f\_d|/B, contributes.

**How big is that in practice?** At a 500 MHz carrier (λ = 0.6 m), 20 kHz is a closing speed of 6 km/s, a ballistic missile. An airliner at 300 m/s gives f\_d = 1 kHz: a 0.37 µs (55 m) shift, well inside one 300 m cell, and 0.02 dB of loss. That is what *Doppler tolerant* means: the LFM barely notices ordinary target speeds. For fast targets the range bias is real, and radars cancel it by pairing an up-chirp with a down-chirp (the biases have opposite signs) or by correcting with a measured Doppler.

**Why a phase code breaks.** A phase code has no frequency-time ridge to slide along. Doppler instead adds a phase ramp of f\_d x T cycles across the pulse, which progressively scrambles the chip phases until the code no longer matches the filter. For Barker-13 (T = 26 µs): 5 kHz costs only 0.2 dB, but 20 kHz (about half a cycle across the pulse) costs 4.3 dB, and the sidelobes rise.

**NLFM and the rectangular pulse.** The LFM formula does not carry over to other waveforms, so trust the orange measured line. The NLFM's f(t) is flattest in the middle, where its slope is lowest, so a given Doppler slides the match further along the sweep. At 20 kHz the GetParams NLFM shifts -12.0 µs (1.80 km) and loses 1.56 dB, against -7.3 µs for the LFM; the readout's LFM-theory row says n/a for it. A rectangular pulse has no frequency-time ridge, so it shows no shift at small Doppler (none at 1 kHz). Once f\_d x T nears 1 (about 5 kHz here), the Doppler phase ramp breaks its peak up, and the highest remaining point can land far from the true range: 83 µs off at 5 kHz.

**Doppler within a pulse versus across pulses.** This app shows Doppler *within* a single pulse: its effect on compression. A real radar measures velocity *across* many pulses, from the phase change of the compressed peak from one PRI to the next. That is where the PRF's Doppler limits from section 7 come in, and it is the subject of the next app in this series.

**Try it.**

1. LFM, Doppler slider at 20 kHz, Output axis Range, zoom on the target: the orange measured line sits about 1.1 km short of the red true line (72.05 against 73.15 km). Set Chirp direction to Down: it moves 1.1 km beyond instead, and the two labels swap sides as the lines cross.
2. Back to Up, drag the Doppler slider slowly from +20 down to -20 kHz: the orange line walks across the red one and the shift reverses.
3. Switch to NLFM at +20 kHz: the shift grows to 1.80 km, and the LFM-theory row reads n/a.
4. Switch to Phase code, Barker-13. Step Doppler through 0, 5, 10 and 20 kHz and watch the peak fall while the orange line stays on the red one.

## 13. Baseband and passband

The radar transmits and receives real signals on a carrier of hundreds of MHz. The receiver strips the carrier off and keeps only the complex envelope, which carries all the information. Everything else in the app works on that baseband envelope.

**Passband** is the real signal that actually travels through the air, occupying a band around the carrier f\_c. **Baseband** is its complex envelope s(t), the same information shifted down to sit around 0 Hz. The two are tied together exactly:

```latex
s_{\text{RF}}(t) = \operatorname{Re}\{\,s(t)\,e^{j2\pi f_c t}\,\} = A(t)\cos\big(2\pi f_c t + \varphi(t)\big)
```

The carrier is just transport. The amplitude A(t) and phase φ(t), which hold the chirp, the code, the Doppler and the target's range, all live in s(t).

![Receiver chain from antenna to detector · the app models the highlighted stage](images/mfe_receiver_chain.png)

The receiver mixes the RF echo with a cosine and a sine at f\_c, giving the I and Q rails, then low-pass filters away the image at 2f\_c and samples what is left. The app's received signal x is the output of that chain.

**Why engineers process at baseband.**

- **Sample rate.** Sampling the RF directly would need more than 1.1 GHz for a 550 MHz carrier. The baseband signal is only 0.5 MHz wide, and complex samples at fs = B or above capture it; GetParams uses 1 MHz. That is over 1000 times fewer samples for the same information.
- **Nothing is lost.** Because f\_c is known, s(t) rebuilds the RF signal exactly through the equation above.
- **The filter result is the same.** Filtering the real RF echo with a real RF matched filter gives an output that oscillates at the carrier inside an envelope equal to the baseband |y(τ)|. Filtering at baseband gives that envelope directly.
- **Doppler shows up directly.** A Doppler shift is a frequency offset of the envelope, which is easy to measure across pulses at baseband.

**The Passband view.** Tick *Passband (real RF) view*. The app rebuilds the scene on a fine grid with a display carrier f\_c = (f\_c/B) x B. The default is 2B = 1 MHz, scaled down from the real 500 MHz so the cycles can be seen. Then:

- the Receiver plot shows the real RF filter and the real RF echo, with the dashed envelope |x| around the echo;
- the Product tab shows a real product oscillating at twice the carrier, whose area is the RF output;
- the Output tab shows 2y\_p, the RF output, oscillating at the carrier inside a dashed envelope equal to the baseband |y|.

The envelope match is the teaching point: for the LFM the app's test finds the RF envelope within 0.1% of the baseband |y|. For phase codes it is within 4% at the chips' sharp corners, because square chips have a very wide spectrum and a 1 MHz display carrier is too low to keep it clear of 0 Hz. At a real 500 MHz carrier that problem disappears.

**Try it.** Default LFM, tick Passband. With the mouse wheel, zoom into the output around the target peak until single carrier cycles appear; the dashed envelope traces exactly the baseband peak you saw before. Raise f\_c / B from 2 to 6: the cycles get denser, but the envelope, and so the information, does not change.

## 14. Sampling and oversampling

The app samples at fs = osf x B. At GetParams' 2x a target that falls between two samples can lose up to 0.9 dB of peak (straddle loss); at the app's default 8x the loss is under 0.1 dB and the curves look smooth.

**What you see.** Set *Oversampling fs/B* to *2 (as processed)*, the rate GetParams actually processes at (fs = 1 MHz). The traces become visibly coarse: the compressed mainlobe, only about 4 samples wide between nulls, is drawn with a few straight segments.

**Why 2x is enough to keep the information.** A complex baseband signal of bandwidth B needs complex samples at fs >= B (complex Nyquist). Sampling at 2B already keeps everything. Oversampling does not add information; it adds samples, which is why the app uses 8x for display.

**Where oversampling still matters: straddle loss.** The detector only sees the output at sample instants. If the true peak falls halfway between two samples, the largest sample is below the true peak:

| fs / B | Worst-case straddle loss (LFM, this scene) |
| --- | --- |
| 2 (GetParams) | -0.92 dB |
| 8 (app default) | -0.06 dB |

A real system either accepts that loss in its detection budget, interpolates between samples, or oversamples. The SNR readouts also include a 10 log10(fs/B) term (section 11) because the input SNR is defined in the sampled bandwidth.

**Try it.** Compare oversampling 2 and 8 on the default target with the output zoomed tight around the peak. Then load *Two targets, resolvable* at 2x: the two peaks are still clearly separated, because resolution is set by B, not by fs.

## 15. A guided lab sequence

These eight labs build on each other and take about an hour together. Relaunch the app before each lab so you start from the defaults. Write down your numbers; the expected values come from the default scenario.

1. **Watch compression happen (sections 4, 5).**
   - Product tab. Drag time from 300 to 520 µs slowly, then press Play at Speed 20 µs/s.
   - Expect: the product oscillates with area near 0 until t = 488 µs, where it becomes an all-positive block with area 1.000 and the output hits 0 dB.
   - Question: a hardware (causal) filter would peak at 671 µs, when the echo's last sample enters the line. Why does the app show the peak at 488 µs, and why is that the right time to report?
2. **What compression buys (sections 2, 6).**
   - Note the readout's -3 dB width for Rectangular, LFM and NLFM (GetParams).
   - Expect: 107 µs, 1.77 µs, 2.78 µs. Then load *Two targets, resolvable* and repeat: only the LFM separates them cleanly (33 dB dip); the NLFM barely does (0.3 dB).
   - Question: what single parameter would you change to let the NLFM resolve them?
3. **The PRF trade (section 7).**
   - Drag the PRF slider through 300, 820 and 3000 Hz. Record T, BT, compression gain, unambiguous range and resolution.
   - Expect the table in section 7: gain from 24.0 to 14.0 dB, unambiguous range from 500 to 50 km, resolution fixed at 300 m.
   - Question: GetParams uses PRFs between 580 and 820 Hz. What does it give up compared with 300 Hz, and what does it gain?
4. **Blind and ambiguous ranges (section 8).**
   - Eclipsing on. Load the Eclipsed-target preset; then drag T1's range slider from 30 km to 0 km.
   - Expect: -3.0 dB energy and a -6.0 dB peak at the preset; total loss at 0 km, where the whole echo falls inside the blank (a recovery time t\_rec widens that fully blind zone to c t\_rec / 2). Then load Range-ambiguous: the target appears at 45.7 km instead of 228.6 km.
5. **Sidelobes and windows (sections 9, 10).**
   - Load *Strong + weak*. Try no window, Taylor, Hamming and Hamming on transmit, then NLFM (Low).
   - Expect: the -30 dB target is hidden with no window and appears with Hamming (about -31 dB). Record the SNR loss for each option: 0, 0.68, 1.35, 4.01 dB, and 0 for the NLFM.
   - Question: which would you fly, and why?
6. **Compression gain against noise (section 11).**
   - Noise on, input SNR -10 dB. Read predicted and measured output SNR; press New noise realization five times.
   - Expect: predicted 18.6 dB; measured scatters around it by about 1 dB. Halve B: predicted falls 3 dB.
7. **Doppler (section 12).**
   - LFM, Doppler slider at +20 kHz, Output axis Range: the orange measured line sits 1.10 km short of the red true line (72.05 against 73.15 km), 0.35 dB down. Down-chirp: 1.10 km long, labels swapped. NLFM: 1.80 km short.
   - Barker-13, Doppler 0, 5, 10 and 20 kHz: the peak stays put but falls, to -4.3 dB at 20 kHz.
   - Question: which waveform would you choose for a fast missile, and how would you remove its range bias?
8. **Passband (section 13).**
   - Passband view on; zoom the output to the peak until carrier cycles appear. Change f\_c / B from 2 to 6.
   - Expect: the cycles get denser; the dashed envelope does not move and equals the baseband |y| you saw with passband off.

## 16. Quick reference

**Equations used in the app** (default values in brackets):

| Quantity | Formula | Default |
| --- | --- | --- |
| Range from delay | R = c t / 2 | 488 µs = 73.15 km |
| PRI, duty factor | PRI = 1 / PRF, d = T / PRI | 1220 µs, 0.15 |
| Range resolution | ΔR = c / (2B) | 300 m |
| Uncompressed resolution | c T / 2 | 27.4 km |
| Time-bandwidth product | BT | 91.5 |
| Compression gain | 10 log10(BT) | 19.6 dB |
| Matched-filter SNR gain (noise in fs) | 10 log10(T fs) = 10 log10(BT) + 10 log10(fs/B) | 28.6 dB |
| Unambiguous range | R\_ua = c / (2 PRF) | 182.9 km |
| Blind zone | c (T + t\_rec) / 2 | 27.4 km |
| Doppler shift | f\_d = 2 v / λ | 1 kHz at 300 m/s, 500 MHz |
| LFM Doppler peak shift | -f\_d T / B (up-chirp) | -7.32 µs at 20 kHz (NLFM measures -12.0 µs) |
| LFM Doppler peak loss | 20 log10(1 - abs(f\_d) / B) | -0.35 dB at 20 kHz |
| Eclipse loss | energy fraction f blanked; peak drops 20 log10(1 - f) | -6 dB peak at f = 0.5 |
| Matched filter | h(u) = s\*(T - u); peak at t\_k (latency T removed) | 488 µs (at f\_d = 0) |
| RF from baseband | s\_RF = Re{ s(t) e^(j2π f\_c t) } |  |

**Glossary**

| Term | Meaning |
| --- | --- |
| Baseband | The complex envelope of the signal, centred at 0 Hz, carrier removed. |
| Passband (RF) | The real signal on its carrier, as transmitted and received. |
| I / Q | Real (in-phase) and imaginary (quadrature) parts of the baseband signal. |
| Matched filter | The filter whose impulse response is the time-reversed conjugate pulse; maximizes output SNR in white noise. |
| Pulse compression | Using a modulated long pulse plus a matched filter to get the resolution of a short pulse. |
| LFM / chirp | Pulse whose frequency sweeps linearly across B. |
| NLFM | Pulse whose frequency sweep is nonlinear, shaping its spectrum to lower sidelobes. |
| Barker / Frank code | Binary / polyphase phase codes with low autocorrelation sidelobes. |
| Mainlobe | The central peak of the compressed pulse; its width sets resolution. |
| PSLR | Peak sidelobe level relative to the mainlobe peak (dB). |
| ISLR | Total sidelobe energy relative to the mainlobe energy (dB). |
| Window / taper | Amplitude weighting that lowers sidelobes at the cost of mainlobe width and SNR. |
| Mismatch loss | SNR lost because the receive filter no longer exactly matches the echo. |
| Eclipsing | Loss of echo while the receiver is blanked during transmit. |
| Range ambiguity | An echo arriving after the next pulse appears at a false, shorter range. |
| Range-Doppler coupling | An LFM's Doppler shift appearing as a range shift. |
| Straddle loss | Peak loss when the true peak falls between output samples. |
| PRF / PRI | Pulse repetition frequency and its inverse, the pulse repetition interval. |
| Duty factor | Fraction of time spent transmitting, T / PRI. |
| CFAR, M-of-N | Detection stages after the matched filter (adaptive threshold, then confirmation across looks). |
