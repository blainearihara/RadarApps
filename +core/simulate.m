function out = simulate(p)
%SIMULATE  Everything expensive for one parameter set, computed once (the app caches this).
%   out = core.simulate(p) -> fields p, der, wf, scene, y (corrected lag, from scene.x),
%   yClean (noise-free), yNoise (noise-only), lag_s, mf (matchedFilter info), snr (core.snrTable).
[p, der] = core.validateParams(p);
wf    = core.makeWaveform(p);
scene = core.buildEchoes(p, wf);
[y, lag_s, mf] = core.matchedFilter(scene.x, wf);
yClean = core.matchedFilter(scene.x_clean, wf);
yNoise = core.matchedFilter(scene.noise .* scene.mask, wf);   % noise-only output (zeros if off)
out = struct('p', p, 'der', der, 'wf', wf, 'scene', scene, 'y', y, 'yClean', yClean, ...
    'yNoise', yNoise, 'lag_s', lag_s, 'mf', mf);
out.snr = core.snrTable(out);
end
