% profSurf  Render cost of a 181x361 pattern surface under different settings -> out/profsurf.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'profsurf.txt');
if isfile(logf), delete(logf); end
p = core.array.defaultParams(); r = core.array.simulate(p);
cases = {'uifig gouraud', 'uifig none', 'uifig flat', 'figure gouraud', 'uifig gouraud 2deg'};
for c = 1:numel(cases)
    nm = cases{c};
    if startsWith(nm, 'figure'), f = figure('Position', [100 100 700 600]); ax = axes(f);
    else, f = uifigure('Position', [100 100 700 600]); ax = uiaxes(f, 'Position', [10 10 680 580]); end
    q = p; if contains(nm, '2deg'), q.gridStep_deg = 2; end
    rr = core.array.simulate(q);
    h = ui.PatternSurface3D(ax);
    if contains(nm, 'none'), h.Surf.FaceLighting = 'none'; end
    if contains(nm, 'flat'), h.Surf.FaceLighting = 'flat'; end
    t = tic; h.update(rr.az, rr.el, rr.D_dbi, 50); drawnow; t0 = toc(t);
    t = tic; for k = 1:3, h.update(rr.az, rr.el, rr.D_dbi + 0.1*k, 50); drawnow; end
    lg(logf, sprintf('%-20s first %6.0f ms, update %6.0f ms', nm, 1e3*t0, 1e3*toc(t)/3));
    close(f);
end
lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
