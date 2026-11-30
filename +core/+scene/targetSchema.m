function S = targetSchema()
%TARGETSCHEMA  Fields of one target (an element of p.targets), with the same columns as
%   core.scene.paramSchema. A target is placed at t = 0 by range and angle relative to the
%   ownship and the beam, so every target defaults to the beam centre (azOffset 0) and stays in
%   the beam when the ownship or beam changes (Blaine 2026-11-28). Velocity and acceleration are
%   absolute ENU. Defaults: Target 1 of ref/Scenarios/narwal_acc.m (60 nmi, 20 deg right of the
%   nose = the beam centre, 500 m/s, accelerating 25.5 m/s^2), except the RCS: 30 dBsm instead
%   of 9 so the target stands out per channel, before beamforming (Blaine 2026-11-28).
C = {
'range_m'      'm'     111120  100    1e6    100   {}  'target' 'narwal_acc Targets(1).startEnu_m (60 nmi)' 'Range from the ownship at t = 0'
'azOffset_deg' 'deg'   0       -180   180    0.1   {}  'target' 'Blaine 2026-11-28' 'Azimuth from the beam centre at t = 0 (e.g. +0.4 or -1.2 deg)'
'el_deg'       'deg'   0       -90    90     0.1   {}  'target' 'narwal_acc (same altitude)' 'Elevation from the ownship level plane at t = 0'
'vE_mps'       'm/s'   300     -3000  3000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity East'
'vN_mps'       'm/s'   -400    -3000  3000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity North'
'vU_mps'       'm/s'   0       -1000  1000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity Up'
'hdgE'         ''      0.6     -1     1      0.01  {}  'target' 'Blaine 2026-11-30 (= velocity direction)' 'Heading East at t = 0 (normalized with N, U); differs from the velocity = crabbing'
'hdgN'         ''      -0.8    -1     1      0.01  {}  'target' 'Blaine 2026-11-30 (= velocity direction)' 'Heading North (normalized with E, U)'
'hdgU'         ''      0       -1     1      0.01  {}  'target' 'Blaine 2026-11-30 (= velocity direction)' 'Heading Up (normalized with E, N)'
'aE_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'Blaine 2026-11-29: 0 (narwal_acc: 18)' 'Acceleration East'
'aN_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'Blaine 2026-11-29: 0 (narwal_acc: 18)' 'Acceleration North'
'aU_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'narwal_acc Targets(1).accEnu_mps2' 'Acceleration Up'
'rcs_dbsm'     'dBsm'  22      -40    60     0.5   {}  'target' 'Blaine 2026-11-29: 22 (was 30; narwal_acc: 9 dBsm)' 'Mean radar cross section (default raised so the target shows before beamforming)'
};
S = core.scene.schemaTable(C);
end
