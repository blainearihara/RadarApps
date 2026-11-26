# Array Pattern Explorer: A Guided Tour of 2-D Phased Arrays

Nov 26, 2026 · @Blaine Arihara

## How to use this guide

This guide walks through the Array Pattern Explorer the way an experienced antenna engineer would walk a student through a lab bench: what each knob does, what you should see when you turn it, and why the physics forces that result. It assumes you know what a beam, a sidelobe and a wavelength are, and that you have used a uniform linear array before. The goal is to make two-dimensional arrays feel as familiar as the linear ones.

Open the app from the project folder:

```matlab
setupPaths
app = ArrayPatternExplorer();
```

Every number quoted here was produced by the app's own core (`+core/+array`), and that core matches the Phased Array System Toolbox's `pattern()` to within 0.05 dB. If you set the same controls you will see the same values in the Array Characteristics table.

How the guide is organised:

- **Section 1** is a tour of the window. Read it once with the app open.
- **Sections 2 to 5** build the theory: what an array factor is, how directions are described, why the pattern is a product, and what directivity means.
- **Sections 6 to 13** take one effect at a time: steering, spacing and grating lobes, lattices, tapers, squint, phase quantization, subarrays and failed elements.
- **Section 14** connects everything to the 60-element radar array in `ref/GetParams.m`.
- **Section 15** is a set of labs you can run in about ten minutes each, and **Section 16** is a reference card.

Conventions: angles are in degrees, directivity in dBi (dB relative to an isotropic radiator), and spacings in wavelengths (λ) at the design frequency fc. "Steer" means the direction you command; "peak" means where the beam actually ends up. Those two are not always the same, and a large part of this guide is about why.

## 1. A tour of the window

The window has four regions: controls on the left, the 3D pattern in the middle, three analysis tabs on the right, and the cuts plus a characteristics table along the bottom. A steering bar sits between the 3D plot and the bottom row.

| Region | What it shows | What to look for |
| --- | --- | --- |
| **3D Directivity Pattern** | The full radiation pattern as a lit surface. Radius and colour are both directivity in dBi, over the dynamic range you set (50 dB by default). | The main lobe's direction and fatness, the sidelobe "petals", and any red **GL** markers, which flag grating lobes. Drag to rotate; *Reset view* returns to the toolbox's standard \[135, 20\] view. |
| **Steer Az / Steer El** sliders | The commanded beam direction. A box beside each slider takes an exact angle, and the Broadside button returns both to 0°. | While you drag, the 3D grid drops from 1° to 2° so it keeps up, then snaps back when you release. |
| **▶ Scan** button | Sweeps the beam back and forth between ±limit at the set speed (deg/s), in Az or El. | Watch grating lobes appear and disappear; they leave a red trail in the u-v tab. |
| **Array geometry** tab | The array seen face-on (y right, z up), in wavelengths. Colour shows each element's amplitude weight, or its applied phase (Display → Geometry colour). | Grey boxes outline subarrays. **Click an element to fail or restore it** (red ×). |
| **Sine space (u-v)** tab | The pattern drawn over the unit circle of all real directions, with the commanded beam (+), the actual beam (o) and every grating lobe. | Red triangles are lobes inside the circle (real); grey circles are outside (harmless for now). The dashed circle is the scan limit before any lobe enters. |
| **Element pattern** tab | The single element's pattern, in the same 3D style. | Compare its shape to the array's envelope; Section 4 explains why. |
| **Azimuth / Elevation cut** tabs | Cuts through the beam peak, split into three curves: total, array factor, and element. | In dB, total = array factor + element. You can see which factor creates each feature. |
| **Array Characteristics** | The numbers: peak directivity and its direction, pointing error, scan loss, the aperture limit, element directivity, taper loss, beamwidths, sidelobe levels, and grating-lobe status. | While a slider or scan is moving, it pauses and the panel title says "updates when released". |

The left panel groups the controls in the order they enter the physics: **Array** (shape, lattice, size, spacing, design frequency), **Element**, **Amplitude taper**, **Steering hardware** (phase shifters or time delay, phase bits, operating frequency), **Subarrays**, **Failed elements** and **Display**. Controls that do not apply to the current array are greyed out; for example, the row taper is disabled for a linear array because there are no rows.

The **Preset** list at the top loads complete teaching cases. Each lab in Section 15 starts from one.

## 2. The big idea: an array is a spatial filter

A phased array is a set of small antennas whose outputs are weighted and summed. It does to arrival directions what an FIR filter does to frequencies: the weights decide which directions add up in phase and which cancel.

Picture a plane wave arriving from unit direction **u**. It reaches element n, at position **r**ₙ, a little earlier or later than it reaches the array centre. That timing difference is a phase k(**r**ₙ · **u**), where k = 2π/λ. Multiply each element's signal by a complex weight wₙ and add them:

```latex
AF(\mathbf{u}) = \sum_{n=1}^{N} w_n \, e^{\,j k \, \mathbf{r}_n \cdot \mathbf{u}}
```

This sum is the **array factor**. It is the array's response to a plane wave from **u**, assuming every element is an isotropic point. The app evaluates exactly this sum; it is the same expression as `ComputeArrayFactor.m` in your `ref` folder.

**Steering** chooses weights that cancel the phase of one direction **u**₀:

```latex
w_n = a_n \, e^{-j k \, \mathbf{r}_n \cdot \mathbf{u}_0}
```

At **u** = **u**₀ every term then has zero phase, the terms add coherently, and |AF| = Σaₙ. Everywhere else they partially cancel. The amplitudes aₙ are the **taper** (Section 9); the phases do the pointing. Nothing moves mechanically: changing a few phase shifters moves the beam in microseconds.

Two consequences carry through the rest of this guide.

- The beam's width is set by the size of the array in wavelengths. A longer aperture gives finer phase differences between nearby directions, so the beam is narrower. For a uniform array the half-power beamwidth is about 0.886 λ/L radians.
- The pattern repeats wherever the phase progression across one element spacing changes by a whole multiple of 2π. Those repeats are **grating lobes** (Section 7). Spacing elements closely enough keeps them out of the real directions.

In the app, open the Array geometry tab and set Geometry colour to **Phase**. Drag Steer Az: the colours become a linear ramp across the columns, which is the phase progression k·d·sinθ. Steer El ramps the phase down the rows instead.

## 3. Coordinates: az/el and sine space

The app uses the Phased Array System Toolbox convention with the array normal along +x. The array lies in the y-z plane and faces +x. Columns run along y (horizontal) and rows along z (vertical).

- **Azimuth** is measured in the x-y plane from +x toward +y.
- **Elevation** is measured up from the x-y plane.
- The direction vector is **u** = \[cos(el)cos(az), cos(el)sin(az), sin(el)\].

The 3D plot labels its axes the same way: x is Az 0, El 0 (broadside); y is Az 90, El 0; z is El 90.

> A note on the reference code: `ref/ComputeArrayFactor.m` steers as if broadside were +z (`[0 sin cos]`) but builds its plotting grid as if broadside were +x. The two frames disagree, so its steered beam and its plot are not in the same coordinates. The app uses one frame throughout.

### Sine space (u-v)

Because every element has x = 0, the phase term k(**r** · **u**) only involves the y and z components of **u**. Engineers call them direction cosines and plot them as a flat map:

- v = u\_y = cos(el)·sin(az)
- w = u\_z = sin(el)

Every real direction in front of the array lands inside the **unit circle** v² + w² ≤ 1; this disk is called **visible space**. Broadside is the centre, and the rim is the plane of the array (endfire).

The reason to bother is that sine space makes a planar array simple:

1. **Steering is a pure shift.** Phase steering moves the whole pattern rigidly by (v₀, w₀) without changing its shape. In angle space the beam fattens as you scan; in sine space it does not.
2. **The pattern is periodic.** It repeats on a lattice of points spaced λ/d apart (Section 7). Only the part inside the unit circle is real; copies outside are "invisible" until steering slides them in.

Open the **Sine space (u-v)** tab and drag Steer Az. The bright spot slides horizontally, the grey circles (grating lobes outside visible space) slide with it, and if one crosses the rim it turns into a red triangle: a real grating lobe.

## 4. Pattern multiplication: element × array factor

Real elements are not isotropic. A patch or dipole has its own pattern E(**u**). If every element is identical and points the same way, each term in the sum is multiplied by the same E(**u**), so it comes out of the sum:

![receive beamformer · N elements, one taper and one phase shifter each](images/ape_receive_beamformer.png)

The total field pattern is F(**u**) = E(**u**) · AF(**u**). In decibels a product becomes a sum, which is why the cut plots show three curves:

- **Total** (blue, normalised to the beam peak): what the array actually radiates.
- **Array factor** (grey): |AF|²/(Σ|w|)². It reaches 0 dB where every element adds in phase. It is periodic, symmetric front-to-back, and knows nothing about the element.
- **Element** (orange dashed): |E|², normalised to its own peak.

At every angle, total = array factor + element, plus a constant. Read the cuts that way and you can tell what causes each feature:

- Sidelobes near the main beam come from the array factor; tapers change them (Section 9).
- The roll-off toward ±90° comes from the element. The default cosine element (power 1.5) is −3 dB at about 37° off broadside, so a beam steered far off broadside loses gain (Section 6).
- Lobes behind the array (|az| > 90°) exist in the array factor but are removed by a baffled element. With isotropic, unbaffled elements the array radiates equally front and back, and directivity drops 3 dB: 22.75 dBi baffled versus 19.74 dBi unbaffled for the 8×8 array.

The Element pattern tab shows E(**u**) alone in 3D. The element types are the toolbox's definitions (field patterns):

| Element | Field response | Notes |
| --- | --- | --- |
| Isotropic | 1 | Optional back baffle zeroes x < 0. Directivity 0 dBi, or 3.01 dBi baffled. |
| Cosine | cos(az)^m · cos(el)^n for \|az\| ≤ 90° | Default m = n = 1.5: 9.03 dBi. Real embedded elements behave roughly like m = n = 1 (see Section 5). |
| Sinc | sin(Ks)/(Ks), s = sin(angle)/sin(BW/2), K = 1.39157 | K puts the −3 dB point at BW/2. 60° × 60° gives 10.36 dBi. |

> The sinc formula in `ref/ComputeElementGains.m` and `ref/GenerateElementGains.m` passes K·s to MATLAB's `sinc`, which computes sin(πx)/(πx). That makes its beam roughly π times too narrow. The app uses the toolbox form above.

## 5. Directivity and the 3D plot

The 3D surface plots **directivity**: power radiated in a direction compared with a hypothetical isotropic antenna radiating the same total power.

```latex
D(\mathbf{u}) = \frac{4\pi \, |E(\mathbf{u})\,AF(\mathbf{u})|^2}{\displaystyle\oint |E\,AF|^2 \, d\Omega}
```

The denominator is the total radiated power, integrated over the whole sphere. That integral is why directivity is not just "N times the element gain": a beam that grows sidelobes, or a grating lobe, takes power from the main beam even though the weights did not change. The app computes the integral on a quadrature grid that adapts to the beamwidth, and it matches the closed form for isotropic elements to 0.2%.

### Reading the 3D plot

- **Radius** = dB above a floor. The floor is the peak minus the dynamic range (50 dB by default), so the sidelobe petals are drawn in proportion to their dB level, not their linear power. Linear power would shrink every sidelobe to nothing.
- **Colour** = the same dBi value on the parula scale, yellow at the peak.
- **Shading** reproduces the toolbox's matte lighting: one fixed light from above and toward +y, ambient 0.3 and diffuse 0.8. The app computes the lighting itself, because MATLAB's real-time lit surfaces took tens of seconds per frame on this Mac. The result looks the same, and an update takes about 50 ms.

### Benchmarks for the default 8×8, λ/2, cosine elements

| Quantity | Value | Where it comes from |
| --- | --- | --- |
| Peak directivity | 23.35 dBi | The full integral above |
| Aperture limit 4πA/λ² | 23.03 dBi | A = 64 cells × (λ/2)² = 16λ² |
| Element directivity | 9.03 dBi | Cosine, power 1.5 |
| Naive N × element | 27.09 dBi | 10log₁₀(64) + 9.03: wrong, see below |
| HPBW Az / El | 12.62° / 12.62° | About 0.886λ/L with L = 4λ, plus edge effects |
| First sidelobe | −13.69 dB | Uniform weighting gives about −13.3 dB |

Three lessons hide in that table.

1. **N × element gain overestimates.** With λ/2 spacing the elements' patterns overlap; the elements share the aperture rather than adding independent gain. The rule of thumb for a filled aperture is 4πA/λ² (times cosθ when scanned).
2. **The cosine 1.5 element is slightly "too good".** The array beats its own aperture limit (23.35 vs 23.03 dBi) because a 9-dBi element is more directive than a λ/2 × λ/2 cell can physically be: that cell allows at most 4π(0.25) = π, or 4.97 dBi. Real embedded elements in a large array behave like cos¹ with cell-limited gain. The textbook element is fine for shapes and trends, but be wary of absolute gains.
3. **Baffling matters.** Isotropic elements give 22.75 dBi with a back baffle and 19.74 dBi without, exactly 3 dB lower, because an unbaffled planar array radiates an identical beam backward.

The Array Characteristics table shows the aperture limit next to the peak, so you can compare the two for every configuration.

## 6. Steering and scan loss

Scanning a planar array off broadside always costs gain, for three reasons that stack.

1. **Projected aperture.** Seen from angle θ off the normal, the array looks foreshortened by cosθ. A smaller apparent aperture gives a wider beam and lower directivity: about −10log₁₀(cosθ) dB.
2. **Beam broadening.** It is the same effect seen in the pattern. The HPBW of the default array grows from 12.6° at broadside to 14.2° at 30° and 17.8° at 60°, roughly as 1/cosθ.
3. **The element pattern.** The array factor can point anywhere, but the total is multiplied by E(**u**). Far off broadside the element is weak, so the product loses gain there and its peak is pulled back toward broadside.

![Array Pattern Explorer core · default 8×8 λ/2 array, steered in azimuth at El 0](images/ape_scan_loss.png)

Up to about 45° the cosθ rule is a good estimate. Beyond it the element dominates. At 60° commanded, the peak sits at 53.6° and the commanded direction is 3.6 dB down. At 75° the peak cannot get past 60.7°, and the commanded direction is 10.4 dB down: that beam is pointing somewhere you did not ask for. This is why practical planar radars limit scan to about ±60°, and why the table shows both **Peak directivity** (where the beam is) and **Directivity at commanded** (what a target in the commanded direction sees), plus the **Beam pointing error** between them.

Two checks to try in the app:

- Switch the element to **Isotropic** with a back baffle. The pointing error disappears (the peak lands exactly on 30° or 60°), yet the scan loss stays at 0.65 dB and 3.64 dB, close to the cosθ values. Foreshortening alone causes that loss.
- Watch the u-v tab while scanning. The bright spot keeps its shape in sine space while it moves; the broadening you saw in degrees is purely an angle-space effect.

## 7. Element spacing and grating lobes

Grating lobes are full-strength copies of the main beam. They appear when the element spacing is large enough for the phase progression to "alias": two directions produce the same phase pattern across the array, modulo 2π. The array cannot tell them apart, so it receives (and transmits) on both equally.

### Where they sit

In sine space the array factor of a lattice repeats. For a rectangular lattice with spacings dy and dz, and the main beam at (v₀, w₀):

```latex
(v, w)_{m,n} = \left(v_0 + m\,\frac{\lambda}{d_y},\; w_0 + n\,\frac{\lambda}{d_z}\right)
```

These are the grey circles in the u-v tab. A copy is harmless while it lies outside the unit circle. Steering slides every copy by the same amount, and a copy that crosses the rim becomes a real grating lobe (a red triangle). The nearest copy is λ/d away, so it stays out of visible space as long as |sinθ₀| + 1 < λ/d. That gives the classic design rule:

```latex
d \le \frac{\lambda}{1 + \sin\theta_{max}}
```

At d = λ/2 there are no grating lobes at any scan angle. Each step beyond that costs scan range fast:

![Array Pattern Explorer core · 8×8 array, phase steering at fc](images/ape_squint.png)

Why would anyone space wider? Fewer elements for the same aperture means less cost, power and cooling, and a wider spacing at the same element count gives a bigger aperture and more directivity (23.35 dBi at 0.5λ, 28.35 dBi at 1.0λ for 8×8). Spacing is the classic trade between element count and scan volume.

### What a grating lobe looks like (Grating lobes (1 lambda) preset)

At d = 1λ the copies sit 1 apart in sine space, so one is always on the rim. Steering the 8×8 array in azimuth:

| Steer Az | Visible lobes | Strongest lobe | At az |
| --- | --- | --- | --- |
| 10° | 1 | −7.3 dB | −55.7° |
| 20° | 1 | −2.9 dB | −41.1° |
| 30° | 1 | 0.0 dB | −30.0° |
| 45° | 1 | +3.8 dB | −17.0° |

The lobe's position follows sin(az\_GL) = sin(az₀) − λ/d. Its level relative to the main beam is set by the element pattern, the only thing that tells the two copies apart. At 30° the two beams sit symmetrically at ±30° and the element weights them equally: two identical beams, 0 dB. Past that point the "grating lobe" is actually stronger than the beam you commanded: at 45° it is 3.8 dB above the main beam, because it sits nearer broadside where the element is strong. The app still calls the beam near the commanded direction the main beam.

### Watching it happen: the scan animation

1. Load **Grating lobes (1 lambda)** and open the **Sine space (u-v)** tab.
2. Press **▶ Scan** (Az, ±60°, 30°/s).
3. Watch the white trail of the main beam slide across the disk while a red trail shows where the grating lobe enters on the opposite side. In the 3D plot a red **GL** marker rides the lobe's tip and labels its level, and a red line under the title counts the visible lobes.
4. Set dy = dz = 0.6λ and scan again with a ±75° limit. The red trail now appears only when |steer| passes 41.8°: you are watching the design rule above.

One caution: grating lobes are an array-factor property, so a directive element hides them but does not remove them. A sidelobe 7 dB down from a jammer's direction is still a strong receiving path.

## 8. Lattices and shapes

The lattice decides where the grating-lobe copies sit in sine space. The outline of the array (its shape) decides the beam and sidelobe shape.

### Triangular lattice

Shifting every other row by half a column turns the square grid of copies into a hexagonal one. The nearest copies move farther from the main beam for the same number of elements per unit area, so you get more scan range per element. Equivalently, you can cover the same scan volume with fewer elements, which is why most modern radars use a triangular grid.

| Lattice (same dy = 0.65λ, dz = 0.563λ) | Grating-lobe-free scan |
| --- | --- |
| Rectangular | 32.6° |
| Triangular (preset *Triangular lattice*) | 50.9° |

The classic design is a triangular grid with dy = 0.577λ and dz = 0.5λ. It is grating-lobe-free to 90° like a λ/2 square grid, but each element covers 0.289λ² instead of 0.25λ², so it needs about 13% fewer elements for the same aperture.

In the app, select Lattice = Triangular and open the u-v tab: the grey circles form a hexagonal pattern instead of a square one.

### Circular aperture

*Circular aperture* keeps only the lattice points inside the inscribed ellipse. Cutting the corners has two effects. Seen along a principal cut, the aperture is fuller in the middle and thinner at the edges, a built-in taper, so the first sidelobe drops. The array also has fewer elements, so it loses a little directivity.

| 16×16 λ/2, uniform | Elements | Peak directivity | First sidelobe |
| --- | --- | --- | --- |
| Square | 256 | 29.20 dBi | −13.36 dB |
| Circular aperture | 172 | 27.51 dBi | −16.07 dB |

The circle uses 33% fewer elements for 1.7 dB less directivity and 2.7 dB lower sidelobes. It also has the same beamwidth in every plane, which matters when the beam must look the same in az and el.

### Ring (uniform circular array)

A ring of 24 isotropic elements, radius 2λ, is a different animal. It has no lattice, so it has no grating lobes in the strict sense (the u-v tab says so). But its outline is all edge and no middle, the extreme opposite of a taper, so its sidelobes are high: about −7.9 dB here, with a 10.3° beam and 17.54 dBi. Rings are used where the beam must be steerable through 360° in azimuth with an identical shape, as in direction finding, not where low sidelobes matter. Steer the ring around in azimuth and the pattern rotates without changing shape.

## 9. Amplitude tapers: sidelobes versus beamwidth versus gain

A uniformly weighted array is a rectangular window in space. Its pattern is a sinc-like Dirichlet function with a first sidelobe of about −13.3 dB, which is too high for most radars. A strong target or jammer in a sidelobe then shows up as if it were in the main beam. Tapering the amplitudes (strong in the middle, weak at the edges) is exactly the window you know from spectral analysis and from range-sidelobe control in pulse compression. It has the same three-way trade:

- **Lower sidelobes**, which is what you want.
- **A wider main beam**: the effective aperture is smaller because the edges contribute less.
- **Taper loss**: less directivity than the uniform array of the same size. The app reports taper efficiency η = |Σa|²/(N·Σa²) and its loss −10log₁₀η.

Numbers for a 32-element λ/2 linear array (isotropic, baffled), from the app:

| Column taper | First sidelobe | HPBW | Null-to-null | Taper loss |
| --- | --- | --- | --- | --- |
| None (uniform) | −13.2 dB | 3.17° | 7.2° | 0.00 dB |
| Chebyshev 30 dB | −30.0 dB | 3.89° | 10.4° | 0.58 dB |
| Taylor 30 dB, nbar 4 | −30.2 dB | 4.02° | 10.8° | 0.69 dB |
| Hann | −31.5 dB | 5.00° | 13.9° | 1.63 dB |
| Hamming | −41.8 dB | 4.76° | 15.5° | 1.44 dB |
| Blackman | −58.1 dB | 5.70° | 21.0° | 2.24 dB |

How an engineer picks:

- **Chebyshev** gives equal-ripple sidelobes exactly at the design level and the narrowest beam for that level. All its sidelobes are at the same height, though, so the total power in the sidelobes (which sets clutter and noise-jamming pickup) stays high.
- **Taylor** is the radar workhorse. It holds the first nbar−1 sidelobes near the design level and lets the far ones decay, at nearly Chebyshev efficiency. A 30 dB Taylor costs 0.69 dB of gain and 27% more beamwidth. At 40 dB it costs 1.11 dB and gives a 4.42° beam.
- **Hamming, Hann, Blackman** are fixed shapes with no design knob, familiar from DSP; Blackman buys very low sidelobes with a lot of beamwidth.

In 2D, the app applies a **separable** taper: a column window shapes the azimuth pattern and a row window shapes the elevation pattern, and each element gets the product. Open Array geometry with colour = Amplitude to see the weights: bright in the centre, dark at the corners.

Two things to watch in the cuts. The **grey array-factor curve** is where the taper acts; its sidelobes drop and its main lobe widens. The orange element curve does not change at all. Also, a taper only lowers sidelobes that come from the amplitude window. Sidelobes caused by phase errors (Section 11), subarrays (Section 12) or failed elements (Section 13) are a separate floor that the taper cannot remove.

> Pulse-compression analogy: this is the same trade as the window on your matched filter. In the Matched-Filter Explorer, a Taylor window took the LFM range sidelobes from −13.4 dB to −28.9 dB for 0.68 dB of mismatch loss. Here the spatial Taylor 30 dB gives −30.2 dB for 0.69 dB.

## 10. Phase shifters versus true time delay: beam squint

Steering really needs a **time delay**: element n should be delayed by τₙ = (**r**ₙ · **u**₀)/c, which is correct at every frequency. Most arrays use **phase shifters** instead, which are cheaper and smaller. A phase shifter applies the phase that the delay would give at one frequency, the design frequency fc, and wraps it modulo 360°.

At any other frequency f, the phases are wrong by the factor f/fc, and the beam lands where the phases *would* be right:

```latex
\sin\theta_{peak} = \frac{f_c}{f}\,\sin\theta_0
```

That is **beam squint**. In sine space it is a radial scaling: the beam moves toward broadside above fc and away from it below fc. Broadside (θ₀ = 0) never squints, and the error grows with scan angle.

The *Wideband squint* preset: a 32-element ULA steered to 45°, with the f/fc slider.

| f/fc | Phase-shifter peak | Formula | Commanded direction, re peak | True-time-delay peak |
| --- | --- | --- | --- | --- |
| 1.00 | 45.00° | 45.00° | 0.0 dB | 45.00° |
| 1.05 | 42.49° | 42.33° | −5.2 dB | 45.00° |
| 1.10 | 40.02° | 40.00° | −18.9 dB | 45.00° |
| 1.20 | 36.12° | 36.10° | −19.6 dB | 45.00° |

The beam is only 4.5° wide, so a 5% frequency offset already moves it half a beamwidth and costs 5 dB on the target. At 10% the target falls into a null region, 19 dB down. Switching **Steering** to *True time delay* pins the beam at 45° at every frequency; only its width changes, 4.49° at fc and 4.08° at 1.1fc, because the aperture is larger in wavelengths.

Why it matters to a radar:

- **Instantaneous bandwidth.** An LFM pulse sweeps across its bandwidth B during the pulse. With phase shifters, the band edges point in different directions, which smears the range-Doppler response off broadside. Differentiating the squint formula gives Δθ ≈ (Δf/fc)·tanθ₀ radians. Keeping the band edges within half a beamwidth of the target gives the usual limit B/fc ≤ θ₃dB/tanθ₀, with θ₃dB in radians. Large wideband arrays use time delay at the subarray level and phase shifters inside.
- **Frequency agility.** Your GetParams waveform hops RF across 470 to 550 MHz, ±7.8% around 510 MHz. If the beam commands were computed once at 510 MHz, a 60° beam would squint by about 0.078 × tan60° = 0.135 rad, or 7.7°, at the band edges. Recomputing the phases for each look's RF (which radars do) removes the squint for narrowband pulses.

To see it, load *Wideband squint*, open the Azimuth cut, and drag the f/fc slider. The dotted "commanded" line stays put while the beam slides off it.

## 11. Phase quantization: how many bits?

Digital phase shifters have b bits, so they can only set 2^b phases, 360°/2^b apart: 3 bits gives 45° steps and 6 bits gives 5.6° steps. The app rounds every element's phase to the nearest step (Phase bits > 0).

The rounding error is not random. Across a steered array the ideal phase is a linear ramp, so the error is a sawtooth that repeats every few elements, and a periodic error makes **quantization lobes**: discrete spurious lobes at predictable angles, not a smooth raised floor. The *3-bit phase shifters* preset uses a 16×16 array with a 40 dB Taylor taper steered to 23°, where the effect is easy to see:

| Phase bits | Peak directivity | Highest azimuth sidelobe | Highest elevation sidelobe |
| --- | --- | --- | --- |
| Ideal | 26.54 dBi | −36.7 dB | −40.3 dB |
| 6 | 26.54 dBi | −32.2 dB | −40.3 dB |
| 4 | 26.51 dBi | −21.3 dB | −40.3 dB |
| 3 | 26.36 dBi | −18.9 dB | −40.3 dB |
| 2 | 25.94 dBi | −12.2 dB | −40.3 dB |

Three observations:

- **Gain is robust.** Even 3 bits costs only 0.18 dB. The textbook phase-error loss is about (π²/3)/2^(2b), about 0.23 dB at 3 bits.
- **Sidelobes are fragile.** A 40 dB Taylor design is ruined by 4-bit shifters (−21 dB). Low-sidelobe arrays need 5 to 6 bits, or a trick such as adding a random phase offset per element before quantizing, which breaks the periodicity and spreads the lobe energy into a lower, flatter floor.
- **Only the steered plane suffers.** The beam is steered in azimuth, so the phase ramp (and its sawtooth error) runs along the columns. The elevation cut keeps its −40 dB sidelobes because there is no ramp down the rows.

With Geometry colour = Phase you can watch it happen: at 3 bits the smooth colour ramp breaks into 8 flat bands.

## 12. Subarrays and quantization lobes

Large arrays group elements into **subarrays**, each with one receiver, digitiser or time-delay unit. Your GetParams array does this: 60 elements in pairs feed 30 receive channels, and adaptive processing (beamforming, STAP) then works on 30 channels instead of 60. The app's Subarrays controls set the block size, and the Array geometry tab draws the blocks as grey outlines.

What matters is **where the steering phase is applied**:

- **Phase applied per = Element**: every element still has its own phase shifter; subarrays only group the outputs. The pattern is identical to the unsubarrayed array.
- **Phase applied per = Subarray**: each subarray gets one phase, the one correct at its centre, so the elements inside a block are not steered relative to each other. That is cheaper (one phase shifter per block) but has a cost.

With one phase per subarray, the phase across the array becomes a staircase instead of a ramp, and that staircase has the subarray spacing D as its period. Two things follow:

1. Each subarray is an unsteered little array whose own pattern points at broadside. That pattern multiplies the total like a second element pattern, so the steered beam loses gain.
2. The staircase is periodic with spacing D, which is several wavelengths, so it creates grating-lobe-like **quantization lobes** at sinθ = sinθ₀ − mλ/D. Only the subarray pattern holds them down.

The *Subarray quantization lobes* preset: 8×16, λ/2, 1×4 subarrays (D = 2λ), steered 10° in azimuth.

| Steering applied per | Peak directivity | Highest azimuth lobe |
| --- | --- | --- |
| Element | 26.21 dBi | −12.95 dB (ordinary sidelobe) |
| Subarray | 24.91 dBi | −5.1 dB at −17.4° (quantization lobe) |

The formula predicts the lobe at sin⁻¹(sin10° − 0.5) = −19.0°; it appears at −17.4° because the subarray pattern pulls it toward broadside, the same way the element pattern pulls a beam (Section 6). The quantization lobe sits only 5 dB below the beam and costs 1.3 dB of gain, which is why subarray-level phase steering is limited to small scan angles. Real designs keep phase shifters at every element and put **time delay** at the subarray level, which fixes squint (Section 10) without quantization lobes.

Try this: set Geometry colour = Phase. With *Element*, the phase is a smooth ramp; with *Subarray*, it is constant within each grey box and jumps between boxes, and that staircase is what produces the lobes.

## 13. Failed elements: graceful degradation

One of the big selling points of a phased array is that it degrades gracefully. Losing a few elements barely changes the main beam. Sidelobes, though, especially low designed sidelobes, suffer quickly.

Click elements in the Array geometry tab to switch them off (red ×), or press **Fail 10%** for a random set. Example: a 16×16 array with 30 dB Taylor tapers on rows and columns, 26 of 256 elements failed at random:

| Quantity | All working | 26 failed (10%) |
| --- | --- | --- |
| Peak directivity | 27.71 dBi | 27.45 dBi |
| Azimuth sidelobe | −30.4 dB | −27.0 dB |
| Elevation sidelobe | −30.4 dB | −28.6 dB |

- **The main beam hardly notices.** The coherent sum loses about 20log₁₀(230/256) = 0.93 dB of signal, but the radiated power also drops, so directivity loses only 0.26 dB. Count transmitted power too and a transmit/receive array loses more (roughly 0.9 dB each way).
- **Sidelobes rise.** Each failure is like adding the missing element with the wrong sign, so K failures out of N leave a random error pattern whose average level is about K/(N−K)² relative to the peak: 26/230², or −33 dB here. Random peaks rise several dB above that average, and they add to the taper's own sidelobes. A 30 dB design slips to about −27 dB. A 40 dB design would be hit much harder, because the floor from failures does not scale with the design level.
- **Where they fail matters.** Centre elements carry the largest taper weights, so a centre failure costs more than an edge failure. Click a centre element and then an edge element and compare the sidelobe values.

This is why low-sidelobe radars specify a maximum failure rate (often 2 to 5%) before maintenance, and why the calibration and built-in test of each element is a big part of array design. Note that the app clears failures whenever you change the array's geometry, because element numbers change.

## 14. Connecting to your radar: the GetParams preset

The *GetParams radar (60-el linear)* preset rebuilds the antenna from `ref/GetParams.m`:

- 60 elements in a line along y (a ULA), isotropic gain pattern with a back baffle.
- Spacing d = λ\_min/(1 + sin75°), where λ\_min is the wavelength at 550 MHz, the top of the 470 to 550 MHz RF band. That is the Section 7 design rule, solved for a ±75° scan at the highest frequency, where spacing in wavelengths is largest. At the 510 MHz design frequency the spacing is 0.472λ, and the array spans 16.4 m.
- 2-element subarrays, as in `antenna.elem_per_subarray = 2`.
- A 30 dB Chebyshev column taper, matching the code's `chebyshev` tapers elsewhere (GetParams sets `bf_taper` to none; switch the taper off to compare).

| Steer Az | Peak directivity | HPBW (az) | Grating-lobe-free |
| --- | --- | --- | --- |
| 0° | 19.97 dBi | 2.17° | yes |
| 60° | 19.97 dBi | 4.35° | yes |
| 75° | 20.01 dBi | 8.76° | yes |

This is a surprise if you expect cosθ scan loss: the directivity does not drop at all. A linear array of isotropic elements makes a **fan beam** (a cone around the array axis), not a pencil beam. Scanning narrows the cone's opening while the beam widens in azimuth, and the two effects cancel, so the directivity of a ULA stays close to 2L/λ until near endfire. Section 6's planar-array scan loss does not apply. For your radar, though, the azimuth beamwidth still doubles from 2.2° to 4.4° at 60° and quadruples at 75°. That widens angle cells and lowers the angle accuracy (CRB) at wide scan, even though the gain is flat.

To check the spacing rule across the RF band, steer to 75° and slide f/fc to 550/510 = 1.078. The spacing becomes 0.509λ, whose grating-lobe-free limit is asin(1/0.509 − 1) = 79°, so 75° is still clean. Push f/fc higher and watch the u-v tab: a grating lobe line enters from the far side just past the design limit. Because phase shifters squint off-frequency, try both steering modes; per-look phase recomputation behaves like true time delay here.

The subarray outlines in the geometry tab show the 30 receive channels. With *Phase applied per = Element* (each element has its own phase shifter), the pattern is unchanged. Switch to *Subarray* and steer to 60° to see what would happen if only the 30 channels were phase-steered: quantization lobes from the 0.94λ subarray spacing.

## 15. Hands-on labs

Each lab takes about ten minutes. Write down your prediction before you move the control; the gap between what you expect and what you see is where the learning is.

**Lab 1: Beamwidth is aperture.** Start from *Textbook 8x8*. Note HPBW Az (12.62°). Predict the HPBW for 16 columns, then set Columns = 16. Then set dy = 0.25λ with 16 columns, the same aperture as 8 at 0.5λ. *Expect:* beamwidth tracks L/λ, not element count: doubling L halves the beam, and doubling N at fixed L does nothing.

**Lab 2: Pattern multiplication.** Open the Azimuth cut. Switch the element from Cosine to Isotropic (baffled) to Sinc. *Expect:* the grey array-factor curve never changes; only the orange curve and therefore the blue total change. Turn off the back baffle on Isotropic and find the identical beam at az = 180°.

**Lab 3: Scan loss.** Steer to 30°, 45°, 60° and 75° and record *Directivity at commanded* and *Beam pointing error*. Compare with −10log₁₀(cosθ). *Expect:* close to cosθ up to about 45°, then much worse, with the peak stuck near 61° at 75° commanded (Section 6).

**Lab 4: Grating lobes, live.** Load *Grating lobes (1 lambda)*, open the u-v tab, press **▶ Scan**. Then set dy = dz = 0.7λ and predict the scan angle where the red trail starts: sinθ = 1/0.7 − 1 gives 25.4°. Check it with the readout *Grating-lobe-free scan*.

**Lab 5: Triangular savings.** Set dy = 0.65λ, dz = 0.563λ with 12×10 elements. Compare the grating-lobe-free scan for Rectangular (32.6°) and Triangular (50.9°) lattices. Look at the u-v tab to see why: the copies move from a square to a hexagonal grid.

**Lab 6: Taper trade.** Load *Uniform 16x16* (steered 30°). Step the column taper through Taylor, Chebyshev, Hamming and Blackman, noting SLL Az, HPBW Az and taper loss. *Expect* the Section 9 trade: every dB of sidelobe costs beamwidth and gain. Then set Phase bits = 4 with Taylor 40 dB and watch the sidelobes come back.

**Lab 7: Squint.** Load *Wideband squint*. Drag f/fc from 0.9 to 1.1 with Phase shifters, then with True time delay. Use sinθ = (fc/f)sin45° to predict the peak at f/fc = 1.1 (40.0°).

**Lab 8: Break it gracefully.** Load *Taylor 16x16 (30 dB)*. Press **Fail 10%** twice and watch the SLL and the peak directivity. Restore, then click four centre elements and then four edge elements. *Expect:* the peak barely moves; sidelobes rise, and more so for centre failures.

**Lab 9: Your radar.** Load *GetParams radar (60-el linear)*. Scan 0° to 75° and watch directivity stay flat while the beamwidth grows (Section 14). Then set f/fc = 1.10 and scan again: when does the first grating lobe appear?

## 16. Quick reference and glossary

### Formulas

| Quantity | Formula | Section |
| --- | --- | --- |
| Array factor | AF(u) = Σ wₙ exp(j k rₙ·u), k = 2π/λ | 2 |
| Steering weights | wₙ = aₙ exp(−j k rₙ·u₀) | 2 |
| Pattern multiplication | F(u) = E(u)·AF(u); dB values add | 4 |
| Directivity | D(u) = 4π\|F(u)\|² / ∮\|F\|²dΩ | 5 |
| Aperture limit | D ≈ 4πA cosθ/λ² | 5, 6 |
| Uniform beamwidth | HPBW ≈ 0.886 λ/(L cosθ) rad | 2, 6 |
| Sine space | v = cos(el)sin(az), w = sin(el); visible: v² + w² ≤ 1 | 3 |
| Grating lobes | (v, w) = (v₀ + mλ/dy, w₀ + nλ/dz) | 7 |
| No-grating-lobe spacing | d ≤ λ/(1 + sinθmax) | 7 |
| Phase-shifter squint | sinθpeak = (fc/f) sinθ₀; Δθ ≈ (Δf/fc) tanθ₀ | 10 |
| Phase quantization loss | ≈ (π²/3)/2^(2b) (linear) | 11 |
| Subarray quantization lobes | sinθ = sinθ₀ − mλ/D | 12 |
| Taper efficiency | η = \|Σa\|²/(N Σa²) | 9 |

### Glossary

- **Array factor (AF)**: the pattern of an array of isotropic points with the chosen weights; depends only on geometry and weights.
- **Broadside / endfire**: the array normal (+x here) / the plane of the array.
- **dBi**: directivity in dB relative to an isotropic radiator.
- **Directivity**: peak radiation intensity relative to the average over the sphere. Gain also includes losses; the app shows directivity.
- **Element pattern**: one element's pattern in the array, assumed identical for all elements (ignoring edge effects and mutual coupling).
- **FNBW**: first-null beamwidth, null to null in a cut.
- **Grating lobe**: a full-strength replica of the main beam caused by spacing that is too wide (spatial aliasing).
- **HPBW**: half-power (−3 dB) beamwidth.
- **Lattice**: the repeating grid of element positions (rectangular or triangular).
- **Phase shifter / true time delay**: steering by a fixed phase (correct at one frequency) or by a delay (correct at all frequencies).
- **Quantization lobe**: a spurious lobe from a periodic phase error, from finite phase bits or one phase per subarray.
- **Scan loss**: directivity lost in the commanded direction relative to broadside.
- **Sine space (u-v)**: the direction-cosine plane where steering is a shift and lattices repeat; visible space is the unit circle.
- **SLL**: sidelobe level, the highest lobe outside the main lobe relative to the peak.
- **Squint**: beam pointing error with frequency when steering uses phase shifters.
- **Subarray**: a block of elements sharing one receiver, digitiser or delay unit.
- **Taper**: the amplitude weights across the aperture; trades sidelobes against beamwidth and gain.
- **Visible space**: the directions that physically exist, v² + w² ≤ 1.

### App scripting

```matlab
app = ArrayPatternExplorer();
app.applyPreset('Grating lobes (1 lambda)');
app.steer(30, 0);  app.showTab('uv');
app.setParams(struct('dy_lam', 0.7, 'dz_lam', 0.7));
app.startScan();  pause(10);  app.stopScan();
r = app.result();   % r.peak, r.m (metrics), r.gl (grating lobes), r.D_dbi ...
app.snapshot('out/figs/my_case.png');
```

The math lives in `+core/+array` (one short function per idea), the drawing in `+ui/PatternSurface3D.m`, and the tests in `tests/ArrayCoreTest.m`, which compares directivity against the Phased Array System Toolbox, and `tests/ArrayAppSmokeTest.m`.
