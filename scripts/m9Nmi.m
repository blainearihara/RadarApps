% m9Nmi  nmi display check -> out/figs/m9_nmi.png
root = fullfile(fileparts(mfilename('fullpath')), '..');
app = MatchedFilterExplorer('Visible', 'off');
app.applyTargetPreset('Two targets, resolvable');
app.setParams(struct('distUnit', 'nmi', 'axisUnit', 'range', 'eclipseOn', true));
app.setTime(app.P.targets(1).delay_s);
app.snapshot(fullfile(root, 'out', 'figs', 'm9_nmi.png'));
app.showPlot('output'); 
app.close();
