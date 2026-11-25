%ENVCHECK  One-shot environment report for the MatlabApp project.
%   Run from the project root:
%     matlab -batch "run('scripts/envCheck.m')"
%   Prints: MATLAB/toolbox versions, which functions this project might use,
%   and whether a hidden uifigure can be built and exported in batch mode.

fprintf('==== MATLAB %s | %s | batch=%d desktop=%d\n', version, computer, ...
    batchStartupOptionUsed, usejava('desktop'));
ver

%% Functions we may rely on (2 = file, 5 = built-in, 8 = class)
fns = {'hamming','hann','blackman','kaiser','tukeywin','taylorwin','chebwin', ...
       'nextpow2','cumtrapz','exportgraphics','uifigure','uigridlayout','uiaxes', ...
       'uitable','uislider','uibuttongroup','matlab.unittest.TestCase', ...
       'phased.LinearFMWaveform','phased.PhaseCodedWaveform','phased.NonlinearFMWaveform', ...
       'chirp','awgn'};
fprintf('\n==== Function availability\n');
for k = 1:numel(fns)
    e = exist(fns{k}); %#ok<EXIST>
    if e == 0 && contains(fns{k}, '.')
        e = 8 * ~isempty(meta.class.fromName(fns{k}));   % packaged classes
    end
    w = which(fns{k});
    fprintf('%-32s exist=%d  %s\n', fns{k}, e, w);
end

%% Headless UI test: hidden uifigure -> uiaxes -> exportgraphics
fprintf('\n==== Headless uifigure test\n');
root = fileparts(fileparts(mfilename('fullpath')));
outDir = fullfile(root, 'out', 'figs');
if ~isfolder(outDir), mkdir(outDir); end
try
    t0 = tic;
    f  = uifigure('Visible','off','Position',[100 100 900 500]);
    g  = uigridlayout(f,[1 1]);
    ax = uiaxes(g);
    h  = plot(ax, (0:999)/40, sin(2*pi*(0:999)/100));
    xlabel(ax,'Time (\mus)'); ylabel(ax,'Amplitude'); title(ax,'envCheck');
    tBuild = toc(t0);
    % Timing of the update pattern the app will use: set YData + drawnow
    N = 50; t1 = tic;
    for k = 1:N
        h.YData = sin(2*pi*((0:999)+k)/100);
        drawnow limitrate
    end
    tUpd = toc(t1)/N;
    png = fullfile(outDir,'envCheck.png');
    exportapp(f, png);   % exportgraphics(ax,...) is blank for hidden uifigures; exportapp works
    d = dir(png);
    fprintf('uifigure hidden: OK  build=%.2fs  avg update=%.1f ms  PNG=%s (%d bytes)\n', ...
        tBuild, 1e3*tUpd, png, d.bytes);
    delete(f);
catch ME
    fprintf('uifigure hidden: FAILED -> %s\n  %s\n', ME.identifier, ME.message);
end
fprintf('\n==== envCheck done\n');
