# RadarApps wiki — index

Rules for using and maintaining this wiki: `../CLAUDE.md`. Start with [[roadmap]] and the end of [[log]].

## Top level
- [[roadmap]] — status per app against the definition of done, next steps, noted-not-fixed issues
- [[log]] — chronological record of sessions and decisions

## Apps
- [[matched-filter-explorer]] — App 1: pulse compression with echoes sliding through a fixed filter
- [[array-pattern-explorer]] — App 2: 2-D phased-array patterns, toolbox-style 3D view
- [[fft-explorer]] — App 3: the DFT as a filter bank, and the FFT that computes it
- [[doppler-filter-app]] — App 4 (in progress): Doppler Filter Explorer on an IQ cube from a motion model
- [[doppler-filter-revisions]] — App 4: Blaine's revision rounds 1-5 (what was asked, built, and Claude's choices)
- [[doppler-filter-revisions-2]] — App 4: revision rounds 6 onward (headings, pattern overlay, unfolding, tx taper, per-target Swerling)
- [[radar-app-explorer]] — App 5 (in progress): branched from App 4; ground clutter, four beamformers (conventional, MVDR, multi-bin STAP, JDL STAP), angle cut

## Conventions
- [[app-architecture]] — classdef + uifigure, +core/+ui split, schema → defaults → validate, caching
- [[ui-style]] — layout and control patterns Blaine has asked for, and ones he rejected
- [[companion-scripts]] — the bare-minimum math script for each app (standard + examples)
- [[testing]] — what the tests check, textbook/toolbox numbers, headless app tests
- [[units-and-time]] — SI with suffixes, time zero, R = c·t/2, normalization
- [[guides-and-docs]] — README sections, guided-tour guides, numbers from scripts

## Decisions
- [[no-app-designer]] — UIs in code, never `.mlapp`
- [[mfe-fixed-filter-sliding-echoes]] — the filter stays put; echoes slide through it
- [[mfe-time-convention]] — t = 0 at transmit start, R = c·t/2, no transmitted-pulse overlay
- [[mfe-window-placement]] — windows offered on receive (mismatched) or transmit
- [[mfe-defaults-from-getparams]] — defaults copied from `ref/GetParams.m`
- [[array-own-core-vs-toolbox]] — own array math, checked against `pattern()`
- [[array-baked-lighting]] — precomputed lighting for the 3D surface (42 s → 35 ms)
- [[fft-dft-as-filter-bank]] — DFT taught first as a bank of correlators
- [[consolidate-into-radarapps]] — one working copy; private ref/ kept local
- [[scene-fresh-motion-model]] — new +core/+scene motion model and datacube; ref fixes; nothing wrapped
- [[scene-two-level-time]] — scene-time slider t0, then pulse-by-pulse motion across one CPI
- [[targets-placed-in-beam]] — targets by range + azimuth offset from the beam centre
- [[noise-normalized-processing]] — unit noise per sample; PC and DF keep noise at 0 dB
- [[swerling-per-cpi]] — one RCS draw per CPI (calcPdPfa convention)
- [[jdl-lpr-per-beam]] — JDL's 3 LPR beams centred on each output beam (ref centres one LPR on the steering angle)

## Concepts
- [[pulse-compression]] — matched filter, SNR gain, measured LFM/NLFM sidelobes
- [[lfm-and-tangent-nlfm]] — LFM and the tangent NLFM (a, g), PSLR table
- [[phase-codes]] — Barker and Frank codes
- [[windows-and-mismatch-loss]] — sidelobes vs mainlobe width vs loss, ENBW, scalloping
- [[range-doppler-coupling]] — LFM peak shift f_d·T/B
- [[eclipsing-and-range-ambiguity]] — blanking during transmit, wrapping beyond one PRI
- [[array-factor-2d]] — geometry, steering, element patterns, directivity in dBi
- [[grating-lobes]] — sine space, spacing, scan limits
- [[dft-as-filter-bank]] — DFT/FFT, zero padding, leakage, processing gain
- [[doppler-filtering]] — slow-time DFT, folding, resolution, gains, acceleration smear; App 4 numbers
- [[stap-and-clutter]] — constant-gamma clutter, the four beamformers compared, checks against ref/, STAP lessons

## Shared code
- [[teaching-app-base]] — `+ui/TeachingAppBase.m`, the base class of every app
- [[signal-chain-app-base]] — `+ui/SignalChainAppBase.m`: top bar / accordion / scene / map / cuts layout, schema-driven discrete sliders
- [[pattern-surface-3d]] — `+ui/PatternSurface3D.m`, toolbox-look 3D pattern renderer
- [[waveform-generator]] — `ref/WaveformGenerator.m`: interface, normalization, five quirks
- [[doppler-filter]] — `ref/DopplerFilter.m`: interface and two confirmed issues (fixed in our own FFT)
- [[scene-core]] — `+core/+scene`: config container, motion model, range equation, datacube
- [[generate-datacube]] — `ref/GenerateDataCube.m` and the scenario/class files: findings
- [[getparams]] — `ref/GetParams.m`: the parameter source for defaults (not callable here)
- [[array-ref-functions]] — `ref/Compute*/Generate*/Get*` array-gain functions and their conventions

## Environment
- [[matlab-mcp]] — running MATLAB through the MCP server: gotchas and workarounds
- [[git-and-shell]] — committing from the desktop-app shell, pushing, delete permission
- [[toolboxes]] — what is installed on Blaine's Mac

## History (read-only sources)
- `history/NOTES_MatlabApp_2026-11-24.md` — the original project log from MatlabApp (Apps 1–2)
