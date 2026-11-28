# FFT Explorer: A Guided Tour of the DFT and the FFT

Nov 28, 2026 · @Blaine Arihara

## How to use this guide

This guide walks through the FFT Explorer the way a signal-processing engineer would walk a student through a lab bench: one idea at a time, what to look at on screen, the math behind it, and a short experiment whose result you can predict. It assumes you know what a sine wave, a sample rate and a decibel are. It does not assume you have used the DFT before.

The app teaches one central idea. **The DFT is a bank of filters: each output is the signal multiplied by a complex sinusoid and summed. The FFT is a fast way to compute one particular bank.** Every other topic, from leakage and windows to zero padding and processing gain, follows from where those filters sit and what shape they have.

Open the app from the project folder:

```matlab
setupPaths
app = FFTExplorer;
```

Every number quoted here was produced by the app's own core (`+core/+fft`), with the same settings as the named preset, by `scripts/fftDocNumbers.m`. If you load the same preset you will see the same values in the plots and the Readout tab. The companion script `apps/FFTScript.m` computes the same math in about 180 plain lines, one `%%` section per idea, so you can step through it with breakpoints.

**The default scenario** (what the app shows at launch, and the starting point of every preset):

| Quantity | Default | Why |
| --- | --- | --- |
| Sample rate fs | 1 kHz | Round numbers |
| Sample interval Δt = 1/fs | 1 ms |  |
| Duration T | 64 ms | Gives a power-of-2 record |
| Samples N = T·fs | 64 | The radix-2 FFT needs a power of 2 |
| Bin spacing fs/N = 1/T | 15.625 Hz | The frequency resolution |
| Signal | one real tone, 1 V at 125 Hz, phase 0° | 125 Hz is exactly bin 8 |
| Window | Rectangular (none) | Nothing hidden |
| Transform | DFT filter bank, 0 to 500 Hz in steps of 15.625 Hz | 33 filters, exactly on the FFT grid |

**How the guide is organised:**

- **Section 1** is a tour of the window. Read it once with the app open.
- **Sections 2 to 6** build the transform: why multiplying and summing detects a frequency, what sampling fixes, one filter by hand, a bank of filters, and the FFT as the fast bank.
- **Section 7** explains how to read and scale what the spectrum plot shows.
- **Sections 8 to 12** take one effect at a time: leakage and scalloping, windows, resolution versus zero padding, aliasing and the mirror image, and noise and processing gain.
- **Section 13** is a set of labs, and **Section 14** is a reference card.

Conventions: frequencies in Hz, amplitudes in volts (V), levels in dB relative to 1 V unless stated. "Bin" means one step of fs/N on the FFT's frequency grid, so a tone "on bin 8" is at 8 × 15.625 = 125 Hz, and a tone "at 8.5 bins" sits halfway between two bins.

## 1. A tour of the window

The window follows the order in which a spectrum is made: build a signal, sample it, transform it. The controls on the left are numbered in that order, the time-domain plot sits at the top right, the transform's views sit in tabs below it, and the tone list and Readout sit along the bottom.

| Region | What it shows | What to look for |
| --- | --- | --- |
| **Preset** (top of the controls) | Seventeen teaching cases, each named after its lesson. Loading one replaces every setting. | Start each lab from a preset, so your numbers match the guide's. |
| **1. Signal** | Real cosines or complex exponentials, *Add a tone* (up to 8), a DC offset, and white noise with an SNR slider and *New noise realization*. | Each tone's frequency, amplitude and phase live in the **Tones** tab at the bottom. |
| **2. Sampling (time domain)** | Duration T, sample rate fs and sample interval Δt = 1/fs, each a slider plus a box. fs and Δt are linked: move one and the other follows. *Samples N = T f\_s* is shown. *Show* toggles the continuous signal x(t) and the discrete samples x\[n\]. | N is what the transform sees. It has to be a whole number, so T is rounded to whole samples. |
| **3. Transform (frequency domain)** | *Method*: DFT (filter bank) or FFT. For the bank: *DFT bank from … to* (Hz), *filter spacing* and *number of filters M* (linked), *Match FFT grid*, *Full band*, *Overlay the FFT bins*, and *Each filter's response (passband)*. For the FFT: *FFT zero padding*. *Window (both)* applies to either method. | The bank is where most lessons happen. Section 5 explains each control. |
| **Display** | *Spectrum view* (magnitude, power spectrum, PSD, phase, real & imaginary), *Magnitude in dB*, *Amplitude scaling*, *FFT frequency range* (one-sided, two-sided), *Frequency axis* (Hz, bin k, cycles/sample), and a phase mask. | Section 7 explains the scaling choices. |
| **Time-domain plot** (top) | The continuous signal (grey), its samples (stems), and, with a window, the window shape and the windowed samples. Optionally the periodic extension the DFT assumes. | Section 8 uses the periodic extension to explain leakage. |
| **DFT / FFT spectrum** tab | One stem per filter (DFT) or per bin (FFT), the DTFT behind them as a thin line, the true tone frequencies as markers, and in DFT mode the FFT bins for comparison. | The DTFT is the continuous curve both methods sample. Where a stem lands on it is the whole story. |
| **Magnitude & phase** tab | Magnitude and phase of every output, one above the other. | Phase is only meaningful where the magnitude is large; quieter bins are hidden below the mask level. |
| **Bin explorer (one filter)** tab | One filter (or one FFT bin) as a correlation: its complex sinusoid, the products sample by sample, and the phasor walk that sums them. | Section 4. The single most useful tab for intuition. |
| **Window** tab | The window's shape and spectrum, with ENBW, scalloping loss and sidelobe level. | Section 9. |
| **How the FFT works** tab | An 8-point radix-2 butterfly, stage by stage (*Highlight stage*), and a cost plot of N² against (N/2)log₂N with your bank's M·N marked. | Section 6. |
| **Slider row** | The filter m (DFT) or bin k (FFT) shown in the Bin explorer, *Peak* (jump to the largest output), *Reset zoom*. | The selected filter is a green marker on the spectrum plots. |
| **Tones** / **Readout** tabs (bottom) | The tone table (Add, Remove) with one frequency slider per tone in 1/20-bin steps; the Readout lists sampling, bank, bank-versus-FFT agreement, operation counts, window figures and per-tone readings. | Drag a tone slider slowly across a bin to watch scalloping happen (Section 8). |

The mouse wheel zooms every plot and dragging pans it. *Reset zoom* restores the full view. Re-loading a preset restores every default.

## 2. The big idea: a spectrum is a bank of correlators

To ask "how much of frequency f is in this signal?", multiply the signal by a complex sinusoid at f, and add up the products. That one sentence is the DFT.

```latex
Y(f) = \sum_{n=0}^{N-1} x[n]\, w[n]\, e^{-j 2\pi f n / f_s}
```

Here x\[n\] are the N samples, w\[n\] is the window (all ones when there is none), and f is the frequency you are asking about. Each such sum is one **filter**. A set of them at frequencies f₀, f₁, … is a **filter bank**, and its outputs, drawn against frequency, are a spectrum.

**Why multiplying and summing detects a tone.** Write a tone as a sum of two rotating phasors, A cos(2πf₀t) = (A/2)(e^{j2πf₀t} + e^{−j2πf₀t}). Multiplying by e^{−j2πft} spins every phasor backwards at f:

- At f = f₀, the first phasor stops spinning. Every product points the same way, and N of them add up to (A/2)·N. The output is large.
- At any other f, every product keeps rotating. Over the record they point in many directions and mostly cancel. The output is small.

So each filter is a frequency detector: it responds strongly to a tone at its own frequency and weakly to the rest. How weakly, and how fast that response falls off, is the filter's **shape**. For the rectangular window it is the Dirichlet kernel (a periodic sinc), whose first sidelobes are 13.3 dB below the peak and whose first nulls sit one bin either side of the centre (Section 9).

**The DTFT.** If you could place a filter at *every* frequency, you would get a continuous curve, the discrete-time Fourier transform (DTFT) of the record. The app draws it as the thin line behind the stems. The DFT bank and the FFT both just sample that curve at a set of frequencies. Every result in this guide is a statement about where those samples land on the DTFT.

**What you see.** At launch, the spectrum tab shows one tall stem at 125 Hz reading 1.000 V, and every other stem at zero (the largest is 1e-15 V, which is rounding error). The thin DTFT line has a mainlobe centred on 125 Hz with nulls exactly where the other stems sit.

**Try it.** Open the **Bin explorer** tab with the slider on filter 8. The phasor walk runs in a straight line: 64 steps of 0.5 V, ending at |Y| = 32 (the small wiggles along it come from the tone's mirror image at −125 Hz). Move the slider to filter 9. The walk curls round a full circle and ends where it started: the output is zero. Section 4 explains why it closes exactly, and why 32 is read as 1 V.

## 3. Sampling: what fs and T decide

Two numbers fix everything the transform can tell you: the sample rate fs, and the record length T. Their product is the number of samples, N = T·fs.

| Quantity | Formula | Default | What it limits |
| --- | --- | --- | --- |
| Sample interval | Δt = 1/fs | 1 ms |  |
| Samples | N = T·fs | 64 | The FFT's length; the cost of the transform |
| Highest unambiguous frequency (Nyquist) | fs/2 | 500 Hz | Anything above it aliases (Section 11) |
| Frequency resolution | 1/T = fs/N | 15.625 Hz | How close two tones can be and still be told apart (Section 10) |
| FFT bin spacing | fs/N\_FFT | 15.625 Hz (no padding) | Where the FFT samples the DTFT |

Two things are worth noticing:

- **Resolution depends only on T.** Doubling fs at fixed T doubles N and doubles the Nyquist frequency, but the bins stay 1/T = 15.625 Hz apart. Only a longer record sharpens the filters.
- **N must be a whole number.** The app rounds T to whole samples and shows the N it is actually using. N must be between 4 and 8192.

**What you see.** The top plot shows the continuous signal x(t) in grey and its samples x\[n\] = x(nΔt) as stems, over the 64 ms record. With *Show* → *Continuous signal* off, you see only what the transform sees: 64 numbers.

**Why.** The transform never sees x(t). It sees 64 numbers spaced 1 ms apart. Everything it reports, including what it assumes happens outside the record (Section 8), follows from those 64 numbers.

**Try it.** From the default preset, drag **Sample rate fs** from 1 kHz to 2 kHz. N goes from 64 to 128, Nyquist goes to 1 kHz, and the bin spacing stays 15.625 Hz. Then put fs back and drag **Duration T** from 64 ms to 128 ms: N goes to 128 again, but now the bins are 7.8125 Hz apart and the mainlobe of the DTFT is half as wide.

## 4. One filter by hand: the Bin explorer and the phasor walk

The Bin explorer shows one filter's sum being built, one sample at a time. It is the clearest picture of what the DFT does.

**What you see.** Two panels for the selected filter m at frequency f\_m:

1. **The correlation, sample by sample** (wide panel): the windowed samples x\[n\]w\[n\] as stems; the filter's cosine and −sine at f\_m (scaled to fit), which together make the complex sinusoid e^{−j2πf\_m n/fs}; and, as bars, the real part of each product x\[n\]w\[n\]e^{−j2πf\_m n/fs}. The bars sum to the output's real part.
2. **The phasor walk** (square panel, real against imaginary): the products laid end to end, head to tail, in the complex plane. Where the walk ends is the filter's output Y(f\_m). Its length is the magnitude and its direction is the phase.

The readout beside it gives f\_m in **cycles per record**, f\_m·T. That number decides how the walk behaves.

**Why the walk closes.** After multiplying, a tone at f₀ becomes a phasor rotating at the difference frequency f₀ − f\_m. Over the record it turns (f₀ − f\_m)·T times:

- **0 turns** (filter on the tone): every step points the same way. The walk is a straight line of length (A/2)·N for a real tone, A·N for a complex one.
- **A whole number of turns** (1, 2, 3, …): the walk goes round full circles and returns to its start. The output is exactly zero. This is why, with the tone on bin 8, every other FFT bin reads zero: bins sit a whole number of cycles per record apart.
- **A fraction of a turn**: the walk ends part-way round a circle. The output is neither the full value nor zero. Half a turn gives a semicircle whose chord is 2/π = 0.637 of the straight-line length, a loss of 3.92 dB. That is the scalloping loss of Section 8.

**Reading the length as a voltage.** The raw output for a 1 V tone on bin 8 is |Y| = 32: 64 samples, each contributing 0.5 V (half the cosine's amplitude sits at +125 Hz, half at −125 Hz). With *Amplitude scaling* → *Tone amplitude*, the app divides by S₁/2, where S₁ = Σw\[n\] is the window's sum (64 with no window). So it reads 2 × 32 / 64 = 1.000 V.

```latex
\hat{A} = \frac{2\,|Y(f_m)|}{S_1}, \qquad S_1 = \sum_{n=0}^{N-1} w[n]
```

For bin 0 (DC) and for a complex signal the factor of 2 is dropped, because there is no mirror image to add back.

**Try it.**

- Default preset, Bin explorer, filter 8: a straight walk of length 32, read as 1.000 V.
- Filter 9: one full circle, output 0.
- Filter 10: two full circles, output 0.
- Load *Tone between bins: leakage* (the tone at 8.5 bins = 132.8 Hz). Filters 8 and 9 each show about half a turn and read 0.62 and 0.65 V. That is about −3.9 dB; the two differ slightly because the mirror image at −132.8 Hz leaks in unevenly.

## 5. The DFT filter bank: you decide where the filters sit

A filter bank is just many filters from Section 4, at evenly spaced frequencies you choose:

```latex
f_m = f_{\min} + m\,\Delta f_{\text{bank}}, \qquad m = 0, 1, \ldots, M-1, \qquad M = \frac{f_{\max} - f_{\min}}{\Delta f_{\text{bank}}} + 1
```

**The controls.** *DFT bank from … to* sets f\_min and f\_max. The *filter spacing* and *number of filters M* sliders are linked by the formula above: change one and the other follows. *Match FFT grid* sets the spacing to fs/N over the full band; *Full band* sets the range to 0 … fs/2 (real) or −fs/2 … fs/2 (complex) without changing the spacing. *Each filter's response (passband)* draws every filter's response as a faint curve, so you can see the bank as a row of overlapping passbands. *Overlay the FFT bins* puts the FFT's outputs on the same plot as red circles.

Each stem is one filter's output, plotted at that filter's frequency. Four presets show what the bank's layout does:

| Preset | Bank | What happens | Lesson |
| --- | --- | --- | --- |
| *DFT bank on the FFT grid* | 64 filters, 0 to 984.4 Hz, spacing fs/N | The bank's outputs equal the FFT bins to 2.6e-13. The upper half mirrors the lower half (difference 3e-13). | The FFT **is** this bank. A real signal's spectrum above fs/2 is the mirror image of the part below. |
| *Finer bank = zero padding* | 129 filters, spacing fs/(4N) = 3.906 Hz | Same values as a 4× zero-padded FFT (difference 1.2e-13). The tone at 132.8 Hz now has a filter on it, reading 1.000 V. | More filters sample the same DTFT more densely. Resolution is unchanged (Section 10). |
| *Coarse bank: filters miss the tone* | 17 filters, spacing 2 bins = 31.25 Hz | The tone at 140.6 Hz (bin 9) sits exactly between two filters, on a null of both. Every output is below 1e-14 V, although the DTFT peaks at 1.000 V there. | A bank only sees what its filters cover. Spacing wider than the filter's mainlobe leaves gaps. |
| *Zoom: narrow band, fine spacing* | 201 filters, 80 to 180 Hz, spacing 0.5 Hz | The filter at 133.0 Hz reads 1.000 V for the tone at 132.81 Hz. The FFT's nearest bin, 140.6 Hz, reads 0.651 V (−3.73 dB). | A bank can put all its filters where you are looking. The FFT cannot: its grid is fixed by N\_FFT. |

**What you see.** On the coarse preset, turn on *Each filter's response (passband)*. The tone's line falls in the gap between two passbands, where both have a null. On the zoom preset, the stems trace the DTFT's mainlobe and first sidelobes in fine detail.

**The cost.** Each filter costs N complex multiplies, so a bank costs M·N. The zoom bank costs 201 × 64 = 12,864 multiplies; an FFT of the same record costs 192. A bank is worth its cost when you need filters off the FFT grid, or only in a narrow band. When you want the whole band on the grid fs/N, the FFT computes exactly the same numbers far more cheaply.

## 6. The FFT: the same bank, computed fast

The FFT computes exactly one bank: N filters at f\_k = k·fs/N, k = 0 … N−1, covering 0 to fs. Written out, that bank is the DFT:

```latex
X[k] = \sum_{n=0}^{N-1} x[n]\,w[n]\, e^{-j 2\pi k n / N}, \qquad k = 0, 1, \ldots, N-1
```

Computed directly, that is N filters × N samples = N² complex multiplies. The FFT gets the same N numbers in (N/2)·log₂N.

**How the trick works (radix-2, decimation in time).** Split the samples into the even-numbered and the odd-numbered ones. Each half is an N/2-point DFT. Because the complex sinusoids repeat, the full N-point DFT is rebuilt from the two halves with one multiply per pair:

```latex
X[k] = E[k] + W_N^{k}\,O[k], \qquad X[k + N/2] = E[k] - W_N^{k}\,O[k], \qquad W_N = e^{-j 2\pi / N}
```

That pair of equations is one **butterfly**: one multiply by the "twiddle factor" W\_N^k, one add and one subtract. Split each half again and again, log₂N times, down to one-point DFTs (which are just the samples). Each of the log₂N stages has N/2 butterflies, so the whole FFT costs (N/2)log₂N multiplies. The splitting reorders the input into **bit-reversed** order: for N = 8, the samples enter as 0, 4, 2, 6, 1, 5, 3, 7.

**What you see.** The *How the FFT works* tab draws the 8-point butterfly network, run on the first 8 samples of x\[n\]w\[n\], with every output's magnitude printed. *Highlight stage* steps through its three stages: stage 1 combines pairs of one-point DFTs, stage 2 builds 4-point DFTs, stage 3 builds the 8-point result. The plot to its right compares the two costs against N on log axes and marks where your current bank's M·N falls.

| N | Direct DFT, N² | FFT, (N/2)log₂N | FFT is faster by |
| --- | --- | --- | --- |
| 8 | 64 | 12 | 5× |
| 64 (default) | 4,096 | 192 | 21× |
| 1,024 | 1,048,576 | 5,120 | 205× |
| 4,096 | 16,777,216 | 24,576 | 683× |

**Why it matters.** The saving grows with N, which is why the FFT made long records and real-time spectrum analysis practical. It changes nothing about the answer: with *Method* → *DFT (filter bank)*, *Match FFT grid*, and the full 0 … fs range, the bank's outputs equal the FFT's to about 1e-13, which is floating-point rounding.

**Limits of the radix-2 FFT.** It needs N\_FFT to be a power of 2. MATLAB's fft (which the app uses) handles any length with other factorizations, so the app accepts any N, but it only reports the radix-2 count (N/2)log₂N when N\_FFT is a power of 2. Either way the FFT only gives the grid k·fs/N\_FFT. To place filters anywhere, you need the bank (Section 5) or zero padding (Section 10).

**Try it.** Default preset. Note the Readout's operation counts: DFT 4,096, FFT 192, bank M·N = 33 × 64 = 2,112. Set T to 1.024 s (N = 1,024) and read them again.

## 7. Reading the spectrum: magnitude, power, PSD and phase

The same complex outputs X can be drawn five ways (*Spectrum view*), and each needs its own scaling to mean something physical. The app's scalings use the window's two sums, S₁ = Σw\[n\] and S₂ = Σw\[n\]² (both 64 with no window), and a side factor of 2 for real signals:

| Spectrum view | Plotted value (real signal, one-sided) | A 1 V tone on a bin reads | Use it for |
| --- | --- | --- | --- |
| Magnitude, *Tone amplitude* | 2\|X\| / S₁ | 1 V | Reading a tone's amplitude directly |
| Magnitude, *Raw \|X\[k\]\|* | \|X\| | 32 (= A·N/2) | Seeing what fft() actually returns |
| Power spectrum | 2\|X\|² / S₁² | 0.5 V² (−3.0 dB) | Tone powers: a tone reads A²/2, its mean-square value |
| PSD | 2\|X\|² / (fs·S₂) | depends on fs and the window | Noise: a noise floor in V²/Hz that does not change with N or the window |
| Phase | angle(X) in degrees | the tone's phase | Timing between tones; hidden on bins far below the peak |
| Real & imaginary | Re and Im of the scaled X | 1 and 0 (phase 0) | Seeing the cos and sin parts separately |

**Why the factor of 2.** A real cosine is two phasors, at +f and −f, each carrying half the amplitude (Section 2). A one-sided plot shows only 0 … fs/2, so the app adds the −f half back by doubling. It does not double bin 0 (DC) or bin N/2 (Nyquist), which have no mirror partner. Set *Method* to FFT and *FFT frequency range* to *Two-sided (centred)*, and the doubling stops: the 1 V tone shows as two 0.5 V lines, at +125 Hz and −125 Hz.

**Power spectrum versus PSD.** A tone's energy sits in one bin, so its height in the power spectrum is the same whatever N is. Noise spreads over all bins, so its per-bin power falls as N grows (each bin is narrower). The PSD divides by the bin's noise bandwidth (fs·S₂/S₁² Hz), so a noise floor reads the same density at any N or window, while a tone's PSD height grows with N. Use the power spectrum for tones and the PSD for noise. Section 12 puts numbers on this.

**Decibels.** *Magnitude in dB* plots 20log₁₀ of the magnitude (so 1 V = 0 dB); the power and PSD views are always in dB, as 10log₁₀. The same tone therefore reads 0 dB in magnitude and −3.0 dB in power. The 1/2 is the mean square of a cosine, not a loss.

**Phase.** With the tone exactly on bin 8, X\[8\]'s phase is the tone's phase: load *Phase of a tone (60 deg)* and bin 8 reads 60.00°. Off a bin, the phase also picks up the filter's own phase slope. The same 60° tone moved to 8.5 bins reads 150.46° on bin 8. Phase is meaningless where there is no signal (it is the angle of rounding noise), so the app hides it on bins more than *Phase: hide below* (40 dB) under the peak.

**DC.** Load *DC offset: bin 0*: a 0.5 V offset adds X\[0\] = 0.5 × 64 = 32, read as 32/64 = 0.500 V. It is not doubled. The tone on bin 8 still reads 1.000 V.

**Try it.** Default preset. Step *Spectrum view* through Magnitude (1.000 V), Power spectrum (−3.0 dB), Real & imaginary (Re 1.000, Im 0). Then set *Amplitude scaling* to *Raw* and read 32.

## 8. Leakage and scalloping: a tone between bins

When a tone does not sit on a bin, two things go wrong at once: its peak reads low (**scalloping**), and its energy spreads into every other bin (**leakage**). Both come from the same cause.

**What you see.** Load *Tone between bins: leakage*: the 1 V tone moves from bin 8 to bin 8.5 (132.8 Hz), with the spectrum in dB.

- The two nearest bins, 8 and 9, read 0.622 V and 0.651 V (−4.12 and −3.73 dB). Neither reads 1 V, though the DTFT peak between them is still 1.000 V.
- Bins 7 and 10 read about −14 and −13 dB. Even bins 0 and 32, 8 and 24 bins away, read −30 dB. All 33 bins are within 40 dB of the tone.

**Why: the record is treated as one period.** The DFT only uses N samples, and its complex sinusoids are periodic over the record. So, in effect, it assumes the record repeats forever. Turn on *Display* → *Periodic extension (what the DFT assumes)*, which draws copies of the record either side of it in the time plot. With the tone on bin 8 the copies join seamlessly, because the record holds exactly 8 cycles. At 8.5 bins it holds 8.5 cycles: the record ends at a trough while the next copy starts at a crest, so there is a jump at every join. A jump needs many frequencies to make, and that spread is leakage.

In filter terms (Section 4): the tone is now half a cycle per record away from filter 8 and filter 9, so both walks end halfway round a circle. Every other filter is a whole number plus a half of a turn away, so none of their walks close either.

**Scalloping loss.** As a tone slides from on a bin to halfway between two bins, the nearest bin's reading falls from the full value to the filter's response half a bin off its centre. For the rectangular window that is 2/π, or −3.92 dB. With a real tone the reading here is −3.73 dB instead, because the mirror image at −132.8 Hz leaks a little into bin 9 in phase with it. The loss is called scalloping because the peak reading, plotted against tone frequency, droops between bins like a row of scallops.

**Try it.** Default preset, **Tones** tab: drag the tone's frequency slider slowly from 125 Hz to 140.6 Hz (bin 8 to bin 9) in its 1/20-bin steps. The nearest-bin reading in the Readout falls to its minimum at the midpoint and climbs back to 1.000 V at bin 9. Meanwhile the floor of leakage rises from nothing and falls back again. The DTFT itself just slides sideways without changing shape: what changes is only where the FFT's grid samples it.

Leakage cannot be removed without changing the record. Windows trade it away (Section 9); a longer record shrinks it relative to the tone; and the bank can put a filter on the tone (Section 5).

## 9. Windows: trading sidelobes for mainlobe width and noise

A window tapers the record to zero at both ends before the transform: xw\[n\] = x\[n\]·w\[n\]. That removes the jump at the joins (Section 8), so leakage falls dramatically. The cost is a wider mainlobe and a little more noise in each bin. Every window is a different point on that trade.

**What you see.** Load *Leakage tamed by a Hann window*: the same 8.5-bin tone, now with a Hann window. Compare with Section 8:

- Bins 8 and 9 both read −1.42 dB (was −4.12 and −3.73). Scalloping is smaller.
- Bins 7 and 10 read about −15.4 dB, and bin 4 reads −49.1 dB. Only 6 of the 33 bins are within 40 dB of the tone (was all 33).
- The time plot shows the window's bell shape and the tapered samples. The **Window** tab shows its spectrum and figures of merit.

The window's figures, all measured by the app's core for N = 64:

| Window | Coherent gain S₁/N | ENBW (bins) | Scalloping loss | Worst-case loss | Highest sidelobe | −3 dB width (bins) | First null (bins) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Rectangular | 1.000 (0.00 dB) | 1.000 | −3.92 dB | −3.92 dB | −13.3 dB | 0.88 | 1.00 |
| Hann | 0.500 (−6.02 dB) | 1.500 | −1.42 dB | −3.18 dB | −31.5 dB | 1.44 | 2.00 |
| Hamming | 0.540 (−5.35 dB) | 1.363 | −1.75 dB | −3.10 dB | −42.4 dB | 1.30 | 2.00 |
| Blackman | 0.420 (−7.54 dB) | 1.727 | −1.10 dB | −3.47 dB | −58.1 dB | 1.64 | 3.00 |
| Blackman-Harris | 0.359 (−8.90 dB) | 2.004 | −0.83 dB | −3.85 dB | −92.0 dB | 1.90 | 4.00 |
| Flat top | 0.216 (−13.33 dB) | 3.770 | −0.01 dB | −5.78 dB | −88.2 dB | 3.72 | 5.00 |
| Kaiser (β = 6) | 0.492 (−6.15 dB) | 1.489 | −1.47 dB | −3.19 dB | −44.0 dB | 1.42 | 2.20 |
| Chebyshev (80 dB) | 0.410 (−7.74 dB) | 1.762 | −1.06 dB | −3.52 dB | −80.0 dB | 1.67 | 3.23 |

**What each figure means.**

- **Coherent gain** S₁/N: how much the window shrinks a tone's raw output. The app's *Tone amplitude* scaling divides it back out, so a tone on a bin still reads its true amplitude with any window.
- **ENBW** (equivalent noise bandwidth), N·S₂/S₁²: how wide each filter is *for noise*, in bins. A wider filter collects more noise, so the noise floor rises by 10log₁₀(ENBW): 1.76 dB for Hann.
- **Scalloping loss**: the drop in a tone's reading halfway between bins (Section 8).
- **Worst-case loss** = scalloping loss − 10log₁₀(ENBW): the worst drop in a tone's SNR. All the common windows land between about −3.1 and −3.9 dB; flat top is worse.
- **Highest sidelobe**: how far below a strong tone its leakage stays. That decides how weak a neighbouring tone can be and still be seen.
- **Mainlobe width** (−3 dB, first null): how close two tones can be and still be told apart (Section 10).

```latex
S_1 = \sum_n w[n], \quad S_2 = \sum_n w[n]^2, \quad \text{coherent gain} = \frac{S_1}{N}, \quad \text{ENBW} = \frac{N\, S_2}{S_1^2}\ \text{bins}
```

**Which window to use.** No window is best at everything. Rectangular has the narrowest mainlobe and the least noise, so it is best for tones exactly on bins or for separating two equal tones close together. Hann and Hamming are good general-purpose choices. Blackman-Harris and Chebyshev reach weak tones beside strong ones. Flat top reads amplitudes to within 0.01 dB wherever the tone falls, which is why spectrum analysers use it for calibration, but it has the widest mainlobe.

**Try it: dynamic range.** Load *Strong + weak tone: dynamic range*: a 1 V tone at bin 8.5 and a 1 mV (−60 dB) tone at bin 20.5 (320.3 Hz), on a 140 dB scale.

| Window | Strong tone's leakage into bins 20, 21 | Bins 20, 21 with the weak tone added | Weak tone seen? |
| --- | --- | --- | --- |
| Rectangular | −27.6, −28.1 dB | −27.7, −28.0 dB | No: leakage is 32 dB above it |
| Hann | −73.3, −75.5 dB | −59.5, −63.3 dB | Yes |
| Blackman-Harris | −99.9, −101.5 dB | −60.7, −60.9 dB | Yes, with 40 dB to spare |

Switch *Window (both)* between them and watch the weak tone's peak rise out of the strong tone's skirt.

## 10. Resolution versus zero padding

Two different things are often both called "resolution". Only one of them can be bought cheaply.

- **Frequency resolution** is how close two tones can be and still show as two peaks. It is set by the mainlobe width, about 1/T for the rectangular window and wider with a taper (Section 9 table). Only a longer record, T, improves it.
- **Point spacing** is how densely the spectrum is sampled: fs/N\_FFT for the FFT, the filter spacing for the bank. Zero padding or a finer bank makes it as fine as you like. It shows the DTFT's shape in more detail, but the shape itself does not change.

**Zero padding.** Appending zeros to the N samples before an FFT of length N\_FFT gives N\_FFT outputs on a finer grid. The zeros add no information, so every output lies on the same DTFT as before:

```latex
X_{\text{pad}}[k] = \sum_{n=0}^{N-1} x[n]\,w[n]\, e^{-j 2\pi k n / N_{\text{FFT}}}, \qquad \text{spacing } \frac{f_s}{N_{\text{FFT}}}, \qquad \text{resolution still } \frac{1}{T}
```

**What you see.** Load *FFT zero padding: finer grid, same resolution*: the 8.5-bin tone, *Method* FFT, *FFT zero padding* 8×. N\_FFT is 512, so points sit 1.953 Hz apart instead of 15.625 Hz. One of them lands on the tone at 132.8 Hz and reads 1.000 V (no scalloping). The mainlobe is exactly as wide as before: the stems just trace its outline. This is the same as the *Finer bank = zero padding* preset in Section 5, done the FFT's way.

**Resolution in action.** Load *Two close tones: resolution*: two 1 V tones at 125 Hz and 148.4 Hz, 1.5 bins apart. Look at the DTFT between them:

| Window | Dip between the peaks | Resolved? |
| --- | --- | --- |
| Rectangular | 8.5 dB below the lower peak | Yes |
| Hann | 0.4 dB below | Barely: the wider mainlobes merge |

The Hann window, which helped so much in Section 9, costs resolution here. Now set T to 128 ms (N = 128): both tones sit 3 bins apart, and even with Hann they separate clearly. Zero padding would not have done this.

**Try it.** On *Two close tones*, with Hann, raise *FFT zero padding* to 16× under *Method* FFT. The plot gets smoother, but the two peaks stay merged. Then double T instead.

## 11. Aliasing, and real versus complex signals

A sampled signal cannot tell some frequencies apart. Which ones depends on whether the signal is real or complex.

**Aliasing.** Sampling at fs only sees each frequency modulo fs: e^{j2π(f + fs)n/fs} = e^{j2πfn/fs} at every sample, because the extra factor is e^{j2πn} = 1. A real cosine also cannot tell +f from −f. Together, every real tone folds into the band 0 … fs/2:

```latex
f_{\text{alias}} = \left|\, f - f_s \cdot \operatorname{round}(f / f_s) \,\right| \quad \in [0,\ f_s/2]
```

**What you see.** Load *Aliasing: 700 Hz sampled at 1 kHz* (T = 40 ms, so N = 40 and bins are 25 Hz). The grey continuous curve wiggles 700 times a second; the samples trace a slower cosine. The spectrum shows one tone at 300 Hz (bin 12). The samples of the 700 Hz tone and of a 300 Hz tone are identical to 3e-14. The bank in this preset runs to 1 kHz, so it sees both the 300 Hz alias and its mirror at 700 Hz. Nothing in the data says which one was real.

**Why.** 700 Hz is above the Nyquist frequency fs/2 = 500 Hz. Once sampled, it is indistinguishable from 1000 − 700 = 300 Hz. That is why real systems put an anti-aliasing filter before the sampler: aliasing cannot be undone afterwards.

**The mirror image of a real signal.** A real cosine is two phasors, at +f and −f (Section 2). Load *Real tone: mirror image at -f* (the default tone, shown two-sided): two equal lines, |X| = 32 at +125 Hz and at −125 Hz, with phases 0° and 0° (for a tone with phase φ they would be +φ and −φ). The two halves of a real signal's spectrum are always complex conjugates of each other, which is why a one-sided plot loses nothing.

**Complex signals have no mirror.** Load *Complex exponentials: no mirror image*: tones A·e^{j(2πft + φ)} at +125 Hz (1 V) and −250 Hz (0.5 V). Each sits alone at its own signed frequency: |X| = 64 at +125 Hz and 32 at −250 Hz, with nothing at −125 or +250 Hz (below 1e-13). A complex signal tells +f from −f, so its unambiguous band is the full −fs/2 … +fs/2, twice a real signal's. This is why many receivers deliver complex (I/Q) samples: the sign of every frequency survives.

**A square wave: many tones at once.** Load *Square wave: odd harmonics*. A square wave of fundamental f₀ = 31.25 Hz is the sum (4/π)Σ sin(2πnf₀t)/n over odd n. The app builds it from its first seven harmonics (n = 1 to 13), all on bins. Each reads exactly its theoretical amplitude: 1.2732, 0.4244, 0.2546, 0.1819, 0.1415, 0.1157 and 0.0979 V. The ripple at the square wave's corners in the time plot is the Gibbs effect of stopping at n = 13.

## 12. Noise, processing gain and Parseval

A tone's energy piles up in one bin while noise spreads over all of them. That is why a transform pulls a tone out of noise that hides it in the time domain.

**The numbers.** White noise of variance σ² per sample puts an expected σ²·S₂ into every bin. A tone of amplitude A on a bin puts (A·S₁/2)² into its bin. Their ratio grows with N:

```latex
\text{SNR}_{\text{bin}} = \text{SNR}_{\text{sample}} \cdot \frac{N}{2\,\text{ENBW}} \quad \text{(real tone, one-sided)}, \qquad \text{SNR}_{\text{sample}} = \frac{A^2/2}{\sigma^2}
```

The Readout lists the "FFT processing gain" as 10log₁₀(N/ENBW). That is the gain for a complex tone, whose power sits in one bin. A real tone splits its power between +f and −f; the one-sided view adds both halves back, but it also folds the noise from −f onto +f, so the tone stands 3 dB less above the floor: N/(2·ENBW).

**What you see.** Load *Weak tone in noise: processing gain*: a 0.1 V tone at 125 Hz in white noise, per-sample SNR −10 dB (the noise's RMS, 0.22 V, is 3.2 times the tone's), T = 1.024 s so N = 1,024, Hann window, power spectrum view.

- In the time plot the tone is invisible under the noise.
- In the spectrum it stands well clear: the tone's power is A²/2 = −23.0 dB (−23.7 dB in this noise realization), over an expected noise floor of −38.3 dB. That is about 15 dB above the floor.
- The prediction: −10 dB + 10log₁₀(1024 / (2 × 1.5)) = −10 + 25.3 = 15.3 dB. The Readout's processing gain reads 28.3 dB, the complex-tone figure.
- The noise floor itself is ragged: individual noise bins scatter by about 5.6 dB (one standard deviation) around their mean. Pressing *New noise realization* moves every noise bin, while the tone barely moves.

The PSD view shows the same floor as a density, −40.0 dB/Hz (2σ²/fs). Change T: the power-spectrum floor moves, the PSD floor does not.

**Parseval's theorem: no energy is lost.** The transform only redistributes energy:

```latex
\sum_{n=0}^{N-1} |x[n]\,w[n]|^2 = \frac{1}{N} \sum_{k=0}^{N-1} |X[k]|^2
```

For the default 1 V tone both sides equal 32. The Readout reports both, so you can check it under any setting.

**Try it.** On the noise preset, halve T to 0.512 s (N = 512): the tone stays at about −23 dB while the floor rises 3 dB, so the tone's margin falls 3 dB. Switch the window to Rectangular: the floor drops 1.76 dB (10log₁₀ of Hann's ENBW), so the tone's margin grows by the same amount.

## 13. Hands-on labs

These eight labs build on each other and take about an hour together. Start each one by loading the named preset, so your numbers match. Write down what you read; the expected values come from the app's core.

1. **One filter (sections 2, 4).**
   - *Tone on a bin (bin 8)*, Bin explorer. Step the filter slider from 6 to 10.
   - Expect: a straight walk ending at |Y| = 32 (read 1.000 V) at filter 8; closed circles (output 0) at 6, 7, 9 and 10.
   - Question: how many full turns does the walk make at filter 10, and why?
2. **The bank is the FFT (sections 5, 6).**
   - *DFT bank on the FFT grid*. Read *max |bank − FFT|* in the Readout.
   - Expect: about 1e-13 (2.6e-13 here). Then press *Match FFT grid* on any other preset and read it again.
   - Question: the bank costs M·N = 64 × 64 = 4,096 multiplies here. What does the FFT cost, and why is the answer identical?
3. **Where the filters sit (section 5).**
   - *Coarse bank: filters miss the tone*, *Each filter's response (passband)* on. Then *Zoom: narrow band, fine spacing*.
   - Expect: every coarse output below 1e-14 V while the DTFT peaks at 1.000 V; on the zoom bank the 133.0 Hz filter reads 1.000 V, and the nearest FFT bin 0.651 V (−3.73 dB).
4. **Leakage and scalloping (section 8).**
   - *Tone on a bin*, Tones tab: drag the tone from 125 to 140.6 Hz. Then load *Tone between bins: leakage* and turn on the periodic extension.
   - Expect: the nearest-bin reading falls to about −3.7 dB at 132.8 Hz and recovers at 140.6 Hz; all 33 bins within 40 dB at the midpoint; a jump at every join of the periodic extension.
5. **Windows (section 9).**
   - *Leakage tamed by a Hann window*; step *Window (both)* through all eight windows, reading the Window tab.
   - Expect the table in section 9: Hann ENBW 1.50 bins, scalloping −1.42 dB, highest sidelobe −31.5 dB; flat top scalloping −0.01 dB but ENBW 3.77 bins.
   - Question: you must measure a tone's amplitude to 0.1 dB without knowing its frequency. Which window, and what does it cost you?
6. **Dynamic range versus resolution (sections 9, 10).**
   - *Strong + weak tone*, rectangular then Hann. Then *Two close tones*, rectangular then Hann.
   - Expect: Hann reveals the −60 dB tone that rectangular hides, but merges the two close tones (dip 0.4 dB against 8.5 dB).
   - Question: what single change makes both cases work with Hann? (Hint: section 3.)
7. **Zero padding is not resolution (section 10).**
   - *Two close tones*, Hann, *Method* FFT, zero padding 1× then 16×. Then T = 128 ms with no padding.
   - Expect: padding smooths the curve but the peaks stay merged; doubling T separates them.
8. **Aliasing, mirrors and noise (sections 11, 12).**
   - *Aliasing: 700 Hz sampled at 1 kHz*: one line at 300 Hz. *Real tone: mirror image at -f*: two lines. *Complex exponentials*: one line each, at +125 and −250 Hz.
   - *Weak tone in noise*: tone about 15 dB above a −38.3 dB floor. Halve T: the margin falls 3 dB. Press *New noise realization* five times and watch the floor move while the tone stays.

## 14. Quick reference, glossary and scripting

**Formulas used in the app** (default values in brackets):

| Quantity | Formula | Default |
| --- | --- | --- |
| Samples | N = T·fs | 64 |
| Sample interval | Δt = 1/fs | 1 ms |
| Bin spacing, resolution | fs/N = 1/T | 15.625 Hz |
| Nyquist frequency | fs/2 | 500 Hz |
| One DFT filter | Y(f) = Σ x\[n\]w\[n\]e^{−j2πfn/fs} |  |
| DFT bank | f\_m = f\_min + m·Δf, M = (f\_max − f\_min)/Δf + 1 | 33 filters, 0 to 500 Hz |
| FFT grid | f\_k = k·fs/N\_FFT, k = 0 … N\_FFT − 1 | 64 bins |
| Butterfly | X\[k\] = E\[k\] + WᵏO\[k\], X\[k + N/2\] = E\[k\] − WᵏO\[k\] |  |
| Cost | DFT N², FFT (N/2)log₂N, bank M·N | 4,096 / 192 / 2,112 |
| Tone amplitude from a bin | Â = 2\|X\|/S₁ (not doubled at DC, Nyquist or complex) | 1.000 V |
| Power spectrum | 2\|X\|²/S₁² (a tone reads A²/2) | −3.0 dB |
| PSD | 2\|X\|²/(fs·S₂), V²/Hz |  |
| Coherent gain | S₁/N | 1 (Hann 0.5) |
| ENBW | N·S₂/S₁² bins | 1 (Hann 1.5) |
| Scalloping loss (half-bin tone) | rectangular 2/π | −3.92 dB (Hann −1.42) |
| Processing gain, real tone over one-sided floor | 10log₁₀(N/(2·ENBW)) | 15.1 dB (rectangular, N = 64) |
| Alias of a real tone | \|f − fs·round(f/fs)\| | 700 Hz → 300 Hz at fs = 1 kHz |
| Parseval | Σ\|xw\|² = (1/N)Σ\|X\|² | 32 = 32 |

**Glossary**

| Term | Meaning |
| --- | --- |
| DFT | The sum Y(f) = Σx\[n\]e^{−j2πfn/fs} evaluated at a set of frequencies; here, a bank of correlators. |
| FFT | A fast algorithm for the DFT on the grid k·fs/N. Same numbers, (N/2)log₂N instead of N² multiplies. |
| DTFT | The same sum at every frequency: the continuous spectrum of the record, which the DFT and FFT sample. |
| Bin | One step of fs/N on the FFT grid, or one FFT output. |
| Filter (bank filter) | One DFT sum at one frequency; its response to other frequencies is the window's spectrum, shifted. |
| Phasor walk | The products x\[n\]w\[n\]e^{−j2πfn/fs} laid head to tail; its end point is the filter output. |
| Cycles per record | f·T; a whole number only for frequencies on the FFT grid. |
| Leakage | A tone's energy appearing in bins far from its frequency, because the record does not hold whole cycles. |
| Scalloping loss | The drop in a tone's reading when it falls between bins. |
| Window (taper) | A weighting w\[n\] that lowers leakage at the cost of mainlobe width and a little SNR. |
| Coherent gain | S₁/N: how much a window scales a tone's raw output. |
| ENBW | Equivalent noise bandwidth: a filter's width for noise, in bins. |
| Mainlobe / sidelobe | The central peak of a filter's response, and the smaller peaks around it. |
| Zero padding | Appending zeros before the FFT: a finer grid on the same DTFT, no new resolution. |
| Resolution | The smallest tone spacing that still shows two peaks, about 1/T times the window's mainlobe width. |
| Nyquist frequency | fs/2: the highest frequency a real signal can carry without aliasing. |
| Aliasing | A frequency above fs/2 showing up at a lower frequency after sampling. |
| Mirror image | The −f copy of every frequency in a real signal; complex signals have none. |
| Processing gain | How much a transform raises a tone above white noise, growing with N. |
| Parseval's theorem | Energy is the same in time and frequency. |
| Butterfly / twiddle factor | The FFT's basic two-input step, and its multiplier W\_Nᵏ = e^{−j2πk/N}. |

**Scripting the app.** Every lab can also be driven from the command line, which is how this guide's numbers were checked:

```matlab
setupPaths
app = FFTExplorer;                              % or FFTExplorer('Visible','off')
app.applyPreset('Tone between bins: leakage');  % names: FFTExplorer.presetNames
app.setParam('window', 'Hann');                 % any parameter in core.fft.paramSchema
app.setTone(1, 140.625);                         % move tone 1 (Hz)
app.matchFftGrid();                             % bank spacing fs/N over the full band
app.showTab('bin');  app.setBin(9);             % Bin explorer on filter 9
app.peakBin();                                  % jump to the largest output
r = app.result();                               % everything core.fft.simulate computed
```

The guide's numbers come from `scripts/fftDocNumbers.m` (log in `out/fftdocnumbers.txt`). For the math step by step, open `apps/FFTScript.m`.
