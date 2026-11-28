function res = simulate(p)
%SIMULATE  One CPI of the Doppler Filter Explorer: scene -> IQ cube -> PC -> DF -> map -> errors.
%   res = core.doppler.simulate(p)
%     res.cfg    configuration container (core.doppler.config)
%     res.sc     motion model (core.scene.trajectory)
%     res.truth  truth record (core.scene.truth)
%     res.X      raw IQ datacube [fast time x pulse x channel], unit-power noise
%     res.Y      after pulse compression (= X when pcOn is false)
%     res.Z      after Doppler filtering (= Y when dfOn is false)
%     res.P      power map combined over channels (cfg.sp.chanView)
%     res.meas   peak measurements and errors against truth at the CPI centre
%     res.time_ms  time spent in each stage
cfg = core.doppler.config(p);
t = tic;  sc = core.scene.trajectory(cfg);  tm.motion = toc(t);
t = tic;  [X, gen] = core.scene.dataCube(cfg, sc);  tm.cube = toc(t);
tr = core.scene.truth(cfg, sc, gen);
t = tic;
if cfg.sp.pcOn, Y = core.doppler.pulseCompress(X, cfg.wave.wf.s_ref); else, Y = X; end
tm.pc = toc(t);  t = tic;
if cfg.sp.dfOn, Z = core.doppler.dopplerFilter(Y, cfg.sp.w, cfg.sp.nfft); else, Z = Y; end
tm.df = toc(t);  t = tic;
P = core.doppler.combineChannels(Z, cfg.sp.chanView, cfg.sp.chanSel);
meas = core.doppler.measure(cfg, P, tr);
tm.map = toc(t);
res = struct('cfg', cfg, 'sc', sc, 'gen', {gen}, 'truth', {tr}, 'X', X, 'Y', Y, 'Z', Z, 'P', P, ...
    'meas', {meas}, 'time_ms', structfun(@(v) 1e3*v, tm, 'UniformOutput', false));
end
