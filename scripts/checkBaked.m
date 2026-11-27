% checkBaked  Baked-lighting render vs the toolbox reference; timing -> out/baked.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'baked.txt'); if isfile(logf), delete(logf); end
p = core.array.defaultParams(); p.cosPowAz = 2; p.cosPowEl = 2; p.steerAz_deg = -30;
r = core.array.simulate(p);
f = figure('Visible', 'off', 'Position', [100 100 800 600]);
ax = axes(f);
h = ui.PatternSurface3D(ax);
h.update(r.az, r.el, r.D_dbi, 50);
title(ax, '3D Directivity Pattern');
exportgraphics(ax, fullfile(root, 'out', 'figs', 'baked_ref.png'), 'Resolution', 110);
close(f); lg(logf, 'exported');
uf = uifigure('Position', [100 100 700 600]); ax = uiaxes(uf, 'Position', [10 10 680 580]);
h = ui.PatternSurface3D(ax);
t = tic; h.update(r.az, r.el, r.D_dbi, 50); drawnow; lg(logf, sprintf('uifig first %.0f ms', 1e3*toc(t)));
t = tic; for k = 1:5, h.update(r.az, r.el, r.D_dbi + 0.1*k, 50); drawnow; end
lg(logf, sprintf('uifig update %.0f ms', 1e3*toc(t)/5));
close(uf); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
