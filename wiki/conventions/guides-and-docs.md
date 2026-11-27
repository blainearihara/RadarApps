---
status: active
updated: 2026-11-27
verified: 2026-11-27
files: [README.md, docs/guides/, scripts/docNumbers.m]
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
  `out/docnumbers.txt` (APE). Stale numbers do happen — the MFE guide said the peak was at 671 µs
  long after [[mfe-time-convention]] made it 488 µs (fixed 2026-11-27). After any change to an
  app's behaviour, re-check its guide.
- The first APE tour was a Claude artifact ("Array Pattern Explorer: A Guided Tour of 2-D Phased
  Arrays"); the repo guides supersede it.
- Exists: MFE, APE guides. Missing: FFT Explorer ([[roadmap]]).
