% profDrag  Render breakdown in drag mode (visible) -> out/profdrag.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'profdrag.txt'); if isfile(logf), delete(logf); end
app = ArrayPatternExplorer(); drawnow; app.setDragging(true); app.setParam('steerAz_deg', 1); drawnow;
r = app.result(); H = app.H; n = 8;
t = tic; for k = 1:n, drawnow; end; lg(logf, sprintf('idle drawnow   %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, app.Surf3D.update(r.az, r.el, r.D_dbi + 0.05*k, 50); drawnow; end; lg(logf, sprintf('surf only      %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, app.Surf3D.update(r.az, r.el, r.D_dbi, 50); H.ax3.CLim = H.ax3.CLim + 0.01; drawnow; end; lg(logf, sprintf('surf+clim      %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, set(H.cutAz.tot, 'YData', r.cut.az.tot_db + 0.05*k); set(H.cutAz.af, 'YData', r.cut.az.af_db + 0.05*k); drawnow; end; lg(logf, sprintf('cut lines      %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, set(H.geoSc, 'CData', rand(64,1)); drawnow; end; lg(logf, sprintf('geometry       %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, H.ax3.Title.String = {'3D Directivity Pattern', sprintf('steer %d', k)}; drawnow; end; lg(logf, sprintf('3D title       %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, app.C.azSl.Value = k; app.C.azEd.Value = k; drawnow; end; lg(logf, sprintf('slider+edit    %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, p = app.P; p.steerAz_deg = k; core.array.simulate(p, r.cache); end; lg(logf, sprintf('compute (1 deg grid cache) %.0f ms', 1e3*toc(t)/n));
t = tic; for k = 1:n, app.setParam('steerAz_deg', k); drawnow; end; lg(logf, sprintf('full drag step %.0f ms', 1e3*toc(t)/n));
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
