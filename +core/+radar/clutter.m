function [C, ct] = clutter(cfg, sc)
%CLUTTER  Ground-clutter cube of the CPI (zeros when cfg.clut.on is false), blanked like the
%   targets while transmitting. Wraps core.scene.clutterCube.
w = cfg.wave;
if ~cfg.clut.on
    C = complex(zeros(w.N_PRI, w.N, cfg.ant.numChan));
    ct = struct('R_m', [], 'mlcFd_hz', [], 'mlcAz_deg', [], 'cnr_db', [], 'horizon_m', NaN);
    return
end
[C, ct] = core.scene.clutterCube(cfg, sc);
if cfg.sim.eclipseOn, C(1:w.N_T, :, :) = 0; end
end
