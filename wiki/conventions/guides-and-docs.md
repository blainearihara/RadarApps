---
status: active
updated: 2026-11-28
verified: 2026-11-27
files: [README.md, docs/guides/, scripts/docNumbers.m, scripts/fftDocNumbers.m]
tags: [convention, docs]
---
# Guides and docs

- **README**: one section per app — what it teaches, launch, controls, parameter table, suggested
  experiments (numbered; e.g. MFE #8 range-Doppler coupling, #11 targets interfering).
- **Guided tours** (`docs/guides/<App>Explorer_Guide.md` + `.pdf`): student walkthroughs — what to
  look at, the physics, short experiments with the numbers to expect. Markdown reads on GitHub;
  the 4 diagrams were pulled out of the PDFs as images into `docs/guides/images/` because the
  Markdown export dropped them.
- **Numbers in docs come from a script**, not typed by hand: `scripts/docNumbers.m` →
  `out/docnumbers.txt` (APE); `scripts/fftDocNumbers.m` → `out/fftdocnumbers.txt` (FFT, runs each
  preset through the core exactly as `applyPreset` does). Stale numbers do happen — the MFE guide said the peak was at 671 µs
  long after [[mfe-time-convention]] made it 488 µs (fixed 2026-11-27). After any change to an
  app's behaviour, re-check its guide.
- The first APE tour was a Claude artifact ("Array Pattern Explorer: A Guided Tour of 2-D Phased
  Arrays"); the repo guides supersede it.
- **How guides are made:** written as a Claude Doc (byline date · @Blaine Arihara; sections with
  *What you see / Why / Try it*; a lab sequence; a quick-reference + glossary + scripting card), then
  exported from the doc to PDF (letter) and Markdown. Diagrams in the doc are lost in the Markdown
  export: pull them out of the PDF with `pdfimages` into `docs/guides/images/`.
- **Before publishing a guide**, check its claims against the running app, not only the core: control
  labels, panel layout, plot styles (2026-11-28 the FFT draft had a wrong panel count and a wrong
  checkbox name, caught by snapshots).
- The FFT guide never mentions Doppler (the app is kept Doppler-free on purpose; [[fft-explorer]]).
- Exists: MFE, APE, FFT guides. FFT Doc: https://claude.ai/artifact/M4EPPvRqqXw8fGjSGeZakQ
