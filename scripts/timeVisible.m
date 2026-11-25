% timeVisible  Steering update rate in the visible window -> out/timevis.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'timevis.txt'); if isfile(logf), delete(logf); end
app = ArrayPatternExplorer(); drawnow; lg(logf, 'built');
modes = {'full grid', false; 'drag grid', true};
for m = 1:2
    app.setDragging(modes{m,2});
    t = tic; n = 0;
    for a = -40:5:40, app.setParam('steerAz_deg', a); drawnow; n = n + 1; end
    lg(logf, sprintf('8x8 %s: %.0f ms/update', modes{m,1}, 1e3*toc(t)/n));
end
app.setDragging(false);
app.applyPreset('Uniform 16x16'); drawnow;
t = tic; n = 0;
for a = 0:5:40, app.setParam('steerAz_deg', a); drawnow; n = n + 1; end
lg(logf, sprintf('16x16 full grid: %.0f ms/update', 1e3*toc(t)/n));
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
