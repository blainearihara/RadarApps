% m6MfeCheck  Matched-Filter Explorer: dB switch + pulse tabs; log -> out/m6.txt, PNGs -> out/figs
root = fullfile(fileparts(mfilename('fullpath')), '..');
logf = fullfile(root, 'out', 'm6.txt'); if isfile(logf), delete(logf); end
app = MatchedFilterExplorer('Visible', 'off');
lg(logf, sprintf('built: outComp %s outDb %d', app.P.outComp, app.P.outDb));
app.setParam('outComp', 'Re'); app.setOutputScale('dB');
B = @(t) findall(app.Figure, 'Type', 'uistatebutton', 'Text', t);
lg(logf, sprintf('dB from Re: outComp %s outDb %d, buttons lin %d db %d', app.P.outComp, app.P.outDb, ...
    B('Linear').Value, B('dB').Value));
app.snapshot(fullfile(root, 'out', 'figs', 'm6_output_db.png')); lg(logf, 'snap 1');
app.setOutputScale('linear');
lg(logf, sprintf('linear: outDb %d, buttons lin %d db %d', app.P.outDb, B('Linear').Value, B('dB').Value));
app.showPlot('finst'); app.snapshot(fullfile(root, 'out', 'figs', 'm6_finst_tab.png')); lg(logf, 'snap 2');
app.showPlot('spectrum'); app.setParam('passband', true);
lg(logf, sprintf('passband: dB enable %s', string(B('dB').Enable)));
app.close(); lg(logf, 'done');
function lg(f, s)
fid = fopen(f, 'a'); fprintf(fid, '%s %s\n', char(datetime('now','Format','HH:mm:ss')), s); fclose(fid);
end
