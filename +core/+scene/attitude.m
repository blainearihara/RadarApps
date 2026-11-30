function [heading_deg, pitch_deg] = attitude(obj, vel)
%ATTITUDE  Nose direction of a platform over time, from its heading (roll 0).
%   [h, p] = core.scene.attitude(obj, vel)
%     obj  cfg.own or cfg.tgt(k): vel0 (velocity at t = 0) and hdg0 (unit heading at t = 0, ENU)
%     vel  velocities at the times wanted (rows, ENU, m/s)
%     h = compass heading of the nose (deg from North, + toward East), p = pitch (deg)
%   At t = 0 the nose points along hdg0 (Blaine 2026-11-30). When the heading differs from the
%   velocity the platform crabs: its crab angle (nose minus track, in compass heading and in
%   pitch) at t = 0 is kept, so the nose turns with the track when the velocity changes.
%   With heading = velocity direction (the default) the nose follows the velocity. A platform
%   at rest at t = 0, or at that time, points along hdg0.
[hH, pH] = angles(obj.hdg0);
[hV, pV] = angles(vel);
wrap = @(a) mod(a + 180, 360) - 180;
if norm(obj.vel0) < 1e-3
    dH = 0;  dP = 0;  still = true(size(hV));
else
    [h0, p0] = angles(obj.vel0);
    dH = wrap(hH - h0);  dP = pH - p0;                 % crab angle at t = 0
    still = vecnorm(vel, 2, 2) < 1e-3;
end
heading_deg = wrap(hV + dH);
pitch_deg = min(max(pV + dP, -90), 90);
heading_deg(still) = hH;
pitch_deg(still) = pH;
end

function [h, p] = angles(v)
% Compass heading atan2(E, N) and pitch asin(U / |v|) of the rows of v.
h = atan2d(v(:,1), v(:,2));
p = asind(v(:,3) ./ max(vecnorm(v, 2, 2), eps));
end
