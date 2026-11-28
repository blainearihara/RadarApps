---
status: active
updated: 2026-11-28
verified: 2026-11-28
files: [ref/GenerateDataCube.m, ref/RadarRangeEquation.m, ref/SwerlingFactor.m, ref/ClassDefs/, ref/CreateSubarrayGroups.m, ref/ComputeSubarrayLocations.m, ref/Scenarios/, ref/ScenarioGeneration/]
tags: [shared-code, ref, datacube, motion-model]
---
# ref datacube and scenario code (Blaine's, read-only, local only)

Source for [[scene-core]] (added by Blaine 2026-11-28; `ClassDefs/`, `CreateSubarrayGroups`,
`ComputeSubarrayLocations` added the same day). Not called by the apps.

## What each file does
- `GenerateDataCube(t, simParams, iPrf, iTarg)`: one target's echo cube for one look; target and
  platform positions propagated per PRI (N+1 points), range rate from differences, SNR from
  `RadarRangeEquation`, Swerling factor, spatial + temporal steering, spline fractional delay,
  wrap into the PRI, drop the transmit samples; fills a `Truth` object.
- `RadarRangeEquation`: dB sum with per-element power and |AF|² gains, two-way atmospheric loss.
- `ClassDefs/Platform`, `Target`: state holders with `PropPosition` (N+1 pulse times);
  `Truth`: range, Ṙ, f_d, az, el, bins, model SNR.
- `Scenarios/*.m` (`narwal_acc` is GetParams' default): Txship, Rxship, Targets in ENU.
  `ScenarioGeneration/ScenarioGenerator.m` (App Designer style) and `plotCMSScenarioEnu.m`: the
  scene plot style Blaine wants: faded track, black-edged final marker, fixed-length velocity
  arrow, drop lines to the ground plane, view(−20, 45), km axes.

## Findings (2026-11-28, from reading; t11 measures the first)
1. Doppler phase 2π n f_d(n)/PRF: right for constant velocity; for acceleration it doubles the
   sweep (19.5 rad drift over a 0.2 s CPI at 50 m/s² vs −4πR/λ; SceneCoreTest t11).
2. The fast-time Doppler shift is computed but the line applying it is commented out; the
   frequency-domain fractional delay is computed then replaced by a per-pulse spline loop.
3. No noise is added (left to the caller); amplitude √(SNR/N_T) assumes unit noise.
4. `SwerlingFactor` 3/4: √(−4 ln U)/π has mean ≈ 0.56 and is not chi-square 4; 2/4 draw once
   per CPI like 1/3. `ref/utils/verify_calcPdPfa.m` treats 3/4 as exponential.
5. Elevation is absolute (pitch ignored) while azimuth is heading-relative.
