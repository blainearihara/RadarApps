function S = targetSchema()
%TARGETSCHEMA  Fields of one target (an element of p.targets), with the same columns as
%   core.scene.paramSchema. A target is placed at t = 0 by range and angle relative to the
%   ownship heading: azimuth from the heading theta on the North-East plane, elevation from the
%   ownship pitch phi, so its kinematics are independent of the beam (Blaine 2026-12-01; until then
%   the azimuth was an offset from the beam). Velocity and acceleration are absolute ENU; the
%   heading (theta, phi) is the nose direction. Defaults: Target 1 of ref/Scenarios/narwal_acc.m
%   (60 nmi, 20 deg right of the nose), with Blaine's RCS (22 dBsm) and no acceleration.
C = {
'range_m'      'm'     111120  100    1e6    100   {}  'target' 'narwal_acc Targets(1).startEnu_m (60 nmi)' 'Range from the ownship at t = 0'
'az_deg'       'deg'   20      -180   180    0.1   {}  'target' 'Blaine 2026-12-01 (narwal_acc: 20 deg right of the nose)' 'Azimuth from the ownship heading theta, on the North-East plane, at t = 0 (+ = clockwise / right)'
'el_deg'       'deg'   0       -90    90     0.1   {}  'target' 'Blaine 2026-12-01 (narwal_acc: same altitude)' 'Elevation from the ownship pitch phi (above the North-East plane) at t = 0'
'vE_mps'       'm/s'   300     -3000  3000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity East'
'vN_mps'       'm/s'   -400    -3000  3000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity North'
'vU_mps'       'm/s'   0       -1000  1000   1     {}  'target' 'narwal_acc Targets(1).velEnu_mps' 'Velocity Up'
'heading_deg'  'deg'   atan2d(300, -400) -180 180 0.1 {}  'target' 'Blaine 2026-12-01 (= velocity direction)' 'Heading theta from true North on the North-East plane at t = 0 (+90 = East); differs from the velocity = crabbing'
'pitch_deg'    'deg'   0       -90    90     0.1   {}  'target' 'Blaine 2026-12-01' 'Pitch phi above the North-East plane at t = 0'
'aE_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'Blaine 2026-11-29: 0 (narwal_acc: 18)' 'Acceleration East'
'aN_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'Blaine 2026-11-29: 0 (narwal_acc: 18)' 'Acceleration North'
'aU_mps2'      'm/s^2' 0       -100   100    0.5   {}  'target' 'narwal_acc Targets(1).accEnu_mps2' 'Acceleration Up'
'swerling'     ''      0       0      4      1     {}  'target' 'Blaine 2026-12-05 (per target; was one model for all)' 'Swerling model 0-4 of this target; one RCS draw per CPI (ref/utils/calcPdPfa convention)'
'rcsSeed'      ''      1       0      1e6    1     {}  'target' 'Blaine 2026-12-05' 'Seed of this target''s RCS draw (Randomize RCS draw picks a new one)'
'rcs_dbsm'     'dBsm'  22      -40    60     0.5   {}  'target' 'Blaine 2026-11-29: 22 (was 30; narwal_acc: 9 dBsm)' 'Mean radar cross section (default raised so the target shows before beamforming)'
};
S = core.scene.schemaTable(C);
end
