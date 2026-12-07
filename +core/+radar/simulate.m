function res = simulate(p)
%SIMULATE  One CPI of the Radar App Explorer: scene -> IQ cube (targets + clutter + noise)
%   -> PC -> DF -> beamforming -> map -> errors.
%   res = core.radar.simulate(p), fields as core.doppler.simulate plus
%     res.C      clutter cube (zeros when off), res.ct clutter truth per ring
%     res.bfOut  core.beam.process output (P [range x Doppler x beam], ace, info)
%     res.beam   index of the beam nearest each target (the map shows target 1's)
%     res.P      map: target 1's beam (bfOn), else the channel combination of App 4
cfg = core.radar.config(p);
t = tic;  sc = core.scene.trajectory(cfg);  tm.motion = toc(t);
t = tic;  [X, gen] = core.scene.dataCube(cfg, sc);  tm.cube = toc(t);
t = tic;  [C, ct] = core.radar.clutter(cfg, sc);  X = X + C;  tm.clutter = toc(t);
tr = core.scene.truth(cfg, sc, gen);
t = tic;
if cfg.sp.pcOn, Y = core.doppler.pulseCompress(X, cfg.wave.wf.s_ref); else, Y = X; end
tm.pc = toc(t);  t = tic;
if cfg.sp.dfOn, Z = core.doppler.dopplerFilter(Y, cfg.sp.w, cfg.sp.nfft); else, Z = Y; end
tm.df = toc(t);  t = tic;
[P, bfOut, beam, meas] = core.radar.mapAndMeasure(cfg, Z, tr, 1);
tm.bf = bfOut.time_s;  tm.map = toc(t) - tm.bf;
res = struct('cfg', cfg, 'sc', sc, 'gen', {gen}, 'truth', {tr}, 'X', X, 'C', C, 'ct', ct, 'Y', Y, 'Z', Z, ...
    'bfOut', bfOut, 'beam', beam, 'P', P, 'meas', {meas}, ...
    'time_ms', structfun(@(v) 1e3*v, tm, 'UniformOutput', false));
end
