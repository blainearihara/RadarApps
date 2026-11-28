function k = losKinematics(cfg, tgt, t)
%LOSKINEMATICS  Ownship-relative line-of-sight kinematics of one target at times t.
%   k = core.scene.losKinematics(cfg, tgt, t), t = column of scene times (s)
%   Relative position r = p_tgt - p_own, velocity v = v_tgt - v_own, acceleration a (ENU):
%     R     = |r|                                   range (m)
%     Rdot  = r.v / R                               range rate (m/s; > 0 opening)
%     Rddot = (|v|^2 + r.a - Rdot^2) / R            range acceleration (m/s^2)
%     body  = r in ownship body axes [right nose up] (nose along the ownship velocity)
%     az    = atan2(right, nose),  el = asin(up/R)  from the nose (deg; az > 0 = right)
%     u     = right/R = sin(az) cos(el)             direction cosine along the array axis
%     fd    = -2 Rdot / lambda                      Doppler (Hz; > 0 closing)
%   The instantaneous values replace the pulse-to-pulse differences of ref GenerateDataCube.
t = t(:);
[po, vo] = core.scene.propagate(cfg.own, t);
[pt, vt] = core.scene.propagate(tgt, t);
r = pt - po;  v = vt - vo;  a = tgt.acc0 - cfg.own.acc0;
R    = vecnorm(r, 2, 2);
Rdot = sum(r .* v, 2) ./ R;
[h, p] = core.scene.attitude(vo, cfg.own.heading0_deg);
[ax, ay, az] = core.scene.bodyAxes(h, p);
b = [sum(r .* ax, 2), sum(r .* ay, 2), sum(r .* az, 2)];
k.t_s       = t;
k.R_m       = R;
k.Rdot_mps  = Rdot;
k.Rddot_mps2 = (sum(v.^2, 2) + sum(r .* a, 2) - Rdot.^2) ./ R;
k.az_deg    = atan2d(b(:,1), b(:,2));
k.el_deg    = asind(b(:,3) ./ R);
k.u         = b(:,1) ./ R;
k.fd_hz     = -2 * Rdot / cfg.wave.lambda_m;
k.posOwn_m  = po;   k.velOwn_mps = vo;
k.posTgt_m  = pt;   k.velTgt_mps = vt;
k.ownHeading_deg = h;  k.ownPitch_deg = p;
end
