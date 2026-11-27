% m7TimeCheck  New time convention (t = 0 at transmit start, R = c t/2); log -> out/m7.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'm7.txt'); if isfile(logf), delete(logf); end
figDir = fullfile(root, 'out', 'figs');
app = MatchedFilterExplorer('Visible', 'off');
c = 299792458; d = app.getCache().der; tg = app.getCache().sim.scene.tgt(1);
lg(logf, sprintf('zoom %g, T %.2f us, target t_k %.2f us, R %.3f km', app.P.zoom, d.T_s*1e6, tg.delayWrapped_s*1e6, c*tg.delayWrapped_s/2e3));
app.setTime(-Inf); lg(logf, sprintf('slider min t = %.2f us (expect 0)', app.time()*1e6));
app.setTime(0); app.snapshot(fullfile(figDir, 'm8_t0.png')); lg(logf, 'snap t=0');
app.setTime(tg.delayWrapped_s);
y = app.getCache().sim.y; [~, ipk] = max(abs(y));
lg(logf, sprintf('output peak index time %.2f us vs t_k %.2f us', (ipk-1)*d.dt_s*1e6, tg.delayWrapped_s*1e6));
app.snapshot(fullfile(figDir, 'm8_at_peak.png')); lg(logf, 'snap peak');
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
