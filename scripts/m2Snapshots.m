%M2SNAPSHOTS  Milestone-2 snapshots: one PNG per modulation and per target preset.
%   Builds the app hidden, drives it through the public API, saves to out/figs/m2_*.png.
root = fileparts(fileparts(mfilename('fullpath')));
run(fullfile(root, 'setupPaths.m'));
outDir = fullfile(root, 'out', 'figs');
app = MatchedFilterExplorer('Visible', 'off');
T = app.getCache().der.T_s;

% --- each modulation, single target, cursor partway into the echo (1/3 T before alignment)
mods = {'Rect', 'LFM', 'NLFM'};
for k = 1:numel(mods)
    app.setParam('modulation', mods{k});
    t1 = app.getCache().sim.scene.tgt(1).delayWrapped_s;
    app.setLag(t1 - T/3);
    app.snapshot(fullfile(outDir, sprintf('m2_mod_%s_partial.png', mods{k})));
    app.setLag(t1);
    app.snapshot(fullfile(outDir, sprintf('m2_mod_%s_aligned.png', mods{k})));
end

% --- each target preset with LFM, cursor on the first target
app.setParam('modulation', 'LFM');
names = core.targetPresetNames();
for k = 1:numel(names)
    app.setParam('eclipseOn', false);
    app.applyTargetPreset(names{k});
    tag = regexprep(lower(names{k}), '[^a-z0-9]+', '_');
    app.snapshot(fullfile(outDir, sprintf('m2_preset_%s.png', tag)));
end

% --- views: correlation form, range axis, Re{y}
app.setParam('eclipseOn', false);
app.applyTargetPreset('Single target');
app.setParams(struct('view', 'correlation', 'axisUnit', 'range', 'outComp', 'Re'));
t1 = app.getCache().sim.scene.tgt(1).delayWrapped_s;
app.setLag(t1 - T/3);
app.snapshot(fullfile(outDir, 'm2_view_correlation_range_Re.png'));
app.close();
fprintf('Saved m2 snapshots to %s\n', outDir);
