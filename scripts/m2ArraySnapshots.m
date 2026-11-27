% m2ArraySnapshots  Milestone-2 screenshots of the Array Pattern Explorer -> out/figs
here = fileparts(mfilename('fullpath'));
root = fullfile(here, '..');
addpath(root); setupPaths;
figDir = fullfile(root, 'out', 'figs');
app = ArrayPatternExplorer('Visible', 'off');
cleanup = onCleanup(@() app.close());
app.steer(-30, 10);
app.toggleElement(20); app.toggleElement(45);
app.snapshot(fullfile(figDir, 'm2_app_default.png'));

app.applyPreset('Grating lobes (1 lambda)');
app.showTab('uv');
app.snapshot(fullfile(figDir, 'm2_app_gratinglobes_uv.png'));

app.applyPreset('Subarray quantization lobes');
app.setParam('geoColor', 'Phase');
app.showTab('geometry');
app.snapshot(fullfile(figDir, 'm2_app_subarray_phase.png'));

app.applyPreset('Taylor 16x16 (30 dB)');
app.setParam('element', 'Sinc');
app.showTab('element'); app.showTab('el');
app.snapshot(fullfile(figDir, 'm2_app_taylor_element.png'));
fid = fopen(fullfile(root, 'out', 'm2snap_done.txt'), 'w'); fprintf(fid, 'ok'); fclose(fid);
