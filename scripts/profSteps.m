% profSteps  Step-by-step render timing; each line is written immediately.
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'profsteps.txt');
L = @(s) lg(logf, s);
L('start');
app = ArrayPatternExplorer('Visible', 'off'); L('built');
drawnow; L('first draw');
for a = [4 6 8]
    t = tic; app.setParam('steerAz_deg', a); s1 = toc(t);
    t = tic; drawnow; L(sprintf('steer %g: set %.0f ms, draw %.0f ms', a, 1e3*s1, 1e3*toc(t)));
end
r = app.result(); H = app.H;
items = {
 'surf3d',    @(k) app.Surf3D.update(r.az, r.el, r.D_dbi + k, 50)
 'title3d',   @(k) set(H.ax3.Title, 'String', {'3D', sprintf('%d', k)})
 'uvIm',      @(k) set(H.uvIm, 'CData', r.uv.D_dbi + k)
 'uvClim',    @(k) set(H.axUV, 'CLim', [-20 20] + k)
 'uvTitle',   @(k) set(H.axUV.Title, 'String', {'uv', sprintf('%d', k)})
 'uvGL',      @(k) set(H.uvGLv, 'XData', 0.1*k, 'YData', 0)
 'cutY',      @(k) set(H.cutAz.tot, 'YData', r.cut.az.tot_db + k)
 'cutSteer',  @(k) set(H.cutAz.steer, 'XData', [k k])
 'cutTitle',  @(k) set(H.axAz.Title, 'String', sprintf('cut %d', k))
 'cutYLim',   @(k) set(H.axAz, 'YLim', [-50-k 3])
 'geoSc',     @(k) set(H.geoSc, 'CData', rand(64,1))
 'geoTitle',  @(k) set(H.axG.Title, 'String', {'geo', sprintf('%d', k)})
 'geoLim',    @(k) set(H.axG, 'XLim', [-3 3] - 0.1*k)
 'table',     @(k) set(app.C.table, 'Data', [app.C.table.Data(:,1), repmat({sprintf('%d', k)}, size(app.C.table.Data,1), 1)])
 'fLbl',      @(k) set(app.C.fLbl, 'Text', sprintf('f %d', k))
 'slider',    @(k) set(app.C.azSl, 'Value', k)
 };
for i = 1:size(items, 1)
    f = items{i, 2};
    t = tic; for k = 1:2, f(k); drawnow; end
    L(sprintf('%-10s %.0f ms', items{i,1}, 1e3*toc(t)/2));
end
app.close(); L('done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
