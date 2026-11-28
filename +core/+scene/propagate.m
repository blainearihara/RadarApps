function [pos, vel] = propagate(obj, t)
%PROPAGATE  Constant-acceleration ENU motion from the t = 0 state.
%   [pos, vel] = core.scene.propagate(obj, t)
%     obj.pos0, obj.vel0, obj.acc0   1x3 ENU state at t = 0 (m, m/s, m/s^2)
%     t                              column of times from the scene start (s)
%     pos(t) = p0 + v0 t + a t^2/2,  vel(t) = v0 + a t      (rows = times, columns = E N U)
%   Same model as ref/ScenarioGeneration/propagatePosition.m.
t = t(:);
pos = obj.pos0 + t .* obj.vel0 + 0.5 * t.^2 .* obj.acc0;
vel = obj.vel0 + t .* obj.acc0;
end
