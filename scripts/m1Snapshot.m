%M1SNAPSHOT  Milestone-1 diagnostic figure of the core (no app yet) -> out/figs/m1_core.png
root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'setupPaths.m'));
p = core.defaultParams();
o = core.simulate(p);
d = o.der;  us = 1e6;
f = figure('Visible', 'off', 'Position', [100 100 1100 900], 'Color', 'w');
tl = tiledlayout(f, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, sprintf('Milestone 1 core check: %s, T = %.1f \\mus, B = %.2f MHz, BT = %.1f, PRI = %.1f \\mus', ...
    o.wf.label, d.T_s*us, p.bw_hz/1e6, d.BT, d.PRI_s*us));

% (1) received signal over [-margin, PRI): previous-PRI tail drawn dashed
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');
nm = round(d.margin_s / d.dt_s);
tPrev = (-nm:-1).' * d.dt_s;
plot(ax, tPrev*us, real(o.scene.x(end-nm+1:end)), '--', 'Color', [0.5 0.5 0.5]);
plot(ax, o.scene.t_s*us, real(o.scene.x), 'b');
xline(ax, 0, 'k:');
xlabel(ax, 't (\mus)');  ylabel(ax, 'Re\{x(t)\}');
title(ax, 'Received signal x(t), one PRI (dashed: end of previous PRI)');
legend(ax, {'previous PRI', 'x(t)'}, 'Location', 'northeast');
xlim(ax, [-d.margin_s, d.PRI_s]*us);

% (2) matched-filter output, dB, full PRI
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');
ydb = 20*log10(abs(o.y) / max(abs(o.y)) + 1e-12);
plot(ax, o.lag_s*us, ydb, 'b');
xline(ax, [o.scene.tgt.delay_s]*us, 'r--', 'target t_k');
ylim(ax, [-60 3]);  xlim(ax, [0 d.PRI_s]*us);
xlabel(ax, '\tau (\mus)  (delay-corrected)');  ylabel(ax, '|y(\tau)| (dB, peak-normalized)');
title(ax, 'Circular matched-filter output y(\tau); peak lands on t_k');

% (3) compressed-pulse comparison around zero lag
ax = nexttile(tl);  hold(ax, 'on');  grid(ax, 'on');
cases = {'LFM','none','rx'; 'NLFM','none','rx'; 'LFM','hamming','rx'; 'LFM','chebyshev','rx'};
for k = 1:size(cases, 1)
    q = p;  q.modulation = cases{k,1};  q.mfWindow = cases{k,2};  q.windowPlacement = cases{k,3};
    M = core.pulseMetrics(q);
    plot(ax, M.lag_s*us, 20*log10(M.rNorm + 1e-12), 'DisplayName', ...
        sprintf('%s, window %s: PSLR %.1f dB, -3 dB %.2f \\mus', cases{k,1}, cases{k,2}, M.pslr_db, M.w3_s*us));
end
xlim(ax, [-12 12] / p.bw_hz * us);  ylim(ax, [-70 3]);
xlabel(ax, '\tau - t_k (\mus)');  ylabel(ax, 'dB');
title(ax, 'Compressed pulse, zero Doppler (NLFM a = 0.5, g = 1.5 from GetParams)');
legend(ax, 'Location', 'southoutside', 'NumColumns', 2);

out = fullfile(root, 'out', 'figs', 'm1_core.png');
exportgraphics(f, out, 'Resolution', 130);
close(f);
fprintf('Saved %s\n', out);
