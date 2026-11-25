% m1ArrayRender  Milestone-1 render check for the Array Pattern Explorer.
%   Draws the same array three ways and saves PNGs to out/figs:
%     m1_ours_vs_toolbox.png  our core + ui.PatternSurface3D next to the
%                             toolbox's pattern() for an identical case
%     m1_gallery.png          a few teaching cases in the same style
here = fileparts(mfilename('fullpath'));
root = fullfile(here, '..');
addpath(root);
figDir = fullfile(root, 'out', 'figs');
c = physconst('LightSpeed');

% --- identical case: 8x8 lambda/2, cos^2 elements, steered -30 az ---------
p = core.array.defaultParams();
p.cosPowAz = 2; p.cosPowEl = 2; p.steerAz_deg = -30;
r = core.array.simulate(p);

f = figure('Visible', 'off', 'Position', [50 50 1500 600], 'Color', 'w');
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax1 = nexttile(t);
h = ui.PatternSurface3D(ax1);
h.update(r.az, r.el, r.D_dbi, p.dynRange_db);
title(ax1, {'Array Pattern Explorer (our core + renderer)', ...
    sprintf('%g MHz steered at %g Az, %g El', p.fc_hz/1e6, p.steerAz_deg, p.steerEl_deg)});
ax2 = nexttile(t);
el = phased.CosineAntennaElement('CosinePower', [2 2]);
arr = phased.URA('Size', [8 8], 'ElementSpacing', [0.5 0.5]*r.der.lambda_m, 'Element', el, 'ArrayNormal', 'x');
axes(ax2); %#ok<LAXES>
pattern(arr, p.fc_hz, -180:180, -90:90, 'Type', 'directivity', 'Weights', conj(r.w), 'PropagationSpeed', c);
title(ax2, {'Phased Array System Toolbox pattern()', 'same array and weights'});
exportgraphics(f, fullfile(figDir, 'm1_ours_vs_toolbox.png'), 'Resolution', 100);
close(f);

% --- gallery ---------------------------------------------------------------
cases = {
    struct('steerAz_deg', -54, 'cosPowAz', 1.5, 'cosPowEl', 1.5), '8x8, steered [-54 0]'
    struct('nRows', 6, 'nCols', 6, 'colTaper', 'Taylor', 'rowTaper', 'Taylor', 'element', 'Isotropic'), '6x6 Taylor 30 dB, isotropic (front and back beams)'
    struct('nRows', 8, 'nCols', 8, 'dy_lam', 0.9, 'steerAz_deg', 30), '8x8, 0.9\lambda columns, steered 30 Az: grating lobe'
    struct('lattice', 'Triangular', 'nRows', 10, 'nCols', 10, 'dz_lam', 0.433, 'shape', 'Circular aperture', ...
           'colTaper', 'Hamming', 'rowTaper', 'Hamming', 'steerAz_deg', 25, 'steerEl_deg', 20), 'Circular aperture, triangular lattice, Hamming, [25 20]'};
f = figure('Visible', 'off', 'Position', [50 50 1500 1100], 'Color', 'w');
t = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for k = 1:size(cases, 1)
    q = core.array.defaultParams();
    fn = fieldnames(cases{k,1});
    for j = 1:numel(fn), q.(fn{j}) = cases{k,1}.(fn{j}); end
    rr = core.array.simulate(q);
    ax = nexttile(t);
    hh = ui.PatternSurface3D(ax);
    hh.update(rr.az, rr.el, rr.D_dbi, q.dynRange_db);
    title(ax, {cases{k,2}, sprintf('peak %.1f dBi at [%.1f %.1f]', rr.peak.D_dbi, rr.peak.az, rr.peak.el)}, 'FontWeight', 'normal');
end
exportgraphics(f, fullfile(figDir, 'm1_gallery.png'), 'Resolution', 90);
close(f);
fprintf('done\n');
