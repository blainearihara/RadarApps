% profVisible  Per-object redraw time in the VISIBLE app; logs to out/profvis.txt line by line.
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'profvis.txt');
if isfile(logf), delete(logf); end
lg(logf, 'start');
app = ArrayPatternExplorer(); drawnow; lg(logf, 'built');
r = app.result(); H = app.H;
items = {
 'idle drawnow', @(k) 0
 'surf3d data',  @(k) app.Surf3D.update(r.az, r.el, r.D_dbi + 0.01*k, 50)
 'title3d',      @(k) set(H.ax3.Title, 'String', {'3D', sprintf('%d', k)})
 'uvIm',         @(k) set(H.uvIm, 'CData', r.uv.D_dbi + 0.01*k)
 'cutY',         @(k) set(H.cutAz.tot, 'YData', r.cut.az.tot_db + 0.01*k)
 'cutTitle',     @(k) set(H.axAz.Title, 'String', sprintf('cut %d', k))
 'geoSc',        @(k) set(H.geoSc, 'CData', rand(64,1))
 'table',        @(k) set(app.C.table, 'Data', [app.C.table.Data(:,1), repmat({sprintf('%d', k)}, size(app.C.table.Data,1), 1)])
 'fLbl',         @(k) set(app.C.fLbl, 'Text', sprintf('f %d', k))
 };
for i = 1:size(items, 1)
    f = items{i, 2};
    t = tic; for k = 1:2, f(k); drawnow; end
    lg(logf, sprintf('%-14s %7.0f ms', items{i,1}, 1e3*toc(t)/2));
end
for a = [5 10]
    t = tic; app.setParam('steerAz_deg', a); s1 = toc(t);
    t = tic; drawnow; lg(logf, sprintf('steer %g: set %.0f ms, draw %.0f ms', a, 1e3*s1, 1e3*toc(t)));
end
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
