function sc = trajectory(cfg)
%TRAJECTORY  Two-level motion model: scene time t0, then pulse by pulse across the CPI.
%   sc = core.scene.trajectory(cfg)
%   1. Every object moves from its t = 0 state to the scene time t0 (cfg.sim.t0_s); that state
%      is the truth at the start of the CPI.
%   2. Within the CPI, pulse n is transmitted at t_n = t0 + n PRI (n = 0 ... N-1); the motion
%      is evaluated at every t_n (stop-and-hop: range at the transmit time).
%   The CPI centre is t_c = t0 + (N-1)/2 PRI, the midpoint of the pulse times, where the Doppler
%   filter's estimate is referenced (errors are measured against truth at t_c).
%     sc.t_s, sc.tc_s       pulse times and CPI centre (s)
%     sc.own.pos_m/vel_mps  ownship over the pulses (N x 3);  heading_deg / pitch_deg
%     sc.tgt(k).kin         core.scene.losKinematics over the pulses
%     sc.tgt(k).kinC        the same at the CPI centre
w = cfg.wave;
sc.t_s  = cfg.sim.t0_s + w.t_pulse_s;
sc.tc_s = cfg.sim.t0_s + (w.N - 1)/2 * w.pri_s;
[sc.own.pos_m, sc.own.vel_mps] = core.scene.propagate(cfg.own, sc.t_s);
[sc.own.heading_deg, sc.own.pitch_deg] = core.scene.attitude(sc.own.vel_mps, cfg.own.heading0_deg);
K = numel(cfg.tgt);
sc.tgt = struct('kin', cell(K, 1), 'kinC', []);
for k = 1:K
    sc.tgt(k).kin  = core.scene.losKinematics(cfg, cfg.tgt(k), sc.t_s);
    sc.tgt(k).kinC = core.scene.losKinematics(cfg, cfg.tgt(k), sc.tc_s);
end
end
