% m3ScanDemo  Scan animation check + screenshots -> out/figs, log out/scan.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'scan.txt'); if isfile(logf), delete(logf); end
figDir = fullfile(root, 'out', 'figs');
app = ArrayPatternExplorer(); drawnow;
app.applyPreset('Grating lobes (1 lambda)'); app.steer(-60, 0);
app.showTab('uv'); drawnow;
app.C.scanSpeed.Value = 30; app.C.scanLim.Value = 60;
app.startScan(); t = tic;
pause(5);
n = size(app.Trail.beam, 1); el = toc(t);
lg(logf, sprintf('scan: %d frames in %.1f s = %.1f fps, steer now %.1f', n, el, n/el, app.P.steerAz_deg));
app.snapshot(fullfile(figDir, 'm3_scan_running.png'));
app.stopScan(); drawnow;
lg(logf, sprintf('stopped; %d visible lobes, strongest %s', nnz(app.result().gl.visible), ...
    mat2str(round(max([app.result().gl.rel_db; -Inf]), 1))));
app.steer(35, 0); app.showTab('az'); drawnow;
app.snapshot(fullfile(figDir, 'm3_gratinglobe_3d.png'));
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
