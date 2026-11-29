function [range_m, azOffset_deg, el_deg] = relativeRae(cfg, pos0)
%RELATIVERAE  Inverse of the target placement: ENU position at t = 0 -> range, azimuth offset
%   from the beam centre, and elevation, relative to the ownship at t = 0.
%   [range_m, azOffset_deg, el_deg] = core.scene.relativeRae(cfg, pos0), pos0 = 1x3 ENU (m)
%   Body axes of the ownship at t = 0 (nose along its velocity): r = pos0 - p_own(0),
%     range = |r|,  az = atan2(r.right, r.nose),  el = asin(r.up / range),  azOffset = az - beamAz
%   core.scene.config places a target with exactly these three numbers, so the two round-trip.
o = cfg.own;
[h, p] = core.scene.attitude(o.vel0, o.heading0_deg);
[ax, ay, az] = core.scene.bodyAxes(h, p);
r = pos0(:).' - o.pos0;
range_m = norm(r);
az_deg = atan2d(dot(r, ax), dot(r, ay));
el_deg = asind(dot(r, az) / max(range_m, eps));
azOffset_deg = mod(az_deg - cfg.ant.beamAz_deg + 180, 360) - 180;
end
