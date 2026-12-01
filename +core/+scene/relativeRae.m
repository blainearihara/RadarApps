function [range_m, az_deg, el_deg] = relativeRae(cfg, pos0)
%RELATIVERAE  Target placement from an ENU position at t = 0 (inverse of core.scene.config's).
%   [range_m, az_deg, el_deg] = core.scene.relativeRae(cfg, pos0), pos0 = 1x3 ENU (m)
%   r = pos0 - ownship position at t = 0;
%     range = |r|
%     az    = bearing of r on the North-East plane - ownship heading theta  (+ = right)
%     el    = elevation of r above the North-East plane - ownship pitch phi
%   (Blaine 2026-12-01: target angles from the ownship heading, independent of the beam.)
o = cfg.own;
th = atan2d(o.hdg0(1), o.hdg0(2));  ph = asind(o.hdg0(3));
r = pos0(:).' - o.pos0;
range_m = norm(r);
az_deg = mod(atan2d(r(1), r(2)) - th + 180, 360) - 180;
el_deg = asind(r(3) / max(range_m, eps)) - ph;
end
