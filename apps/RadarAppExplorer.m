classdef RadarAppExplorer < ui.SignalChainAppBase
    %RADARAPPEXPLORER  The whole chain on one CPI: motion model -> IQ datacube (targets, ground
    %   clutter, noise) -> pulse compression -> Doppler filtering -> beamforming.
    %
    %   app = RadarAppExplorer();                 % open the window
    %   app = RadarAppExplorer('Visible','off');  % headless (tests, scripts)
    %
    %   Branched 2026-12-07 from DopplerFilterExplorer (App 4). An ownship and targets move in
    %   East-North-Up (states set at t = 0). The scene-time slider moves them to t0, where one CPI
    %   starts. Pulse by pulse across the CPI the motion model gives each target's range, range
    %   rate and angle, which build the baseband IQ datacube [range sample x pulse x channel];
    %   constant-gamma ground clutter (core.scene.clutterCube) is added. Pulse compression,
    %   Doppler filtering and beamforming can each be switched off. Beamformers (Signal
    %   processing panel, or the toggle above the map): conventional, MVDR, multi-bin post-Doppler
    %   STAP, JDL STAP, all on the same cached Doppler-filtered cube. The map shows the output beam
    %   nearest the selected target; the Angle cut tab shows the beamformer's response across
    %   steering angle at the target's cell and the adapted pattern of its beam.
    %   Caching: the clutter cube is reused while its inputs are unchanged (target edits, and t0 at
    %   constant ownship altitude and velocity, keep it), each method's output while the cube and
    %   its settings are unchanged. Slider drags that need clutter or STAP (~1 s) update on release.
    %
    %   Layout (ui.SignalChainAppBase)
    %     top      scene time t0, main figures (Scene | Array | Pulse | RDM), combine over
    %              channels (max / mean), plot dimension (2D / 3D), plot scale (dB / linear),
    %              distance unit (km / nmi), white Gaussian noise on / off, update time
    %     left     Simulation | Antenna | Waveform | Signal processing | Kinematics (sub-panels:
    %              Ownship, Target 1, Target 2, ...); panels do not switch the figures
    %     main     one view at a time, full width: scene = scenario (3-D ENU) | rdm = range-rate x
    %              range map (0 dB = median noise cell) | pulse = single PRI, single CPI tabs |
    %              antenna = tabs Array geometry | Element pattern | Sine space (u-v) | Array
    %              pattern, beside the gains along azimuth
    %     bottom   tabs: range cut | Doppler cut | angle cut (beamformer at the target's cell)
    %   Axis limits are held while sliders move (they only grow); app.rescalePlots() fits them again.
    %
    %   Public API (besides setParam / setParams / snapshot / close):
    %     app.setTarget(k, name, value)   one field of target k (core.scene.targetSchema), or
    %                                     'posE_m' / 'posN_m' / 'posU_m' (ENU at t = 0, linked)
    %     app.addTarget()                 a copy of the selected target, 5 km beyond it
    %     app.removeTarget(k)             app.selectTarget(k)
    %     app.showFigures(v)              'scene' | 'antenna' | 'waveform' | 'rdm' | 'math'
    %     app.showTab(name)               'range' | 'doppler' | 'angle' | 'geometry' | 'element' | 'uv' | 'array' | 'beam'
    %     a = app.angleCut()              the angle cut last drawn (az, scan, pattern, cell, beam)
    %     app.randomizeRcs(k)  app.newNoise()   app.randomizeFailures()   app.rescalePlots()
%     app.alignVelocity(k)            velocity onto the heading (k = 0 ownship, k >= 1 target k)
    %     r = app.result()                the cached stages (cfg, truth, X, Y, Z, P, meas, ...)
    %     ms = app.timeParamUpdates(name, values)   ms per update including rendering

    properties (SetAccess = private)
        Sel = 1                 % selected target (0 = none): cuts and highlights follow it
        Nat = struct()          % natural scene box (recomputed when the kinematics change)
        LegN = -1               % number of targets in the scene legend
        Timing = struct('total', 0)
        Stale = struct('waveform', true, 'antenna', true, 'math', true, 'angle', true)
        MapMode = ''            % '2D' or '3D' as currently drawn
        LastLook = ''           % plot dimension + scale + unit the figures were last drawn with
        TgtSub = struct('btn', {}, 'grid', {}, 'parent', {}, 'row', {}, 'title', {}, 'tag', {})
        RoTgt = {}              % read-out label of each target sub-panel
        BfSub = struct()        % beamformer parameter sub-panels (shown for the selected method)
    end

    properties (Constant, Access = private)
        colOwn = [0.85 0.33 0.10]
        colTgt = [0.00 0.45 0.74; 0.47 0.67 0.19; 0.49 0.18 0.56; 0.30 0.75 0.93; ...
                  0.64 0.08 0.18; 0.93 0.69 0.13; 0.40 0.40 0.40; 0.55 0.35 0.15]
        maxT = 8
        tSpan = 30              % s, end of the scene-time slider
        posNames = {'posE_m', 'posN_m', 'posU_m'}
    end

    methods
        function app = RadarAppExplorer(varargin)
            vis = 'on';
            for k = 1:2:numel(varargin)
                if strcmpi(varargin{k}, 'Visible'), vis = varargin{k+1}; end
            end
            app.Headless = strcmpi(vis, 'off');
            app.P = core.radar.defaultParams();
            app.buildUI(vis);
            app.applyParams(app.P, {'all'});
        end

        function setTarget(app, k, name, value)
            T = app.P.targets;
            if k < 1 || k > numel(T), error('doppler:badParam', 'No target %d', k); end
            app.Sel = k;
            i = find(strcmp(name, RadarAppExplorer.posNames));
            if ~isempty(i)
                % ENU position at t = 0 -> range, azimuth offset, elevation (the stored placement)
                pos = app.Cache.cfg.tgt(k).pos0;  pos(i) = value;
                [T(k).range_m, T(k).az_deg, T(k).el_deg] = core.scene.relativeRae(app.Cache.cfg, pos);
            else
                T(k).(name) = value;
            end
            app.setParams(struct('targets', T));
        end

        function addTarget(app)
            T = app.P.targets;
            if numel(T) >= RadarAppExplorer.maxT, return, end
            if isempty(T)
                t = core.scene.makeTarget();
            else
                t = T(max(app.Sel, 1));                    % same kinematics and angles, 5 km beyond
                t.range_m = t.range_m + 5e3;
            end
            app.Sel = numel(T) + 1;
            app.setParams(struct('targets', [T; t]));
        end

        function removeTarget(app, k)
            T = app.P.targets;
            if nargin < 2, k = app.Sel; end
            if isempty(T) || k < 1 || k > numel(T), return, end
            T(k) = [];
            app.Sel = min(app.Sel, numel(T));
            app.setParams(struct('targets', T));
        end

        function selectTarget(app, k)
            app.Sel = min(max(round(k), 1), numel(app.P.targets));
            app.updateMap(app.Cache.cfg);                 % the map follows the target's beam
            app.redraw(4);
        end

        function a = angleCut(app)
            if ~isfield(app.Cache, 'ang') || app.Stale.angle, app.drawAngleCut(); end
            a = app.Cache.ang;
        end

        function showFigures(app, v)
            app.showView(v);
        end

        function showTab(app, name)
            switch lower(name)
                case 'range',    app.L.bottom.SelectedTab = app.H.tabRange;
                case 'doppler',  app.L.bottom.SelectedTab = app.H.tabDop;
                case 'angle',    app.L.bottom.SelectedTab = app.H.tabAng;  app.drawAngleCut();
                case 'geometry', app.H.antTabs.SelectedTab = app.H.tabGeo;
                case 'element',  app.H.antTabs.SelectedTab = app.H.tabElem;
                case 'uv',       app.H.antTabs.SelectedTab = app.H.tabUV;
                case 'array',    app.H.antTabs.SelectedTab = app.H.tabArr;
                case 'beam',     app.H.antTabs.SelectedTab = app.H.tabBeam;
                otherwise, error('doppler:badParam', 'Unknown tab "%s"', name);
            end
        end

        function randomizeRcs(app, k)
            % New RCS draw for target k (default: the selected target); others keep theirs.
            if nargin < 2, k = app.Sel; end
            if k < 1 || k > numel(app.P.targets), return, end
            app.setTarget(k, 'rcsSeed', randi(1e6));
        end

        function newNoise(app)
            app.setParam('seed', mod(app.P.seed, 1e6) + 1);
        end

        function alignVelocity(app, k)
            % Turn the velocity onto the heading (the heading has priority), keeping the speed.
            % k = 0: the ownship; k >= 1: target k.
            c = app.Cache.cfg;
            if k == 0
                v = norm(c.own.vel0) * c.own.hdg0;
                app.setParams(struct('ownVE_mps', v(1), 'ownVN_mps', v(2), 'ownVU_mps', v(3)));
            else
                T = app.P.targets;
                v = norm(c.tgt(k).vel0) * c.tgt(k).hdg0;
                [T(k).vE_mps, T(k).vN_mps, T(k).vU_mps] = deal(v(1), v(2), v(3));
                app.Sel = k;
                app.setParams(struct('targets', T));
            end
        end

        function randomizeFailures(app)
            app.setParam('failSeed', randi(1e6));
        end

        function rescalePlots(app)
            % Fit every plot to its current data again (the held limits restart from here).
            app.releaseHeld();
            if isfield(app.Nat, 'mapLim'), app.Nat = rmfield(app.Nat, 'mapLim'); end
            app.Stale.waveform = true;  app.Stale.antenna = true;
            app.drawScene();
            app.redraw(4);
        end

        function nr = noiseFloor(app)
            % Display reference (linear). Beamforming on: 1, the unit noise power every method
            % keeps (STAP AMF noise sits a little above it: range-correlated training cells).
            % Beamforming off: the median noise cell of the channel-combined map, so
            % the map and cuts show the noise floor at 0 dB (Blaine 2026-12-05). With noise: the
            % median over the range samples outside the eclipse. Without noise: the median the
            % unit-power noise would have for this view (max of N_c, mean of N_c, one channel).
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  Nc = cfg.ant.numChan;
            if cfg.bf.on
                nr = 1;            % beamformed maps are noise-normalized: unit noise power = 0 dB
                return
            end
            if cfg.sim.noiseOn
                rows = (1:w.N_PRI).' > w.N_T * cfg.sim.eclipseOn;
                nr = median(c.P(rows, :), 'all');
            else
                switch cfg.sp.chanView
                    case 'max',  nr = -log(1 - 0.5^(1/Nc));            % median of the max of N_c Exp(1)
                    case 'mean', nr = gammaincinv(0.5, Nc) / Nc;      % median of the mean of N_c Exp(1)
                    otherwise,   nr = log(2);                         % median of one Exp(1)
                end
            end
            nr = max(nr, realmin);
        end

        function r = result(app)
            r = app.Cache;
        end

        function ms = timeParamUpdates(app, name, values)
            drawnow;
            t = tic;
            if ~iscell(values), values = num2cell(values); end
            for k = 1:numel(values)
                app.setParam(name, values{k});
                drawnow;
            end
            ms = 1e3 * toc(t) / numel(values);
        end
    end

    % ====================================================================== recompute
    methods (Access = protected)
        function applyParams(app, newP, changed)
            try
                cfg = core.radar.config(newP);
            catch ME
                app.Shown = struct();          % put every control back at the accepted value
                app.syncControls();
                app.reportError(ME);
                return
            end
            level = app.levelOf(changed, newP);
            c = app.Cache;
            tAll = tic;  tm = struct('cube', 0, 'clutter', 0, 'pc', 0, 'df', 0, 'bf', 0, 'map', 0);
            if level <= 1
                t = tic;
                c.sc = core.scene.trajectory(cfg);
                [c.Xt, c.gen] = core.scene.dataCube(cfg, c.sc);     % targets + noise
                c.truth = core.scene.truth(cfg, c.sc, c.gen);
                tm.cube = 1e3 * toc(t);
                key = app.clutterKey(cfg, c.sc);                     % clutter: only when its inputs change
                if ~isfield(c, 'clutKey') || ~isequal(c.clutKey, key)
                    t = tic;
                    [c.C, c.ct] = core.radar.clutter(cfg, c.sc);
                    c.clutKey = key;
                    tm.clutter = 1e3 * toc(t);
                end
                c.X = c.Xt + c.C;
            end
            if level <= 2
                t = tic;
                if cfg.sp.pcOn, c.Y = core.doppler.pulseCompress(c.X, cfg.wave.wf.s_ref); else, c.Y = c.X; end
                tm.pc = 1e3 * toc(t);
            end
            if level <= 3
                t = tic;
                if cfg.sp.dfOn, c.Z = core.doppler.dopplerFilter(c.Y, cfg.sp.w, cfg.sp.nfft); else, c.Z = c.Y; end
                tm.df = 1e3 * toc(t);
                if isfield(c, 'zVer'), c.zVer = c.zVer + 1; else, c.zVer = 1; end
                c.bfc = struct();                                     % every method's output is stale
            end
            c.cfg = cfg;
            app.Cache = c;
            app.P = cfg.p;
            K = numel(app.P.targets);
            app.Sel = min(max(app.Sel, double(K > 0)), K);
            [tm.bf, tm.map] = app.updateMap(cfg);
            if ~strcmp(app.DistName, app.P.distUnit), app.setDistUnit(app.P.distUnit); end
            tm.compute = 1e3 * toc(tAll);
            app.refreshEnable();
            app.syncControls();
            t = tic;
            app.redraw(level);
            tm.draw = 1e3 * toc(t);
            tm.total = tm.compute + tm.draw;
            tm.level = level;
            app.Timing = tm;
            app.drawStatus();
        end

        function [msBf, msMap] = updateMap(app, cfg)
            % Beamform (or combine channels) and measure. Each method's output is cached under a
            % key of the cube version and its own settings, so switching methods on the same cube
            % reuses what was computed; JDL adds only the beams it lacks (core.beam.process).
            c = app.Cache;  t = tic;
            prev = [];
            if cfg.bf.on
                m = cfg.bf.method;  key = app.methodKey(cfg);
                if isfield(c.bfc, m) && isequal(c.bfc.(m).key, key), prev = c.bfc.(m).out; end
            end
            tb = 0;  if ~isempty(prev), tb = prev.time_s; end
            [c.P, c.bfOut, c.beam, c.meas] = core.radar.mapAndMeasure(cfg, c.Z, c.truth, app.Sel, prev);
            if cfg.bf.on
                c.bfc.(m) = struct('key', {key}, 'out', c.bfOut);   % {key}: one struct, not one per cell
                msBf = 1e3 * (c.bfOut.time_s - tb);                  % this update's share
            else
                msBf = 0;
            end
            app.Cache = c;
            app.Stale.angle = true;
            msMap = 1e3 * toc(t) - msBf;
        end

        function key = methodKey(app, cfg)
            % Cache key of a beamformer's output: the cube version and the settings it reads.
            p = cfg.p;
            switch cfg.bf.method
                case 'conventional', q = {};
                case 'mvdr',         q = {p.mvdrLoad};
                case 'multibin',     q = {p.mbBanks, p.mbCutCells, p.mbGuardCells, p.mbTrainCells, p.mbDiagLoad};
                case 'jdl',          q = {p.jdlAngBins, p.jdlDopBins, p.jdlTrainCells, p.jdlGuardCells, p.jdlDiagLoad};
            end
            key = [{app.Cache.zVer, p.numBeams, p.bfTaper}, q];
        end

        function key = clutterKey(~, cfg, sc)
            % What the clutter cube depends on: waveform, antenna, clutter settings, seed, and the
            % ownship's altitude, velocity and attitude at the CPI start (not its horizontal
            % position: the ground is uniform, so moving t0 at constant altitude and velocity
            % keeps the clutter).
            p = cfg.p;  S = core.radar.paramSchema();
            n = {S(ismember({S.group}, {'carrier', 'waveform', 'antenna'})).name};
            n = [n, {'clutterOn', 'clutterGamma_db', 'flatEarth', 'seed', 'eclipseOn', 'pcTaper', 'pcTaperPlacement'}];
            key = {cellfun(@(f) p.(f), n, 'UniformOutput', false), sc.own.pos_m(1, 3), sc.own.vel_mps(1, :), ...
                sc.own.heading_deg(1), sc.own.pitch_deg(1)};
        end

        function level = levelOf(app, changed, newP)
            % 1 = everything (scene, cube; clutter only if its inputs changed), 2 = from pulse
            % compression, 3 = from Doppler filtering, 4 = beamforming (cached per method), map
            % and display.
            if ~isfield(app.Cache, 'X') || any(strcmp(changed, 'all')), level = 1; return, end
            level = 4;
            for k = 1:numel(changed)
                switch changed{k}
                    case {'chanView', 'chanSel', 'distUnit', 'plotDim', 'plotScale', 'patternStep_deg', 'mapFold', ...
                            'rMin_m', 'rMax_m', 'rdotMin_mps', 'rdotMax_mps', 'patOverlay', 'patAlpha', 'cutFold', ...
                            'bfOn', 'bfMethod', 'numBeams', 'bfTaper', 'mvdrLoad', 'bfStat', 'angSpan', ...
                            'mbBanks', 'mbCutCells', 'mbGuardCells', 'mbTrainCells', 'mbDiagLoad', ...
                            'jdlAngBins', 'jdlDopBins', 'jdlTrainCells', 'jdlGuardCells', 'jdlDiagLoad'}, lv = 4;
                    case {'dfOn', 'dfTaper', 'dopFftStep'}, lv = 3;
                    case 'pcOn', lv = 2;                  % the transmitted pulse does not change
                    case 'pcTaper'
                        if strcmp(newP.pcTaperPlacement, 'rx') && strcmp(app.P.pcTaperPlacement, 'rx')
                            lv = 2;               % the transmitted pulse is unchanged
                        else
                            lv = 1;
                        end
                    otherwise, lv = 1;
                end
                level = min(level, lv);
            end
        end

        function updateLag(~)
        end

        function lag = clampLag(~, lag)
        end

        function S = schemaRows(~, isTarget)
            if isTarget, S = core.scene.targetSchema(); else, S = core.radar.paramSchema(); end
        end

        function onControl(app, key, v, dragging)
            if dragging && app.isHeavy(key)                            % clutter or STAP: on release
                ui.SignalChainAppBase.sset(app.C.status, 'Text', ...
                    'Release the slider to update (this change recomputes clutter or STAP, about 1 s)');
                return
            end
            if isfield(app.Spec, key) && app.Spec.(key).target > 0      % target k's field
                app.setTarget(app.Spec.(key).target, app.Spec.(key).name, v);
                return
            end
            if strcmp(key, 'lambda'), app.setParam('fc_hz', 299792458 / v); else, app.setParam(key, v); end
        end

        function h = isHeavy(app, key)
            % A change that recomputes the clutter cube or a STAP map (~1 s each) while dragging.
            p = app.P;
            stap = p.bfOn && p.dfOn && any(strcmp(p.bfMethod, {'multibin', 'jdl'}));
            if isfield(app.Spec, key) && app.Spec.(key).target > 0, h = stap; return, end
            S = core.radar.paramSchema();
            clut = setdiff({S(ismember({S.group}, {'carrier', 'waveform', 'antenna', 'ownship'})).name}, ...
                {'ownE_m', 'ownN_m'});                              % the ground is uniform: no new clutter
            if p.clutterOn && (any(strcmp(key, clut)) || any(strcmp(key, {'clutterGamma_db', 'lambda'})))
                h = true;  return
            end
            beamKeys = {'numBeams', 'mbBanks', 'mbCutCells', 'mbGuardCells', 'mbTrainCells', 'mbDiagLoad', ...
                'jdlAngBins', 'jdlDopBins', 'jdlTrainCells', 'jdlGuardCells', 'jdlDiagLoad'};
            h = stap && (app.levelOf({key}, p) <= 3 || any(strcmp(key, beamKeys)));
        end

        function v = derivedValue(app, key)
            tok = regexp(key, '^t(\d+)_(.*)$', 'tokens', 'once');
            v = app.Cache.cfg.tgt(str2double(tok{1})).pos0(strcmp(tok{2}, RadarAppExplorer.posNames));
        end

        function onSubOpened(app, tag)
            if isnumeric(tag), app.selectTarget(tag); end
        end

        function onViewShown(app, name)
            RadarAppExplorer.selectToggle(app.C.figGroup, name);
            if isfield(app.Cache, 'cfg') && isfield(app.Stale, name) && app.Stale.(name)
                app.drawView(name);
            end
        end

        function refreshEnable(app)
            p = app.P;
            nl = strcmp(p.modulation, 'NLFM');  pcode = strcmp(p.modulation, 'PhaseCode');
            app.setEnable({'nlfm_a', 'nlfm_g'}, nl);
            app.setEnable({'chirpDir'}, any(strcmp(p.modulation, {'LFM', 'NLFM'})));
            app.setEnable({'code', 'codeLen'}, pcode);
            app.setEnable({'duty'}, ~pcode);
            app.setEnable({'pcTaper', 'pcTaperPlacement'}, p.pcOn);
            app.setEnable({'dfTaper', 'dopFftStep'}, p.dfOn);
            stap = any(strcmp(p.bfMethod, {'multibin', 'jdl'}));
            app.setEnable({'bfMethod', 'numBeams'}, p.bfOn);
            app.setEnable({'bfStat'}, p.bfOn && stap);
            app.setEnable({'clutterGamma_db', 'flatEarth'}, p.clutterOn);
            sh = {p.bfOn && ~stap, p.bfOn && strcmp(p.bfMethod, 'multibin'), p.bfOn && strcmp(p.bfMethod, 'jdl')};
            subs = {app.BfSub.fixed, app.BfSub.mb, app.BfSub.jdl};
            for i = 1:3                                  % only the method's own settings; opened when shown
                app.setSubShown(subs{i}, sh{i}, strcmp(subs{i}.btn.Visible, 'off'));
            end
            app.setEnable({'mvdrLoad'}, strcmp(p.bfMethod, 'mvdr'));
            set(app.C.viewGroup.Children, 'Enable', ~p.bfOn);           % channel combining only without BF
            set(app.C.bfGroup.Children, 'Enable', p.bfOn);
            RadarAppExplorer.selectToggle(app.C.bfGroup, p.bfMethod);
            RadarAppExplorer.selectToggle(app.C.angGroup, p.angSpan);
            app.setEnable({'cosPowAz', 'cosPowEl'}, strcmp(p.elemPattern, 'Cosine'));
            app.setEnable({'sincBwAz_deg', 'sincBwEl_deg'}, strcmp(p.elemPattern, 'Sinc'));
            K = numel(p.targets);
            ui.SignalChainAppBase.sset(app.C.addBtn, 'Enable', K < RadarAppExplorer.maxT);
            app.ensureTargetPanels(K);
            RadarAppExplorer.selectToggle(app.C.viewGroup, p.chanView);
            RadarAppExplorer.selectToggle(app.C.dimGroup, p.plotDim);
            RadarAppExplorer.selectToggle(app.C.scaleGroup, p.plotScale);
            RadarAppExplorer.selectToggle(app.C.distGroup, p.distUnit);
            RadarAppExplorer.selectToggle(app.C.foldGroup, p.mapFold);
            RadarAppExplorer.selectToggle(app.C.rcFold, p.cutFold);
            RadarAppExplorer.selectToggle(app.C.dcFold, p.cutFold);
            RadarAppExplorer.selectToggle(app.C.patGroup, p.patOverlay);
            ui.SignalChainAppBase.sset(app.C.patAlpha, 'Value', min(p.patAlpha, 0.5));
            if p.noiseOn, nz = 'on'; else, nz = 'off'; end
            ui.SignalChainAppBase.sset(app.C.newNoiseBtn, 'Enable', p.noiseOn);
            RadarAppExplorer.selectToggle(app.C.noiseGroup, nz);
            ui.SignalChainAppBase.sset(app.C.lambda, 'Value', 299792458 / p.fc_hz);
        end

        function ensureTargetPanels(app, K)
            % One collapsible sub-panel per target, built when the target first appears.
            for k = numel(app.TgtSub) + 1 : K
                app.buildTargetPanel(k);
            end
            for k = 1:numel(app.TgtSub)
                sub = app.TgtSub(k);
                wasShown = strcmp(sub.btn.Visible, 'on');
                app.setSubShown(sub, k <= K, ~wasShown || isequal(sub.parent.RowHeight{sub.row}, 'fit'));
            end
        end
    end

    % ====================================================================== drawing
    methods (Access = private)
        function redraw(app, level)
            look = [app.P.plotDim app.P.plotScale app.P.distUnit sprintf('%d', app.P.noiseOn) app.P.patOverlay];
            changedLook = ~strcmp(look, app.LastLook);
            if changedLook
                app.releaseHeld();
                if isfield(app.Nat, 'mapLim'), app.Nat = rmfield(app.Nat, 'mapLim'); end
            end
            patNew = strcmp(app.P.patOverlay, 'on') && (~isfield(app.Nat, 'patKey') || ...
                ~isequal(app.Nat.patKey, [app.Sel, app.P.patternStep_deg]));   % follows the selected target
            if level <= 1 || changedLook || patNew, app.drawScene(); end
            ui.SignalChainAppBase.sset(app.H.pat, 'FaceAlpha', app.P.patAlpha);
            app.drawMap();
            app.drawCuts();
            app.drawReadouts();
            if level <= 3 || changedLook || ~isfield(app.Nat, 'wSel') || app.Nat.wSel ~= app.Sel
                app.Stale.waveform = true;                            % pulse, tapers, CPI view
            end
            if level <= 1 || changedLook || ~isfield(app.Cache, 'patStep') || app.Cache.patStep ~= app.P.patternStep_deg
                app.Stale.antenna = true;
            end
            app.LastLook = look;
            app.Stale.math = true;                                  % cheap: redrawn when shown
            if isfield(app.Stale, app.ActiveView) && app.Stale.(app.ActiveView)
                app.drawView(app.ActiveView);
            end
        end

        function drawView(app, name)
            switch name
                case 'waveform', app.drawWaveform();
                case 'antenna',  app.drawAntenna();
                case 'math',     app.drawMath();
            end
            app.Stale.(name) = false;
        end

        function drawMath(app)
            % Math view (Blaine 2026-12-05): parameters, then each result as formula = numbers =
            % value, in LaTeX; left column range and Doppler, right column SNR and gains.
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  a = cfg.ant;
            du = app.DistU;  U = ['\ \mathrm{' app.DistName '}'];  C = 299792458;  lam = w.lambda_m;
            g = @(x) 10*log10(x);
            L = {'h', 'Parameters'
                 'm', sprintf('c = 2.998\\times10^{8}\\ \\mathrm{m/s},\\quad f_c = %.0f\\ \\mathrm{MHz},\\quad \\lambda = c/f_c = %.4f\\ \\mathrm{m}', w.fc_hz/1e6, lam)
                 'm', sprintf('PRF = %.2f\\ \\mathrm{Hz},\\quad PRI = 1/PRF = %.3f\\ \\mathrm{ms}', w.prf_hz, 1e3*w.pri_s)
                 'm', sprintf('N = %d\\ \\mathrm{pulses},\\quad CPI = N \\cdot PRI = %.1f\\ \\mathrm{ms}', w.N, 1e3*w.cpi_s)
                 'm', sprintf('T = %.1f\\ \\mu\\mathrm{s},\\quad B = %.2f\\ \\mathrm{MHz},\\quad f_s = %.2f\\ \\mathrm{MHz},\\quad N_T = f_s T = %d', 1e6*w.T_s, w.bw_hz/1e6, w.fs_hz/1e6, w.N_T)
                 'm', sprintf('N_{el} = %d,\\quad d = %.3f\\ \\mathrm{m} = %.2f\\lambda,\\quad N_{ch} = \\lceil %d/%d \\rceil = %d', a.numElem, a.d_m, a.d_m/lam, a.numElem, a.M, a.numChan)
                 'h', 'Range'
                 'm', sprintf('R_{unamb} = \\frac{c}{2\\,PRF} = \\frac{2.998\\times10^{8}}{2 \\times %.2f} = %.1f%s', w.prf_hz, w.Runamb_m/du, U)
                 'm', sprintf('\\Delta R = \\frac{c}{2B} = \\frac{2.998\\times10^{8}}{2 \\times %.3g\\times10^{6}} = %.1f\\ \\mathrm{m}', w.bw_hz/1e6, C/(2*w.bw_hz))
                 'm', sprintf('\\delta R_{bin} = \\frac{c}{2 f_s} = %.1f\\ \\mathrm{m},\\quad R_{eclipse} = \\frac{c\\,T}{2} = %.1f%s', w.rngBin_m, w.blank_m/du, U)
                 'h', 'Doppler'
                 'm', sprintf('f_d = -\\frac{2\\dot{R}}{\\lambda},\\quad \\pm\\frac{PRF}{2} = \\pm %.1f\\ \\mathrm{Hz} \\quad\\Rightarrow\\quad \\dot{R}_{unamb} = \\pm\\frac{\\lambda\\,PRF}{4} = \\pm %.1f\\ \\mathrm{m/s}', w.prf_hz/2, sp.rdotAmb_mps/2)
                 'm', sprintf('\\Delta f_d = \\frac{1}{CPI} = \\frac{PRF}{N} = %.2f\\ \\mathrm{Hz},\\quad \\Delta\\dot{R} = \\frac{\\lambda}{2\\,CPI} = %.2f\\ \\mathrm{m/s}', sp.dopRes_hz, sp.rdotRes_mps)
                 'm', sprintf('\\mathrm{blind\\ speed}\\ \\ v_b = \\frac{\\lambda\\,PRF}{2} = %.1f\\ \\mathrm{m/s},\\quad \\mathrm{FFT\\ bin} = \\frac{PRF}{N_{fft}} = %.2f\\ \\mathrm{Hz}', sp.rdotAmb_mps, w.prf_hz/sp.nfft)};
            k = app.Sel;
            if k >= 1 && k <= numel(c.truth)
                t = c.truth(k);  m = c.meas(k);  tg = cfg.tgt(k);
                kr = floor(t.R_c_m / w.Runamb_m);
                L = [L; {'h', sprintf('Target %d folds', k)
                    'm', sprintf('R = %.2f%s = %d \\times %.1f + %.2f%s', t.R_c_m/du, U, kr, w.Runamb_m/du, t.R_fold_m/du, U)
                    'm', sprintf('f_d = -\\frac{2 \\times (%.1f)}{%.4f} = %.1f\\ \\mathrm{Hz} = %d \\times %.2f %+.1f\\ \\mathrm{Hz} \\quad\\Rightarrow\\quad \\dot{R} = %+.1f\\ \\mathrm{m/s}', ...
                        t.Rdot_c_mps, lam, t.fd_c_hz, t.dopAmb, w.prf_hz, t.fd_fold_hz, t.Rdot_fold_mps)}];
                [Gt, Gr] = core.scene.arrayGains(cfg, t.az_c_deg, t.el_c_deg);
                Pt = max(nnz(a.alive), 1) * a.Pe_w;
                Ldb = a.NF_db + a.sysLoss_db + 2 * a.atm_dbpkm * t.R_c_m / 1e3;
                s1 = t.snrCh_c_db;                                % one channel, one pulse, with the Swerling draw
                Gpc = g(w.pcGain);  Gdf = g(sp.dfGain);
                bf = core.doppler.cpiSnr(cfg, t.R_c_m, t.az_c_deg, t.el_c_deg, tg.rcs_dbsm) + g(t.swFactor);
                ePre = m.expected_db - m.gainBf_db;                  % after DF, one channel
                Gbf = bf - ePre;
                Rgt = {'h', sprintf('SNR of Target %d (one channel, one pulse)', k)
                    'm', 'SNR_1 = \frac{P_t\,G_t\,G_r\,\lambda^2\,\sigma\,T}{(4\pi)^3\,k\,T_0\,R^4\,L}'
                    'm', sprintf('P_t = %.0f\\ \\mathrm{W},\\quad G_t = %.1f\\ \\mathrm{dBi},\\quad G_r = %.1f\\ \\mathrm{dBi}', Pt, g(Gt), g(Gr))
                    'm', sprintf('\\sigma = %.1f\\ \\mathrm{dBsm},\\quad R = %.1f%s,\\quad L = %.1f\\ \\mathrm{dB}', tg.rcs_dbsm, t.R_c_m/du, U, Ldb)
                    'm', sprintf('SNR_1 = %.2f\\ \\mathrm{dB}\\quad (\\mathrm{Swerling\\ %d\\ draw}\\ \\times %.2f)', s1, tg.swerling, t.swFactor)
                    'h', 'Processing gains'
                    'm', sprintf('G_{PC} = N_T\\,L_w = %d \\times %.3f = %.1f \\quad\\Rightarrow\\quad %.1f\\ \\mathrm{dB}\\quad (\\mathrm{vs\\ one\\ sample})', w.N_T, w.pcGain, w.N_T*w.pcGain, g(w.N_T*w.pcGain))
                    'm', sprintf('G_{DF} = \\frac{(\\sum w_n)^2}{\\sum w_n^2} = N\\,L_w = %d \\times %.3f = %.1f \\quad\\Rightarrow\\quad %.1f\\ \\mathrm{dB}', w.N, sp.dfGain/w.N, sp.dfGain, Gdf)
                    'm', sprintf('G_{BF} = \\frac{G_{t}}{G_{r}} \\approx N_{ch} = %d \\quad\\Rightarrow\\quad %.1f\\ \\mathrm{dB}\\quad (\\mathrm{here}\\ %.1f\\ \\mathrm{dB})', a.numChan, g(a.numChan), Gbf)
                    'h', 'SNR budget'
                    'm', sprintf('\\mathrm{per\\ sample:}\\ SNR_1 - 10\\log_{10} N_T = %.2f - %.2f = %.2f\\ \\mathrm{dB}', s1, g(w.N_T), s1 - g(w.N_T))
                    'm', sprintf('\\mathrm{after\\ PC:}\\ SNR_1 + 10\\log_{10} L_w = %.2f %+.2f = %.2f\\ \\mathrm{dB}', s1, Gpc, s1 + Gpc)
                    'm', sprintf('\\mathrm{after\\ DF:}\\ %.2f + %.2f = %.2f\\ \\mathrm{dB}\\quad (\\mathrm{one\\ channel})', s1 + Gpc, Gdf, ePre)
                    'm', sprintf('\\mathrm{after\\ BF:}\\ %.2f + %.2f = %.2f\\ \\mathrm{dB}\\quad (\\mathrm{all\\ channels,\\ one\\ CPI;\\ map\\ peak\\ %.2f\\ dB})', ePre, Gbf, bf, m.peak_db)
                    'h', 'Noise in the RDM (unit noise per channel)'
                    'm', sprintf('\\mathrm{mean\\ of}\\ %d:\\ %.1f\\ \\mathrm{dB},\\quad \\max\\ \\mathrm{of}\\ %d:\\ -\\ln(1-0.5^{1/N_{ch}}) \\Rightarrow %+.1f\\ \\mathrm{dB}\\quad (\\mathrm{medians})', ...
                        a.numChan, g(gammaincinv(0.5, a.numChan) / a.numChan), a.numChan, g(-log(1 - 0.5^(1/a.numChan))))};
            else
                Rgt = {'h', 'Add or select a target for its SNR budget'};
            end
            RadarAppExplorer.fillMath(app.H.math{1}, L);
            RadarAppExplorer.fillMath(app.H.math{2}, Rgt);
        end

        function drawScene(app)
            cfg = app.Cache.cfg;  H = app.H;  ax = H.scene;  du = app.DistU;
            t0 = cfg.sim.t0_s;  K = numel(cfg.tgt);
            objs = [{cfg.own}, num2cell(cfg.tgt(:).')];
            if ~isfield(app.Nat, 'sceneKey') || ~isequal(app.Nat.sceneKey, {cfg.own, cfg.tgt})
                app.Nat.sceneKey = {cfg.own, cfg.tgt};
                app.Nat.scene = RadarAppExplorer.sceneLimits(objs, RadarAppExplorer.tSpan);
            end
            lim = app.Nat.scene;                             % natural box over 0 ... 30 s (m)
            pb = app.drawPattern();                          % 0 dB SNR pattern (its x / y box joins)
            if ~isempty(pb), lim = [min(lim(:, 1), pb(:, 1)), max(lim(:, 2), pb(:, 2))]; end   % the whole shell
            lim = lim / du;
            arrow = 0.07 * max(diff(lim(1,:)), diff(lim(2,:)));
            app.holdLim(ax, 'scene', lim(1,:), lim(2,:), lim(3,:));
            xl = ax.XLim;  yl = ax.YLim;  zl = ax.ZLim;
            tt = unique([0:0.2:t0, t0]).';
            po = core.scene.propagate(cfg.own, t0) / du;
            for o = 1:1 + RadarAppExplorer.maxT
                on = o <= 1 + K;
                hs = [H.trk(o), H.cpi(o), H.mk(o), H.vel(o), H.hdg(o), H.drop(o)];
                if o > 1, hs = [hs, H.los(o)]; end %#ok<AGROW>
                set(hs, 'Visible', on);
                if ~on, continue, end
                obj = objs{o};  col = app.objColor(o);
                pos = core.scene.propagate(obj, tt) / du;
                [p1, v1] = core.scene.propagate(obj, t0);  p1 = p1 / du;
                cp = core.scene.propagate(obj, t0 + cfg.wave.t_pulse_s) / du;
                f = linspace(0, 1, size(pos, 1)).';
                light = col + 0.8 * (1 - col);
                set(H.trk(o), 'XData', pos(:,1), 'YData', pos(:,2), 'ZData', pos(:,3), ...
                    'CData', (1 - f) .* light + f .* col);
                set(H.cpi(o), 'XData', cp(:,1), 'YData', cp(:,2), 'ZData', cp(:,3));
                set(H.mk(o), 'XData', p1(1), 'YData', p1(2), 'ZData', p1(3));
                app.markerTip(o, p1, v1, obj);
                sp = norm(v1);  u = v1 / max(sp, eps) * arrow * (sp > 1e-3);
                set(H.vel(o), 'XData', p1(1), 'YData', p1(2), 'ZData', p1(3), 'UData', u(1), 'VData', u(2), 'WData', u(3));
                [hh, pp] = core.scene.attitude(obj, v1);            % heading (nose): dashed arrow
                n = [sind(hh)*cosd(pp), cosd(hh)*cosd(pp), sind(pp)] * arrow;
                set(H.hdg(o), 'XData', p1(1), 'YData', p1(2), 'ZData', p1(3), 'UData', n(1), 'VData', n(2), 'WData', n(3));
                set(H.drop(o), 'XData', [p1(1) p1(1) NaN p1(1) p1(1) NaN p1(1) xl(1)], ...
                    'YData', [p1(2) p1(2) NaN p1(2) yl(1) NaN p1(2) p1(2)], ...
                    'ZData', [p1(3) zl(1) NaN zl(1) zl(1) NaN zl(1) zl(1)]);
                if o > 1
                    set(H.los(o), 'XData', [po(1) p1(1)], 'YData', [po(2) p1(2)], 'ZData', [po(3) p1(3)]);
                end
            end
            % beam centre line from the ownship, as long as the farthest target (or 60 km)
            [h, pt] = core.scene.attitude(cfg.own, cfg.own.vel0 + t0 * cfg.own.acc0);
            [bx, by] = core.scene.bodyAxes(h, pt);
            bdir = sind(cfg.ant.beamAz_deg) * bx + cosd(cfg.ant.beamAz_deg) * by;
            Rb = 60e3 / du;  if K > 0, Rb = 1.1 * max([cfg.tgt.range0_m]) / du; end
            set(H.beam, 'XData', po(1) + [0 Rb*bdir(1)], 'YData', po(2) + [0 Rb*bdir(2)], 'ZData', po(3) + [0 Rb*bdir(3)]);
            showPat = strcmp(app.P.patOverlay, 'on');
            if app.LegN ~= K + 100 * showPat
                names = [{'Ownship'}, arrayfun(@(k) sprintf('Target %d', k), 1:K, 'UniformOutput', false), ...
                    {'Beam centre', 'Velocity (solid arrow)', 'Heading / nose (dashed arrow)'}];
                hs = [H.mk(1:1+K), H.beam, H.legVel, H.legHdg];
                if showPat, hs = [hs, H.pat]; names = [names, {'0 dB SNR antenna pattern'}]; end
                legend(ax, hs, names, 'Location', 'northeast', 'AutoUpdate', 'off');
                app.LegN = K + 100 * showPat;
            end
            U = app.DistName;
            ui.SignalChainAppBase.sset(ax.XLabel, 'String', sprintf('East (%s)', U));
            ui.SignalChainAppBase.sset(ax.YLabel, 'String', sprintf('North (%s)', U));
            ui.SignalChainAppBase.sset(ax.ZLabel, 'String', sprintf('Up (%s)', U));
            ui.SignalChainAppBase.sset(H.sceneTxt, 'String', sprintf('t_0 = %.1f s (CPI start); tracks drawn from t = 0', t0));
        end

        function markerTip(app, o, p1, v1, obj)
            % Data tip of a scenario marker (Blaine 2026-12-05): position, and for a target its
            % range, range rate, range acceleration, acceleration and SNR with its Swerling draw.
            c = app.Cache;  cfg = c.cfg;  U = app.DistName;  du = app.DistU;
            r = [dataTipTextRow(sprintf('East (%s)', U), p1(1), '%.2f'), dataTipTextRow(sprintf('North (%s)', U), p1(2), '%.2f'), ...
                 dataTipTextRow(sprintf('Up (%s)', U), p1(3), '%.2f')];
            [hh, pp] = core.scene.attitude(obj, v1);
            if o == 1
                nm = 'Ownship';
                r = [r, dataTipTextRow('Speed (m/s)', norm(v1), '%.1f'), dataTipTextRow('Heading θ (°)', hh, '%.1f'), ...
                     dataTipTextRow('Pitch φ (°)', pp, '%.1f'), dataTipTextRow('Acceleration |a| (m/s²)', norm(obj.acc0), '%.2f')];
            else
                k = o - 1;  kin = c.sc.tgt(k).kin;  t = c.truth(k);  m = c.meas(k);
                bf = core.doppler.cpiSnr(cfg, t.R_c_m, t.az_c_deg, t.el_c_deg, obj.rcs_dbsm) + 10*log10(t.swFactor);
                nm = sprintf('Target %d', k);
                r = [r, dataTipTextRow(sprintf('Range (%s)', U), kin.R_m(1)/du, '%.3f'), ...
                     dataTipTextRow('Range rate (m/s, + opening)', kin.Rdot_mps(1), '%+.2f'), ...
                     dataTipTextRow('Range acceleration (m/s²)', kin.Rddot_mps2(1), '%+.2f'), ...
                     dataTipTextRow('Acceleration |a| (m/s²)', norm(obj.acc0), '%.2f'), ...
                     dataTipTextRow(sprintf('Swerling %d draw (factor)', obj.swerling), t.swFactor, '%.3f'), ...
                     dataTipTextRow('SNR per channel per pulse (dB)', t.snrCh_c_db, '%.2f'), ...
                     dataTipTextRow('SNR after PC + Doppler, per channel (dB)', m.expected_db, '%.2f'), ...
                     dataTipTextRow('SNR beamformed, one CPI (dB)', bf, '%.2f')];
            end
            app.H.mk(o).DataTipTemplate.DataTipRows = [dataTipTextRow('', {nm}), r];
        end

        function pb = drawPattern(app)
            % Antenna-pattern overlay on the scenario (Blaine 2026-12-01): a plain translucent 3-D
            % shell with the shape of tab "4. Array pattern" (transmit gain; dB plot scale: radius
            % ~ gain in dB over a 40 dB range, as ui.PatternSurface3D; linear: radius ~ gain), scaled
            % so the mainlobe tip on the beam reaches the range where the post-beamformed
            % single-CPI SNR is 0 dB for the selected target's RCS (core.doppler.zeroDbRange). A
            % target short of the tip is above the noise after processing. Attached to the ownship
            % at t0: array boresight = heading (nose), mainlobe steered to the beam azimuth.
            % The linear array has no elevation focus, so the shell is a fan as tall as it is long.
            % pb = its box (m, rows x / y / z).
            H = app.H;  pb = [];
            if ~strcmp(app.P.patOverlay, 'on')
                set(H.pat, 'Visible', 'off');  set(H.patTxt, 'Text', '');
                return
            end
            c = app.Cache;  cfg = c.cfg;  du = app.DistU;  t0 = cfg.sim.t0_s;  U = app.DistName;
            [po, vo] = core.scene.propagate(cfg.own, t0);
            [h, pt] = core.scene.attitude(cfg.own, vo);
            [bx, by, bz] = core.scene.bodyAxes(h, pt);
            st = app.P.patternStep_deg;  ba = cfg.ant.beamAz_deg;
            az = unique([-180:st:180, ba + (-4:0.25:4)]);                % fine around the mainlobe
            [AZ, EL] = meshgrid(az, (-90:st:90).');
            K = numel(app.P.targets);
            if app.Sel >= 1 && app.Sel <= K, rcs = app.P.targets(app.Sel).rcs_dbsm; else, rcs = core.scene.makeTarget().rcs_dbsm; end
            Gt = core.scene.arrayGains(cfg, AZ(:), EL(:));
            Gb = core.scene.arrayGains(cfg, ba, 0);                       % on the beam: the tip
            if strcmp(app.P.plotScale, 'linear')
                f = Gt / Gb;
            else
                f = max(10*log10(max(Gt, 1e-30) / Gb) + 40, 0) / 40;       % 40 dB shown, as tab 4
            end
            R0 = core.doppler.zeroDbRange(cfg, ba, 0, rcs);
            r = reshape(R0 * f, size(AZ));
            d1 = r .* sind(AZ) .* cosd(EL);  d2 = r .* cosd(AZ) .* cosd(EL);  d3 = r .* sind(EL);   % right, nose, up
            X = po(1) + d1*bx(1) + d2*by(1) + d3*bz(1);
            Y = po(2) + d1*bx(2) + d2*by(2) + d3*bz(2);
            Z = po(3) + d1*bx(3) + d2*by(3) + d3*bz(3);
            set(H.pat, 'XData', X/du, 'YData', Y/du, 'ZData', Z/du, 'Visible', 'on', 'FaceAlpha', app.P.patAlpha);
            pb = [min(X(:)) max(X(:)); min(Y(:)) max(Y(:)); min(Z(:)) max(Z(:))];
            txt = sprintf('0 dB SNR range on the beam: %.0f %s (%.1f dBsm)', R0/du, U, rcs);
            if app.Sel >= 1 && app.Sel <= K
                kin = c.sc.tgt(app.Sel).kin;
                snr = core.doppler.cpiSnr(cfg, kin.R_m(1), kin.az_deg(1), kin.el_deg(1), rcs);
                txt = sprintf('%s\nTarget %d at %.0f %s: SNR %+.1f dB', txt, app.Sel, kin.R_m(1)/du, U, snr);
            end
            set(H.patTxt, 'Text', txt, 'Tooltip', ['Shell shaped like tab 4 (array pattern); its tip on the beam is ' ...
                'where the post-beamformed single-CPI SNR is 0 dB for the selected target''s RCS']);
            app.Nat.patKey = [app.Sel, st];
        end

        function drawMap(app)
            % x = range rate (or pulse n), y = range; image (2D) or surface (3D), in dB or linear
            % power (noise = 0 dB = 1). Folded: one unambiguous interval, limits held while sliders
            % move. Unfolded: the folded map tiled over the extents of interest (every R_unamb in
            % range, every lambda PRF/2 in range rate), trimmed to them (Blaine 2026-11-29).
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  H = app.H;  du = app.DistU;
            lin = strcmp(app.P.plotScale, 'linear');  is3 = strcmp(app.P.plotDim, '3D');
            unf = strcmp(app.P.mapFold, 'unfolded');  u = sp.unf;  U = app.DistName;
            nr = app.noiseFloor();  nrdb = 10*log10(nr);          % 0 dB = the median noise cell
            Pn = c.P / nr;
            Pdb = 10*log10(max(Pn, 1e-30));                      % [range sample x Doppler bin]
            if lin, V = Pn; else, V = Pdb; end
            if lin
                lo = 0;  hi = ui.SignalChainAppBase.niceUp(max(V(:)));  zlab = 'Power (linear, median noise = 1)';
            else
                pk = max(Pdb(:));  if pk < -200, pk = 0; end          % no noise and no echo
                lo = max(5 * floor((median(Pdb(:)) - 3) / 5), 5 * floor((pk - 60) / 5));   % noise-free: peak - 60
                hi = 5 * ceil((max(pk, lo + 15) + 1) / 5);
                if cfg.bf.on, zlab = 'dB re the noise power'; else, zlab = 'dB re the median noise cell'; end
            end
            app.holdCLim(H.map, 'map', lo, hi);
            cl = H.map.CLim;  lo = cl(1);  hi = cl(2);
            ui.SignalChainAppBase.sset(H.cbar.Label, 'String', zlab);
            ui.SignalChainAppBase.sset(H.map.ZLabel, 'String', zlab);
            if is3, zz = [lo, hi + 0.02 * (hi - lo)]; else, zz = []; end
            if ~lin, V = max(V, lo); end                  % noise-free cells sit at the floor, not -300 dB
            if unf
                % max-pool to about the screen resolution: the renderer would otherwise drop
                % single-cell peaks; larger blocks raise the apparent noise floor
                if is3, cap = [700 500]; else, cap = [900 900]; end
                [img, y, x] = core.doppler.unfoldMap(V, u, cap(1), cap(2));
                y = y / du;
                yl = [app.P.rMin_m, app.P.rMax_m] / du;
                if sp.dfOn
                    xl = [app.P.rdotMin_mps, app.P.rdotMax_mps];  xlab = 'Range rate (m/s, unfolded; + opening)';
                else
                    xl = [x(1) - 0.5, x(end) + 0.5];  xlab = 'Pulse n (slow time)';
                end
                bR = u.bR_m / du;  bD = u.bD_mps;
            else
                y = w.range_m / du;
                if sp.dfOn
                    x = flipud(sp.rdot_mps);  img = V(:, end:-1:1);    % range rate ascending
                    xlab = 'Range rate (m/s, folded; + opening)';
                else
                    x = (0:w.N-1).';  img = V;  xlab = 'Pulse n (slow time)';
                end
                dx = (x(end) - x(1)) / max(numel(x) - 1, 1);
                xl = [x(1) - dx/2, x(end) + dx/2];  yl = [0, w.Runamb_m / du];   % one unambiguous interval
                bR = w.Runamb_m / du;  bD = [];
            end
            if is3
                if unf, Zd = img; yd = y; xd = x(:).';
                else, [Zd, yd, xd] = RadarAppExplorer.maxPool(img, y, x, 400, 256); end   % peaks kept
                set(H.surf, 'XData', xd, 'YData', yd, 'ZData', Zd, 'CData', Zd, 'Visible', 'on');
                set(H.img, 'Visible', 'off');
            else
                set(H.img, 'XData', [x(1) x(end)], 'YData', [y(1) y(end)], 'CData', img, 'Visible', 'on');
                set(H.surf, 'Visible', 'off');
            end
            if ~strcmp(app.MapMode, app.P.plotDim)
                if is3, view(H.map, -35, 35); else, view(H.map, 2); end
                app.MapMode = app.P.plotDim;
            end
            % x / y limits are exactly the data's extent: folded = one unambiguous interval,
            % unfolded = the extents of interest (Blaine 2026-11-29). Set only when they change,
            % so a user zoom survives slider moves; colour / height use the held range.
            lims = [xl yl zz];
            if ~isfield(app.Nat, 'mapLim') || ~isequal(app.Nat.mapLim, lims)
                set(H.map, 'XLim', xl, 'YLim', yl);
                if is3, H.map.ZLim = zz; end
                app.Nat.mapLim = lims;
            end
            xl = H.map.XLim;  yl = H.map.YLim;
            zt = hi * is3;                                             % overlays float above a surface
            % eclipse band at the start of every range interval in view
            Ru = w.Runamb_m / du;
            if unf, kk = floor(yl(1) / Ru) : floor(yl(2) / Ru); else, kk = 0; end
            y0 = kk(:) * Ru;  y1 = y0 + w.blank_m / du;  n = numel(kk);
            ve = [repmat(xl(1), n, 1), y0; repmat(xl(2), n, 1), y0; repmat(xl(2), n, 1), y1; repmat(xl(1), n, 1), y1];
            ve = ve(reshape(reshape(1:4*n, n, 4).', [], 1), :);        % 4 corners per band, in order
            set(H.ecl, 'Vertices', [ve, lo * is3 * ones(4*n, 1)], 'Faces', reshape(1:4*n, 4, []).', ...
                'Visible', cfg.sim.eclipseOn);
            % ambiguity-interval edges: dashed lines, and faint grey planes in 3-D
            [lx, ly] = RadarAppExplorer.edgeLines(bR, bD, xl, yl);
            tc = [1 1 1] * ~is3;                                       % white on the image, black over a surface
            set(H.runamb, 'XData', lx, 'YData', ly, 'ZData', zt + 0 * lx, 'Color', tc);
            if ~isempty(bR)
                set(H.runambTxt, 'Position', [xl(1), bR(1), zt], 'Color', tc, 'Visible', 'on', ...
                    'String', sprintf(' R_{unamb} = %.1f %s', Ru, U));
            else
                set(H.runambTxt, 'Visible', 'off');
            end
            [pv, pf] = RadarAppExplorer.edgePlanes(bR, bD, xl, yl, [lo, hi]);
            set(H.planes, 'Vertices', pv, 'Faces', pf, 'Visible', is3 && ~isempty(pf));
            % targets: truth (folded, or true range and range rate when unfolded), measured peak
            K = numel(c.truth);
            for k = 1:RadarAppExplorer.maxT
                on = k <= K;
                set([H.truHalo(k), H.truMk(k), H.tgtTxt(k)], 'Visible', on);
                set(H.measMk(k), 'Visible', on && ~unf);
                if ~on, continue, end
                t = c.truth(k);  m = c.meas(k);
                if unf
                    yt = t.R_c_m;  if sp.dfOn, xt = t.Rdot_c_mps; else, xt = (w.N-1)/2; end
                else
                    yt = t.R_fold_m;  if sp.dfOn, xt = t.Rdot_fold_mps; else, xt = (w.N-1)/2; end
                end
                if sp.dfOn, xm = m.Rdot_mps; else, xm = (w.N-1)/2; end
                if lin, pk = 10^((m.peak_db - nrdb)/10); else, pk = m.peak_db - nrdb; end
                zk = is3 * (max(pk, lo) + 0.03 * (hi - lo));
                wd = 2 + (k == app.Sel);                              % white halo as before
                set(H.truHalo(k), 'XData', xt, 'YData', yt/du, 'ZData', zk, 'LineWidth', wd + 2);
                set(H.truMk(k), 'XData', xt, 'YData', yt/du, 'ZData', zk, 'LineWidth', wd - 0.5);   % thinner, smaller
                set(H.measMk(k), 'XData', xm, 'YData', m.R_m/du, 'ZData', zk);
                set(H.tgtTxt(k), 'Position', [xt, yt/du, zk], 'Color', RadarAppExplorer.colTgt(k, :));
            end
            if unf
                legs = {'Truth (true range and range rate, CPI centre)', 'Measured peak (folded map only)'};
                if sp.dfOn, A = sprintf(', every λ·PRF/2 = %.1f m/s', sp.rdotAmb_mps); else, A = ''; end
                info = sprintf('%d range x %d range-rate ambiguity intervals; edges every R_unamb = %.1f %s%s', ...
                    u.nAmbR, u.nAmbD, Ru, U, A);
            else
                legs = {'Truth (target colour, folded, CPI centre)', 'Measured peak (interpolated)'};
                info = sprintf('One unambiguous interval: 0 – %.1f %s, ±%.1f m/s', Ru, U, sp.rdotAmb_mps / 2);
            end
            ui.SignalChainAppBase.sset(H.mapLeg, 'String', legs);
            ui.SignalChainAppBase.sset(H.foldTxt, 'Text', info);
            ui.SignalChainAppBase.sset(H.map.XLabel, 'String', xlab);
            ui.SignalChainAppBase.sset(H.map.YLabel, 'String', sprintf('Range (%s)', U));
            onoff = {'off', 'on'};
            if cfg.bf.on
                b = app.mapBeam();
                ttl = {sprintf('%s, beam %d of %d at %.2f°   |   PC %s, DF %s, clutter %s', ...
                    app.methodName(cfg), b, numel(cfg.bf.beamAz_deg), cfg.bf.beamAz_deg(b), onoff{cfg.sp.pcOn + 1}, ...
                    onoff{cfg.sp.dfOn + 1}, onoff{cfg.clut.on + 1}), app.statLabel(cfg)};
                if ~isempty(cfg.bf.note), ttl{2} = [ttl{2} '   |   ' cfg.bf.note]; end
            else
                ttl = {sprintf('%s over %d channels (no beamforming)   |   PC %s, DF %s, clutter %s', ...
                    upper1(cfg.sp.chanView), cfg.ant.numChan, onoff{cfg.sp.pcOn + 1}, onoff{cfg.sp.dfOn + 1}, onoff{cfg.clut.on + 1}), ...
                    sprintf('0 dB = median noise cell (%+.1f dB re the noise per channel)', nrdb)};
            end
            ui.SignalChainAppBase.sset(H.map.Title, 'String', ttl);
        end

        function drawCuts(app)
            % Range cut (matched-filter response) and Doppler cut (Doppler filter response) through
            % the selected target's peak. Folded: one unambiguous interval, 0 ... R_unamb and
            % -PRF/2 ... +PRF/2 as range rate. Unfolded: the same response repeated in every
            % ambiguity interval over the extents of interest and trimmed to them, with the
            % interval edges dashed and each interval labelled by its fold (Blaine 2026-12-01).
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  H = app.H;  du = app.DistU;  U = app.DistName;
            lin = strcmp(app.P.plotScale, 'linear');  unf = strcmp(app.P.cutFold, 'unfolded');  u = sp.unf;
            Pn = c.P / app.noiseFloor();                         % 0 dB = the noise (median cell without BF)
            if cfg.bf.on, nlab = 'noise'; else, nlab = 'median noise'; end
            if lin, V = Pn; ylab = ['Power (linear, ' nlab ' = 1)']; nf = 1;
            else, V = 10*log10(max(Pn, 1e-30)); ylab = ['dB re ' nlab]; nf = 0; end
            if app.Sel > 0
                m = c.meas(app.Sel);  t = c.truth(app.Sel);  row = m.peakRow;  col = m.peakCol;
                lbl = sprintf('Target %d', app.Sel);
            else
                [~, i] = max(c.P(:));  [row, col] = ind2sub(size(c.P), i);  t = [];  lbl = 'map peak';
            end
            set([H.rcNoise, H.dcNoise], 'YData', [nf nf]);
            ui.SignalChainAppBase.sset(H.rc.YLabel, 'String', ylab);
            ui.SignalChainAppBase.sset(H.dc.YLabel, 'String', ylab);
            Ru = w.Runamb_m;  A = sp.rdotAmb_mps;
            % ---- range cut through the target's Doppler bin (or pulse)
            yr = V(:, col);
            if unf
                xr = u.range_m / du;  yr = yr(u.ri);  xlr = [app.P.rMin_m, app.P.rMax_m] / du;
                k = floor(app.P.rMin_m / Ru) : floor(app.P.rMax_m / Ru);       % range folds in view
                lo = max(k * Ru, app.P.rMin_m);  hi = min((k + 1) * Ru, app.P.rMax_m);
                app.foldMarks(H.rc, H.rcB, H.rcK, u.bR_m / du, (lo + hi) / 2 / du, ...
                    arrayfun(@(q) sprintf('k = %d', q), k, 'UniformOutput', false));
                rinfo = sprintf('  [%d range folds: R + k R_{unamb}, R_{unamb} = %.1f %s]', u.nAmbR, Ru/du, U);
            else
                xr = w.range_m / du;  xlr = [0 Ru / du];
                app.foldMarks(H.rc, H.rcB, H.rcK, [], [], {});  rinfo = '';
            end
            set(H.rcLine, 'XData', xr, 'YData', yr);
            if sp.dfOn
                sl = sprintf('Doppler bin f_d = %+.1f Hz (%+.2f m/s)', sp.fd_hz(col), sp.rdot_mps(col));
            else
                sl = sprintf('pulse n = %d', col - 1);
            end
            if sp.pcOn, what = 'matched-filter output'; else, what = 'raw echo (no pulse compression)'; end
            if cfg.bf.on, what = sprintf('%s, beam %d', what, app.mapBeam()); end
            ui.SignalChainAppBase.sset(H.rcTxt, 'String', sprintf('%s through %s at %s%s', what, lbl, sl, rinfo));
            ui.SignalChainAppBase.sset(H.rc.XLabel, 'String', sprintf('Range (%s)', U));
            app.cutLim(H.rc, 'rcut', xlr, RadarAppExplorer.valLim(V(:, col), lin));
            % ---- Doppler cut through the target's range sample
            yd = V(row, :);
            if sp.dfOn && unf
                xd = u.rdot_mps;  yd = yd(u.ord(u.ci));  xld = [app.P.rdotMin_mps, app.P.rdotMax_mps];
                xlab = 'Range rate (m/s, unfolded; + opening)';
                rs = sort(sp.rdot_mps);  b0 = (rs(end) + rs(1) + A) / 2;        % edge above the folded interval
                mm = floor((xld(1) - b0) / A) + 1 : floor((xld(2) - b0) / A) + 1;
                lo = max(b0 + (mm - 1) * A, xld(1));  hi = min(b0 + mm * A, xld(2));
                app.foldMarks(H.dc, H.dcB, H.dcK, u.bD_mps, (lo + hi) / 2, ...
                    arrayfun(@(q) sprintf('m = %+d', q), mm, 'UniformOutput', false));
                dinfo = sprintf('  [%d Doppler folds: Ṙ + m λ·PRF/2, λ·PRF/2 = %.1f m/s]', u.nAmbD, A);
            elseif sp.dfOn
                xd = sp.rdot_mps;  xld = [-A/2, A/2];  xlab = 'Range rate (m/s, folded: ±λ·PRF/4; + opening)';
                app.foldMarks(H.dc, H.dcB, H.dcK, [], [], {});  dinfo = '';
            else
                xd = (0:w.N-1).';  xld = [-0.5, w.N - 0.5];  xlab = 'Pulse n (slow time)';
                app.foldMarks(H.dc, H.dcB, H.dcK, [], [], {});  dinfo = '';
            end
            set(H.dcLine, 'XData', xd, 'YData', yd);
            if sp.dfOn, what = 'Doppler filter bank output'; else, what = 'slow-time samples (no Doppler filtering)'; end
            if cfg.bf.on, what = sprintf('%s, beam %d', what, app.mapBeam()); end
            ui.SignalChainAppBase.sset(H.dcTxt, 'String', sprintf('%s through %s at range %.2f %s%s', ...
                what, lbl, w.range_m(row)/du, U, dinfo));
            ui.SignalChainAppBase.sset(H.dc.XLabel, 'String', xlab);
            app.cutLim(H.dc, ['dcut' num2str(sp.dfOn)], xld, RadarAppExplorer.valLim(V(row, :), lin));
            app.foldMarks(H.rc, H.rcB, H.rcK);  app.foldMarks(H.dc, H.dcB, H.dcK);   % labels at the new top
            % ---- truth: folded, or the true range / range rate when unfolded
            if isempty(t)
                set([H.rcTru, H.dcTru], 'Visible', 'off');
                ui.SignalChainAppBase.sset(H.rcTruTxt, 'String', 'red dashed: truth (CPI centre)');
            else
                if unf, xt = t.R_c_m; xdt = t.Rdot_c_mps; tl = 'true'; else, xt = t.R_fold_m; xdt = t.Rdot_fold_mps; tl = 'folded'; end
                set(H.rcTru, 'XData', xt/du * [1 1], 'YData', H.rc.YLim, 'Visible', 'on');
                if sp.dfOn
                    set(H.dcTru, 'XData', xdt * [1 1], 'YData', H.dc.YLim, 'Visible', 'on');
                else
                    set(H.dcTru, 'Visible', 'off');
                end
                set([H.rcTruTxt, H.dcTruTxt], 'String', sprintf('red dashed: truth (%s, CPI centre)', tl));
            end
            app.Stale.angle = true;
            if app.L.bottom.SelectedTab == H.tabAng, app.drawAngleCut(); end
        end

        function b = mapBeam(app)
            % Output beam shown on the map: the selected target's (centre beam without targets).
            c = app.Cache;
            if app.Sel >= 1 && app.Sel <= numel(c.beam), b = c.beam(app.Sel);
            else, b = ceil(numel(c.cfg.bf.beamAz_deg) / 2); end
        end

        function drawAngleCut(app)
            % Angle cut (Blaine 2026-12-06): at the selected target's peak cell, the method's
            % output with the beam steered to every azimuth (left axis, same scale as the map) and
            % the adapted pattern of the map's beam at that cell (right axis, dB re its peak).
            % Span: the subarray field of view (default; no grating lobes) or -90...90 deg.
            c = app.Cache;  cfg = c.cfg;  H = app.H;  bf = cfg.bf;
            lin = strcmp(app.P.plotScale, 'linear');
            if ~bf.on
                set([H.acScan, H.acPat, H.acTru, H.acBeams, H.acSel, H.acLpr, H.acFov], 'Visible', 'off');
                ui.SignalChainAppBase.sset(H.acTxt, 'Text', ...
                    'Beamforming is off (Simulation panel): the map combines the channels, so there is no beam to steer');
                app.Cache.ang = struct('az', [], 'scan', [], 'pattern', [], 'row', NaN, 'col', NaN, 'beam', NaN);
                app.Stale.angle = false;
                return
            end
            if app.Sel > 0, m = c.meas(app.Sel); row = m.peakRow; col = m.peakCol; lbl = sprintf('Target %d', app.Sel);
            else, [~, i] = max(c.P(:)); [row, col] = ind2sub(size(c.P), i); lbl = 'map peak'; end
            ib = app.mapBeam();
            if strcmp(app.P.angSpan, 'full'), az = (-89:0.1:89).';
            else, az = linspace(bf.fov_deg(1), bf.fov_deg(2), 600).'; end
            r = core.beam.cellResponse(bf, c.Z, c.bfOut, row, col, az, ib);
            sc = r.scan;  pt = r.pattern / max(r.pattern);
            if lin, ys = sc; yp = pt; else, ys = 10*log10(max(sc, 1e-30)); yp = 10*log10(max(pt, 1e-12)); end
            ax = H.ac;
            set(H.acScan, 'XData', az, 'YData', ys, 'Visible', 'on');
            set(H.acPat, 'XData', az, 'YData', yp, 'Visible', 'on');
            if lin
                yl = [0, ui.SignalChainAppBase.niceUp(max(ys))];  ax.YAxis(2).Limits = [0 1.05];
                ax.YAxis(1).Label.String = sprintf('%s (linear, noise = 1)', app.statLabel(cfg, true));
                ax.YAxis(2).Label.String = 'Adapted pattern (linear, peak = 1)';
            else
                yl = [5 * floor(min(max(prctile(ys, 2), max(ys) - 60), -5) / 5), 5 * ceil((max(ys) + 3) / 5)];
                ax.YAxis(2).Limits = [-60 3];
                ax.YAxis(1).Label.String = sprintf('%s (dB re noise)', app.statLabel(cfg, true));
                ax.YAxis(2).Label.String = 'Adapted pattern (dB re peak)';
            end
            ax.YAxis(1).Limits = yl;  ax.XLim = az([1 end]);
            top = yl(2) - 0.04 * diff(yl);
            set(H.acBeams, 'XData', bf.beamAz_deg, 'YData', top + 0 * bf.beamAz_deg, 'Visible', 'on');
            set(H.acSel, 'XData', bf.beamAz_deg(ib), 'YData', top, 'Visible', 'on');
            if app.Sel > 0
                t = c.truth(app.Sel);
                set(H.acTru, 'XData', t.az_c_deg * [1 1], 'YData', yl, 'Visible', 'on');
            else
                set(H.acTru, 'Visible', 'off');
            end
            if strcmp(bf.method, 'jdl')                               % the beam's LPR span
                L = bf.jdl.lprAz_deg(:, ib);  hw = rad2deg(bf.du / 2 / cosd(bf.beamAz_deg(ib)));
                x0 = min(L) - hw;  x1 = max(L) + hw;
                set(H.acLpr, 'Vertices', [x0 yl(1); x1 yl(1); x1 yl(2); x0 yl(2)], 'Faces', 1:4, 'Visible', 'on');
            else
                set(H.acLpr, 'Visible', 'off');
            end
            if strcmp(app.P.angSpan, 'full')
                set(H.acFov, 'XData', [bf.fov_deg(1) * [1 1], NaN, bf.fov_deg(2) * [1 1]], ...
                    'YData', [yl, NaN, yl], 'Visible', 'on');
            else
                set(H.acFov, 'Visible', 'off');
            end
            set(H.acNoise, 'YData', [1 1] * lin);
            if strcmp(bf.method, 'jdl'), extra = '. Shaded: the beam''s JDL region (the scan centres one on every angle)'; else, extra = ''; end
            ui.SignalChainAppBase.sset(H.acTxt, 'Text', sprintf(['%s at the %s cell (%.2f %s, %+.1f m/s). Left: output steered ' ...
                'across azimuth (map scale); right: adapted pattern of beam %d (%.2f°)%s'], app.methodName(cfg), lbl, ...
                cfg.wave.range_m(row) / app.DistU, app.DistName, cfg.sp.rdot_mps(min(col, numel(cfg.sp.rdot_mps))), ib, ...
                bf.beamAz_deg(ib), extra));
            app.Cache.ang = struct('az', az, 'scan', sc, 'pattern', r.pattern, 'atBeams', r.atBeams, ...
                'row', row, 'col', col, 'beam', ib);
            app.Stale.angle = false;
        end

        function s = methodName(~, cfg)
            switch cfg.bf.method
                case 'conventional', s = 'Conventional';
                case 'mvdr',         s = 'MVDR';
                case 'multibin',     s = 'Multi-bin post-Doppler STAP';
                case 'jdl',          s = 'JDL STAP';
            end
        end

        function s = statLabel(~, cfg, short)
            if nargin < 3, short = false; end
            if cfg.bf.stap && strcmp(cfg.bf.stat, 'ACE')
                if short, s = 'ACE'; else, s = 'ACE (adaptive coherence, 0 to 1): 0 dB = 1'; end
            elseif cfg.bf.stap
                if short, s = 'AMF'; else, s = 'AMF (adaptive matched filter): 0 dB = the noise power'; end
            else
                if short, s = 'Beam power'; else, s = 'Beam power: 0 dB = the noise power (unit-norm weights)'; end
            end
        end

        function cutLim(app, ax, key, xl, yl)
            % Cut limits: x exactly the interval or the extents (set when they change), y only grows;
            % a user zoom survives updates that change neither.
            if isfield(app.Held, key)
                o = app.Held.(key);  yl = [min(o.y(1), yl(1)), max(o.y(2), yl(2))];
            else
                o = struct('x', [], 'y', []);
            end
            if ~isequal(o.x, xl), ax.XLim = xl; end
            if ~isequal(o.y, yl), ax.YLim = yl; end
            app.Held.(key) = struct('x', xl, 'y', yl);
        end

        function foldMarks(~, ax, ln, tx, edges, centres, labels)
            % Ambiguity-interval edges (light dashed) and fold labels at the top of the cut. With
            % only ax, ln, tx: move the labels to the current top (after the limits changed).
            yl = ax.YLim;
            if nargin < 5
                for i = 1:numel(tx), if strcmp(tx(i).Visible, 'on'), tx(i).Position(2) = yl(2); end, end
                return
            end
            X = reshape([edges(:), edges(:), NaN(numel(edges), 1)].', 1, []);
            Y = repmat([-1e6 1e6 NaN], 1, numel(edges));
            if isempty(X), X = NaN; Y = NaN; end
            set(ln, 'XData', X, 'YData', Y);
            show = numel(labels) <= numel(tx);                       % too many folds: edges only
            for i = 1:numel(tx)
                if show && i <= numel(labels)
                    set(tx(i), 'Position', [centres(i), yl(2), 0], 'String', labels{i}, 'Visible', 'on');
                else
                    set(tx(i), 'Visible', 'off');
                end
            end
        end

        function drawWaveform(app)
            % The pulse (as in MatchedFilterExplorer): s(t), f(t), spectrum, and the two tapers
            cfg = app.Cache.cfg;  w = cfg.wave;  wf = w.wf;  sp = cfg.sp;  H = app.H;
            t = wf.t_s * 1e6;  Tus = w.T_s * 1e6;  Bm = w.bw_hz / 1e6;
            set(H.wRe, 'XData', t, 'YData', real(wf.s_tx));
            set(H.wEnv, 'XData', t, 'YData', abs(wf.s_tx));
            set(H.wRef, 'XData', t, 'YData', abs(wf.s_ref) / max(abs(wf.s_ref)));
            app.holdLim(H.wAx(1), 'w1', [0 Tus], [-1.2 1.2]);
            H.wAx(1).Title.String = sprintf('Transmitted pulse (T = %.1f µs, B = %.2f MHz, BT = %.0f)', ...
                Tus, Bm, w.bw_hz * w.T_s);
            if strcmp(w.modulation, 'PhaseCode')
                set(H.wFi, 'XData', t, 'YData', wf.phase_deg);
                app.holdLim(H.wAx(2), 'w2p', [0 Tus], [-200 200]);
                H.wAx(2).YLabel.String = 'Chip phase (deg)';  H.wAx(2).Title.String = 'Phase φ(t) of the code';
            else
                set(H.wFi, 'XData', t, 'YData', wf.finst_hz / 1e6);
                app.holdLim(H.wAx(2), 'w2f', [0 Tus], [-0.6 0.6] * Bm);
                H.wAx(2).YLabel.String = 'f (MHz)';  H.wAx(2).Title.String = 'Instantaneous frequency f(t)';
            end
            lin = strcmp(app.P.plotScale, 'linear');
            nfft = 2^nextpow2(8 * w.N_T);
            S = fftshift(abs(fft(wf.s_tx, nfft)));  S = S / max(S);
            fr = ((0:nfft-1).' - nfft/2) / nfft * w.fs_hz / 1e6;
            if lin
                set(H.wSp, 'XData', fr, 'YData', S);
                yl = [0 1.05];  H.wAx(3).YLabel.String = '|S(f)| (linear, peak 1)';
            else
                set(H.wSp, 'XData', fr, 'YData', 20*log10(S + 1e-12));
                yl = [-50 3];  H.wAx(3).YLabel.String = 'dB';
            end
            set(H.wB, 'XData', [-1 -1 NaN 1 1] * Bm/2, 'YData', [yl(1) yl(2) NaN yl(1) yl(2)]);
            app.holdLim(H.wAx(3), 'w3', [-1 1] * Bm, yl);
            H.wAx(3).Title.String = sprintf('Spectrum |S(f)| (f_s = %.3g MHz; dashed: ±B/2)', w.fs_hz/1e6);
            nr = numel(wf.win);  nd = numel(sp.w);
            wr = wf.win / max(wf.win);  wd = sp.w / max(sp.w);
            if lin
                yl = [0 1.05];  H.wAx(4).YLabel.String = 'Weight (linear)';
            else
                wr = 20*log10(wr + 1e-12);  wd = 20*log10(wd + 1e-12);
                yl = [-80 3];  H.wAx(4).YLabel.String = 'Weight (dB)';
            end
            set(H.wTr, 'XData', (0:nr-1) / max(nr-1, 1), 'YData', wr);
            set(H.wTd, 'XData', (0:nd-1) / max(nd-1, 1), 'YData', wd);
            app.holdLim(H.wAx(4), 'w4', [0 1], yl);
            H.wAx(4).Title.String = sprintf('Tapers: range %s (%.2f dB), Doppler %s (%.2f dB)', ...
                app.P.pcTaper, 10*log10(w.pcGain), app.P.dfTaper, 10*log10(sp.dfGain / w.N));
            app.drawCpi();
        end

        function drawCpi(app)
            % Single-CPI view (Blaine 2026-12-01). Top: the transmitted pulse train from the start
            % to the end of the CPI, s(t - n PRI) for n = 0 ... N-1, with the receive windows (the
            % time between pulses) shaded. Bottom (Claude's proposal): slow time, the selected
            % target's echo phase sampled once per pulse, exp(-j 4 pi R_n / lambda): the true
            % Doppler f_d as a continuous phasor, the samples the pulses take of it, and the slower
            % (folded) sinusoid those samples trace when f_d is above PRF/2, with the Doppler taper.
            % The Doppler filter is a DFT across exactly these samples.
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  H = app.H;
            N = w.N;  L = w.N_PRI;  NT = w.N_T;  pri = w.pri_s;  cpi = N * pri;
            x = zeros(L, N);  x(1:NT, :) = repmat(w.wf.s_tx, 1, N);          % one PRI per column
            tt = ((0:L*N - 1).' / w.fs_hz) * 1e3;                            % ms from the CPI start
            set(H.cRe, 'XData', tt, 'YData', real(x(:)));
            t0 = (0:N-1) * pri * 1e3;  Tm = w.T_s * 1e3;  am = max(abs(w.wf.s_tx));
            set(H.cEnv, 'XData', reshape([t0; t0; t0 + Tm; t0 + Tm; NaN(1, N)], 1, []), ...
                'YData', reshape(repmat([0; am; am; 0; NaN], 1, N), 1, []));
            rx = [t0 + Tm; t0 + pri*1e3];                                     % receive windows
            set(H.cRx, 'Vertices', [reshape([rx(1,:); rx(2,:); rx(2,:); rx(1,:)], [], 1), ...
                reshape(repmat([-1.3; -1.3; 1.3; 1.3], 1, N), [], 1)], 'Faces', reshape(1:4*N, 4, []).');
            app.holdLim(H.cAx(1), 'cpi1', [0 cpi*1e3], [-1.3 1.3]);
            H.cAx(1).Title.String = sprintf(['Transmitted pulse train over the CPI: N = %d pulses, PRI = %.3f ms, ' ...
                'T = %.1f µs (duty %.1f %%); shaded: receive windows (zoom in to see each pulse)'], ...
                N, pri*1e3, w.T_s*1e6, 100*w.duty);
            % ---- slow time
            K = numel(c.truth);
            if app.Sel < 1 || app.Sel > K
                set([H.sCont, H.sMk, H.sFold, H.sW, H.sWn], 'XData', NaN, 'YData', NaN);
                H.cAx(2).Title.String = 'Slow time: add or select a target';
                app.Nat.wSel = app.Sel;
                return
            end
            t = c.truth(app.Sel);  lam = w.lambda_m;
            tn = (0:N-1).' * pri;                                            % pulse times from the CPI start
            phn = -4*pi * t.R_m(:) / lam;                                    % echo phase at each pulse
            nd = min(max(ceil(20 * abs(t.fd_c_hz) * cpi), 2000), 2e5);
            td = linspace(0, cpi - pri + w.T_s, nd).';
            tau = td - (t.tc_s - cfg.sim.t0_s);                              % from the CPI centre
            phd = -4*pi * (t.R_c_m + t.Rdot_c_mps * tau + t.Rddot_c_mps2 * tau.^2 / 2) / lam;
            set(H.sCont, 'XData', td*1e3, 'YData', cos(phd));
            set(H.sMk, 'XData', tn*1e3, 'YData', cos(phn));
            set(H.sFold, 'XData', td*1e3, 'YData', cos(phn(1) + 2*pi * t.fd_fold_hz * td));
            wn = sp.w(:) / max(sp.w);
            set(H.sW, 'XData', tn*1e3, 'YData', wn);  set(H.sWn, 'XData', tn*1e3, 'YData', -wn);
            app.holdLim(H.cAx(2), 'cpi2', [0 cpi*1e3], [-1.3 1.3]);
            H.cAx(2).Title.String = sprintf(['Slow time, Target %d: echo phase -4πR/λ sampled once per pulse. ' ...
                'f_d = %+.1f Hz at PRF %.1f Hz is seen at %+.2f Hz (folded %+d PRF)'], ...
                app.Sel, t.fd_c_hz, w.prf_hz, t.fd_fold_hz, t.dopAmb);
            app.Nat.wSel = app.Sel;
        end

        function drawAntenna(app)
            % Antenna figures (as in ArrayPatternExplorer), from the scene's own array model.
            % Tabs: array geometry | element pattern | sine space (u-v) | array pattern; right: gains
            % along azimuth. Plot dimension picks 3-D views or az/el cuts; plot scale dB or linear.
            cfg = app.Cache.cfg;  a = cfg.ant;  H = app.H;  lam = cfg.wave.lambda_m;
            lin = strcmp(app.P.plotScale, 'linear');  is3 = strcmp(app.P.plotDim, '3D');
            if lin, cv = @(g) g; unit = 'linear'; else, cv = @(g) 10*log10(max(g, 1e-30)); unit = 'dBi'; end
            lim5 = @(y) 5 * [floor(min(y) / 5), ceil(max(y) / 5)];

            % ---- 1. array geometry (x = along the array, right; y = forward/boresight; z = up)
            cols = lines(max(a.numChan, 1));
            cdat = cols(a.chan, :);  cdat(~a.alive, :) = repmat([0.8 0.8 0.8], nnz(~a.alive), 1);
            set(H.geoEl, 'XData', a.yElem_m, 'YData', 0 * a.yElem_m, 'ZData', 0 * a.yElem_m, 'CData', cdat);
            set(H.geoFail, 'XData', a.yElem_m(~a.alive), 'YData', 0 * a.failed, 'ZData', 0 * a.failed);
            set(H.geoPc, 'XData', a.yChan_m, 'YData', 0 * a.yChan_m, 'ZData', 0 * a.yChan_m);
            Lb = max(0.3 * (a.numElem - 1) * a.d_m, 0.5);
            set(H.geoBore, 'XData', [0 0], 'YData', [0 Lb], 'ZData', [0 0]);
            set(H.geoBeam, 'XData', [0 Lb*sind(a.beamAz_deg)], 'YData', [0 Lb*cosd(a.beamAz_deg)], 'ZData', [0 0]);
            span = max(abs(a.yElem_m)) + a.d_m;
            app.holdLim(H.geo, 'geo', [-span span], [-0.2 1.1] * Lb, [-1 1] * max(span/4, 0.5));
            if is3, view(H.geo, -30, 25); else, view(H.geo, 0, 0); end
            part = '';  if a.Mfull(end) < a.M, part = sprintf(', last %d', a.Mfull(end)); end
            H.geo.Title.String = sprintf('%d elements, d = %.3f m (%.2f λ); %d:1 subarrays -> %d channels%s; %d failed', ...
                a.numElem, a.d_m, a.d_m / lam, a.M, a.numChan, part, numel(a.failed));

            % ---- 2 and 4. element and array patterns: 3-D surfaces or az / el cuts
            set([H.elG3, H.arG3], 'Visible', is3);
            set([H.elG2, H.arG2], 'Visible', ~is3);
            if is3
                st = app.P.patternStep_deg;
                az = -180:st:180;  el = (-90:st:90).';
                [AZ, EL] = meshgrid(az, el);
                [Gt, ~, ~, ~, ~, E2] = core.scene.arrayGains(cfg, AZ(:), EL(:));
                Gt = reshape(Gt, size(AZ));  Ge = reshape(a.ge * E2, size(AZ));
                if lin
                    H.surfArr.update(az, el, Gt, max(Gt(:)), 'Transmit gain (linear)');
                    H.surfEl.update(az, el, Ge, max(Ge(:)), 'Element gain (linear)');
                else
                    H.surfArr.update(az, el, cv(Gt), 40, 'Transmit gain (dBi)');
                    H.surfEl.update(az, el, cv(Ge), 40, 'Element gain (dBi)');
                end
                app.holdPattern(H.surfArr.Ax, 'arr3');
                app.holdPattern(H.surfEl.Ax, 'el3');
            else
                ang = (-180:0.25:180).';  z = zeros(size(ang));
                [gAz, ~, ~, ~, ~, eAz] = core.scene.arrayGains(cfg, ang, z);               % el = 0
                gEl = core.scene.arrayGains(cfg, a.beamAz_deg + z, ang);                   % through the beam azimuth
                [~, ~, ~, ~, ~, eEl] = core.scene.arrayGains(cfg, z, ang);                 % element: az = 0
                set(H.elAzL, 'XData', ang, 'YData', cv(a.ge * eAz));
                set(H.elElL, 'XData', ang, 'YData', cv(a.ge * eEl));
                set(H.arAzL, 'XData', ang, 'YData', cv(gAz));
                set(H.arElL, 'XData', ang, 'YData', cv(gEl));
                if lin
                    ylE = [0, ui.SignalChainAppBase.niceUp(1.1 * a.ge)];
                    ylA = [0, ui.SignalChainAppBase.niceUp(1.05 * max([gAz; gEl]))];
                else
                    ylE = lim5([cv(a.ge) - 40, cv(a.ge) + 3]);
                    ylA = lim5([max(cv([gAz; gEl])) - 50, max(cv([gAz; gEl])) + 3]);
                end
                app.holdLim(H.elAz, 'elAz', [-180 180], ylE);
                app.holdLim(H.elEl, 'elEl', [-180 180], ylE);
                app.holdLim(H.arAz, 'arAz', [-180 180], ylA);
                app.holdLim(H.arEl, 'arEl', [-180 180], ylA);
                for hh = [H.elAz, H.elEl, H.arAz, H.arEl], hh.YLabel.String = sprintf('Gain (%s)', unit); end
                H.elAz.Title.String = sprintf('Element: azimuth cut (el = 0); %s, all %d elements identical', ...
                    lower(a.elem.element), a.numElem);
                H.elEl.Title.String = 'Element: elevation cut (az = 0)';
                H.arAz.Title.String = sprintf('Transmit array: azimuth cut (el = 0), steered to %.1f°', a.beamAz_deg);
                H.arEl.Title.String = sprintf('Transmit array: elevation cut through az = %.1f°', a.beamAz_deg);
            end

            % ---- 3. sine space: u = cos(el) sin(az) (right), v = sin(el) (up)
            [U, Vv] = meshgrid(linspace(-1, 1, 201));
            inside = U.^2 + Vv.^2 <= 1;
            G = nan(size(U));
            G(inside) = core.scene.arrayGains(cfg, asind(min(max(U(inside) ./ sqrt(max(1 - Vv(inside).^2, eps)), -1), 1)), asind(Vv(inside)));
            set(H.uvImg, 'CData', cv(G), 'AlphaData', double(inside));
            if lin, app.holdCLim(H.uv, 'uv', 0, ui.SignalChainAppBase.niceUp(max(G(:))));
            else, pk = max(cv(G(:)));  app.holdCLim(H.uv, 'uv', 5 * floor((pk - 40) / 5), 5 * ceil(pk / 5)); end
            H.uvCbar.Label.String = sprintf('Transmit gain (%s)', unit);
            ub = a.uBeam;  sp_ = lam / a.d_m;                       % grating lobes at u_b + m lambda/d
            m = (-4:4);  m(m == 0) = [];  ug = ub + m * sp_;
            vis = abs(ug) <= 1;
            [X1, Y1] = RadarAppExplorer.vlines(ug(vis), 1);
            [X2, Y2] = RadarAppExplorer.vlines(ug(~vis & abs(ug) < 2.2), 2.2);
            set(H.uvGLv, 'XData', X1, 'YData', Y1);
            set(H.uvGLi, 'XData', X2, 'YData', Y2);
            set(H.uvCmd, 'XData', ub, 'YData', 0);
            if sp_ < 2
                sm = sp_ - 1;  set(H.uvFree, 'XData', [-sm -sm NaN sm sm], 'YData', [-1 1 NaN -1 1], 'Visible', 'on');
                s2 = sprintf('Grating-lobe-free scan to ±%.1f° (dashed); %d lobe(s) visible now', asind(min(sm, 1)), nnz(vis));
            else
                set(H.uvFree, 'Visible', 'off');  s2 = 'No grating lobes at any scan angle (d ≤ λ/2)';
            end
            H.uv.Title.String = {'Sine space: u = cos(el) sin(az), v = sin(el)', s2};

            % ---- right: gains along azimuth (el = 0), -90 ... 90
            azc = (-90:0.1:90).';
            [Gt, Gr, ~, ~, ~, E2] = core.scene.arrayGains(cfg, azc, 0 * azc);
            set(H.aTx, 'XData', azc, 'YData', cv(Gt));
            set(H.aRx, 'XData', azc, 'YData', cv(Gr));
            set(H.aEl, 'XData', azc, 'YData', cv(a.ge * E2));
            if lin, yl = [0, ui.SignalChainAppBase.niceUp(1.05 * max(Gt))];
            else, yl = lim5([max(cv(Gt)) - 50, max(cv(Gt)) + 4]); end
            app.holdLim(H.aAx, 'gains', [-90 90], yl);
            set(H.aBeam, 'XData', a.beamAz_deg * [1 1], 'YData', H.aAx.YLim);
            tz = arrayfun(@(t) t.kin.az_deg(1), app.Cache.sc.tgt);
            te = arrayfun(@(t) t.kin.el_deg(1), app.Cache.sc.tgt);
            if isempty(tz)
                set(H.aTgt, 'XData', NaN, 'YData', NaN);
            else
                set(H.aTgt, 'XData', tz, 'YData', cv(core.scene.arrayGains(cfg, tz, te)));
            end
            H.aAx.YLabel.String = sprintf('Gain (%s)', unit);
            H.aAx.Title.String = sprintf('Azimuth cut (el = 0): %d elements, d = %.2f λ, %d channels', ...
                a.numElem, a.d_m / lam, a.numChan);
            app.Cache.patStep = app.P.patternStep_deg;
        end

        function holdPattern(app, ax, key)
            % Hold a 3-D pattern's box: PatternSurface3D frames the new surface, then the box
            % keeps the largest seen.
            n = [ax.XLim; ax.YLim; ax.ZLim];
            if isfield(app.Held, key)
                o = app.Held.(key);  n = [min(n(:,1), o(:,1)), max(n(:,2), o(:,2))];
            end
            app.Held.(key) = n;
            set(ax, 'XLim', n(1,:), 'YLim', n(2,:), 'ZLim', n(3,:));
        end

        function drawReadouts(app)
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  a = cfg.ant;  du = app.DistU;  U = app.DistName;
            app.C.roWave.Text = sprintf([ ...
                'λ = %.4f m   PRF = %.2f Hz (whole samples per PRI)   PRI = %.3f ms\n', ...
                'N = %d pulses, CPI = %.1f ms   T = %.1f µs (%d samples), duty %.1f %%\n', ...
                'fs = %.3g MHz, range bin %.1f m, resolution %.1f m\n', ...
                'Unambiguous range %.1f %s   eclipse 0 – %.1f %s\n', ...
                'Pulse: %s'], w.lambda_m, w.prf_hz, 1e3*w.pri_s, w.N, 1e3*w.cpi_s, 1e6*w.T_s, w.N_T, ...
                100*w.duty, w.fs_hz/1e6, w.rngBin_m, w.rngRes_m, w.Runamb_m/du, U, w.blank_m/du, U, w.wf.label);
            stops = {'N (no padding)', 'next power of 2', '2 x 2^k', '4 x 2^k', '8 x 2^k'};
            app.C.roProc.Text = sprintf([ ...
                'Pulse compression gain vs matched: %.2f dB (taper %s, %s)\n', ...
                'Doppler FFT: %d points (%s) for N = %d pulses\n', ...
                'Doppler resolution PRF/N = %.2f Hz = %.2f m/s; bin spacing %.2f Hz\n', ...
                'Unambiguous range rate ±%.1f m/s (blind speed %.1f m/s)\n', ...
                'Doppler gain (Σw)²/Σw² = %.2f dB (10 log N = %.2f)\n', ...
                'Interest %.0f–%.0f %s, %+.0f…%+.0f m/s: %d range x %d range-rate intervals'], ...
                10*log10(w.pcGain), app.P.pcTaper, app.P.pcTaperPlacement, sp.nfft, stops{app.P.dopFftStep + 1}, ...
                w.N, sp.dopRes_hz, sp.rdotRes_mps, w.prf_hz/sp.nfft, sp.rdotAmb_mps/2, sp.rdotAmb_mps, ...
                10*log10(sp.dfGain), 10*log10(w.N), app.P.rMin_m/du, app.P.rMax_m/du, app.DistName, ...
                app.P.rdotMin_mps, app.P.rdotMax_mps, sp.unf.nAmbR, sp.unf.nAmbD);
            part = '';  if a.Mfull(end) < a.M, part = sprintf(' (the last has %d)', a.Mfull(end)); end
            app.C.roAnt.Text = sprintf([ ...
                'd = %.3f λ, aperture %.2f m\n', ...
                'Subarrays %d:1 -> %d channels%s\n', ...
                '%d of %d elements failed\n', ...
                'Peak gains: transmit %.1f dBi, full channel %.1f dBi\n', ...
                'Power %.0f W; beamwidth ≈ 0.886 λ/(N d) = %.2f°'], ...
                a.d_m / w.lambda_m, (a.numElem - 1) * a.d_m, a.M, a.numChan, part, numel(a.failed), a.numElem, ...
                10*log10(max(nnz(a.alive), 1) * a.ge), 10*log10(a.M * a.ge), nnz(a.alive) * a.Pe_w, ...
                rad2deg(0.886 * w.lambda_m / (a.numElem * a.d_m)));
            bf = cfg.bf;
            if bf.on
                switch bf.method
                    case 'multibin', dof = sprintf('%d x %d = %d weights per block of %d cells, %d training cells', ...
                            a.numChan, bf.mb.bank, a.numChan * bf.mb.bank, bf.mb.cut, bf.mb.train);
                    case 'jdl', dof = sprintf('%d beams x %d bins = %d weights per cell, ±%d training (+%d guard) cells', ...
                            bf.jdl.nAng, bf.jdl.nDop, bf.jdl.nAng * bf.jdl.nDop, bf.jdl.train, bf.jdl.guard);
                    case 'mvdr', dof = sprintf('%d weights, one covariance over the whole CPI', a.numChan);
                    otherwise, dof = sprintf('%d fixed weights (taper %s)', a.numChan, app.P.bfTaper);
                end
                done = sum(c.bfOut.done);
                app.C.roBf.Text = sprintf([ ...
                    '%s: %s\n', ...
                    'Beams: %s° (3-dB width %.2f°, spaced %.2f°)\n', ...
                    'Map: beam %d; %d of %d beams computed, %.0f ms (cached per method)\n', ...
                    'Clutter: %s\nSubarray field of view %.1f° to %.1f°%s'], app.methodName(cfg), dof, ...
                    strjoin(compose('%.2f', bf.beamAz_deg.'), ', '), bf.bw3_deg, bf.bw3_deg / 2, ...
                    app.mapBeam(), done, numel(bf.beamAz_deg), 1e3 * c.bfOut.time_s, ...
                    app.clutterText(), bf.fov_deg(1), bf.fov_deg(2), app.noteText(bf));
            else
                app.C.roBf.Text = sprintf('Beamforming off: the map combines the channels (%s).\nClutter: %s', ...
                    cfg.sp.chanView, app.clutterText());
            end
            [po, vo] = core.scene.propagate(cfg.own, cfg.sim.t0_s);
            [h, pt] = core.scene.attitude(cfg.own, vo);
            app.C.roOwn.Text = sprintf('At t0: ENU (%.2f, %.2f, %.2f) %s\nspeed %.1f m/s, track %.1f°\nheading (nose) %.1f°, pitch %.1f°, crab %+.1f°', ...
                po/du, U, norm(vo), atan2d(vo(1), vo(2)), h, pt, mod(h - atan2d(vo(1), vo(2)) + 180, 360) - 180);
            for k = 1:numel(c.truth)
                t = c.truth(k);  m = c.meas(k);  kin0 = c.sc.tgt(k).kin;
                [~, vk] = core.scene.propagate(cfg.tgt(k), cfg.sim.t0_s);
                hk = core.scene.attitude(cfg.tgt(k), vk);  trk = atan2d(vk(1), vk(2));
                app.RoTgt{k}.Text = sprintf([ ...
                    'At t0 = %.1f s: R %.3f %s, Ṙ %+.2f m/s, az %.2f°, el %.2f°\n', ...
                    'CPI centre: R %.3f %s, Ṙ %+.2f m/s, R̈ %+.2f m/s²\n', ...
                    'f_d %+.1f Hz → folded %+.2f Hz (%+d PRF), Ṙ fold %+.2f m/s\n', ...
                    'Range folds %d time(s); %.0f %% of the echo eclipsed\n', ...
                    'SNR per channel per pulse %.2f dB (Swerling %d, factor %.2f)\n', ...
                    'Peak %.2f dB (expected %.2f%s); errors %+.1f m, %+.3f m/s\n', ...
                    'Heading (nose) %.1f°, track %.1f°, crab %+.1f°'], ...
                    cfg.sim.t0_s, kin0.R_m(1)/du, U, kin0.Rdot_mps(1), kin0.az_deg(1), kin0.el_deg(1), ...
                    t.R_c_m/du, U, t.Rdot_c_mps, t.Rddot_c_mps2, ...
                    t.fd_c_hz, t.fd_fold_hz, t.dopAmb, t.Rdot_fold_mps, t.rangeAmb, 100*t.eclFrac, ...
                    t.snrCh_c_db, cfg.tgt(k).swerling, t.swFactor, m.peak_db, m.expected_db, app.beamText(k), m.errR_m, m.errRdot_mps, ...
                    hk, trk, mod(hk - trk + 180, 360) - 180);
            end
        end

        function drawStatus(app)
            tm = app.Timing;  lv = {'full recompute', 'from pulse compression', 'from Doppler filtering', 'beamforming / map'};
            app.C.status.Text = sprintf('Update %.0f ms (%s): cube %.0f, clutter %.0f, PC %.0f, DF %.0f, BF %.0f, map %.0f, drawing %.0f ms', ...
                tm.total, lv{tm.level}, tm.cube, tm.clutter, tm.pc, tm.df, tm.bf, tm.map, tm.draw);
        end

        function s = clutterText(app)
            c = app.Cache;
            if ~c.cfg.clut.on || isempty(c.ct.R_m), s = 'off'; return, end
            s = sprintf('%d rings to the %.0f %s horizon, γ %.0f dB, peak ring %.1f dB', ...
                numel(c.ct.R_m), c.ct.horizon_m / app.DistU, app.DistName, c.cfg.clut.gamma_db, max(c.ct.cnr_db));
        end

        function s = beamText(app, k)
            c = app.Cache;
            if c.cfg.bf.on && k <= numel(c.beam), s = sprintf(', beam %d', c.beam(k)); else, s = ''; end
        end

        function s = noteText(~, bf)
            if isempty(bf.note), s = ''; else, s = ['\n' bf.note]; end
        end

        function col = objColor(~, o)
            if o == 1, col = RadarAppExplorer.colOwn; else, col = RadarAppExplorer.colTgt(o-1, :); end
        end
    end

    % ====================================================================== UI build
    methods (Access = private)
        function buildUI(app, vis)
            app.buildFrame('Radar App Explorer (motion model -> IQ cube with clutter -> PC -> DF -> beamforming)', vis);
            c = 299792458;
            S = core.radar.paramSchema();  ch = @(n) S(strcmp({S.name}, n)).choices;

            % ---------------- top bar
            T = app.L.top;
            T.RowHeight = {'1x'};
            T.ColumnWidth = {290, 322, 140, 118, 128, 118, 160, '1x'};   % Main figures left of the toggles (Blaine 2026-12-01)
            T.ColumnSpacing = 10;
            g = RadarAppExplorer.cell3(T);
            app.addSlider(g, 't0_s', 'Scene time t_0: the CPI starts here (s)', struct('fmt', '%.1f'));
            app.C.figGroup = RadarAppExplorer.toggles(T, 'Main figures', ...
                {'Scene', 'Array', 'Pulse', 'RDM', 'Math'}, {'scene', 'antenna', 'waveform', 'rdm', 'math'}, [62 56 56 56 56], ...
                {'Scenario: ownship, targets, beam and antenna pattern (Simulation, Kinematics panels)', ...
                 'Array geometry and patterns (Antenna panel)', ...
                 'Single PRI and single CPI: pulse, modulation, spectrum, tapers, pulse train (Waveform, Signal processing panels)', ...
                 'Processed datacube: the range-Doppler map, folded or unfolded', ...
                 'The math behind the plots: parameters, ambiguities, resolutions, gains, SNR budget'}, ...
                @(v) app.showView(v));
            app.C.viewGroup = RadarAppExplorer.toggles(T, 'Combine-over-channel', ...
                {'Max', 'Mean'}, {'max', 'mean'}, [60 60], ...
                {'Largest power of the channels in each cell (pre-beamforming); raises the noise floor', ...
                 'Average power of the channels (noncoherent); noise floor stays at 0 dB and smooths'}, ...
                @(v) app.onControl('chanView', v, false));
            app.C.dimGroup = RadarAppExplorer.toggles(T, 'Plot dimension', {'2D', '3D'}, {'2D', '3D'}, [50 50], ...
                {'2-D views: datacube image, array geometry face-on, az/el pattern cuts', ...
                 '3-D views: datacube surface, array geometry, 3-D patterns (drag to rotate)'}, ...
                @(v) app.onControl('plotDim', v, false));
            app.C.scaleGroup = RadarAppExplorer.toggles(T, 'Plot scale', {'dB', 'Linear'}, {'dB', 'linear'}, [48 58], ...
                {'Powers and gains in dB', 'Powers and gains on a linear scale'}, ...
                @(v) app.onControl('plotScale', v, false));
            app.C.distGroup = RadarAppExplorer.toggles(T, 'Distance unit', {'km', 'nmi'}, {'km', 'nmi'}, [50 50], ...
                {'Ranges and positions in kilometres', 'Ranges and positions in nautical miles'}, ...
                @(v) app.onControl('distUnit', v, false));
            app.C.noiseGroup = RadarAppExplorer.toggles(T, 'White Gaussian', {'Noise', 'No noise'}, {'on', 'off'}, [64 78], ...
                {'Add white Gaussian receiver noise (unit power per complex sample) to the datacube', ...
                 'Echoes only: every stage (cube, pulse compression, Doppler filtering) without noise'}, ...
                @(v) app.onControl('noiseOn', strcmp(v, 'on'), false));
            app.C.status = uilabel(T, 'Text', '', 'FontSize', 10, 'FontColor', [0.35 0.35 0.35], 'WordWrap', 'on');

            % ---------------- left 1: Simulation
            G = app.addSection('Simulation', true, 'scene');
            app.addCheck(G, 'pcOn', 'Pulse compression (fast time)');
            app.addCheck(G, 'dfOn', 'Doppler filtering (slow time)');
            app.addCheck(G, 'bfOn', 'Beamforming (across channels; method in Signal processing)');
            app.addCheck(G, 'clutterOn', 'Ground clutter (constant gamma, out to the radar horizon)');
            app.addSlider(G, 'clutterGamma_db', 'Clutter reflectivity γ (dB)', struct('fmt', '%.0f'));
            app.addCheck(G, 'flatEarth', 'Flat earth (clutter geometry; else 6371 km sphere)');
            app.addCheck(G, 'eclipseOn', 'Eclipsing: receiver off while transmitting');
            app.addCheck(G, 'fastTimeDop', 'Doppler shift within each pulse (range-Doppler coupling)');
            gr = app.addRowGrid(G, {'1x', '1x'});
            app.C.newNoiseBtn = uibutton(gr, 'Text', 'New noise', 'ButtonPushedFcn', @(~, ~) app.newNoise(), ...
                'Tooltip', 'New receiver-noise realization');

            % ---------------- left 2: Antenna
            G = app.addSection('Antenna', false, 'antenna');
            app.addSlider(G, 'beamAz_deg', 'Beam azimuth from the antenna boresight (°; boresight = ownship heading)', struct('fmt', '%.1f'));
            app.addSlider(G, 'numElem', 'Array elements', struct('fmt', '%.0f', 'lim', [2 128]));
            app.addSlider(G, 'subarrayRatio', 'Subarray ratio r:1 (consecutive elements per channel)', struct('fmt', '%.0f', ...
                'tip', ['r consecutive elements form each receive channel; a partial last group is a channel too. ' ...
                'Smaller r = more channels = slower updates.']));
            app.addSlider(G, 'failPct', 'Failed elements (%)', struct('fmt', '%.0f'));
            gr = app.addRowGrid(G, {'1x'});
            uibutton(gr, 'Text', 'Randomize failed elements', 'ButtonPushedFcn', @(~, ~) app.randomizeFailures(), ...
                'Tooltip', 'Draw a new random set of failed elements (same percentage)');
            app.addDropdown(G, 'elemPattern', 'Element pattern', {'Isotropic', 'Cosine roll-off', 'Sinc roll-off'}, ch('elemPattern'));
            app.addSlider(G, 'cosPowAz', 'Cosine power m (az): field cos(az)^m', struct('fmt', '%.1f'));
            app.addSlider(G, 'cosPowEl', 'Cosine power n (el): field cos(el)^n', struct('fmt', '%.1f'));
            app.addSlider(G, 'sincBwAz_deg', 'Sinc 3-dB beamwidth, az (°)', struct('fmt', '%.0f'));
            app.addSlider(G, 'sincBwEl_deg', 'Sinc 3-dB beamwidth, el (°)', struct('fmt', '%.0f'));
            app.addSlider(G, 'elemSpacing_m', 'Element spacing (m)', struct('fmt', '%.3f', 'lim', [0.05 2]));
            app.addSlider(G, 'elemPower_w', 'Power per element (W)', struct('fmt', '%.0f', 'lim', [1 1000]));
            app.addSlider(G, 'elemGain_db', 'Element peak gain (dB)', struct('fmt', '%.1f', 'lim', [-10 10]));
            app.addSlider(G, 'noiseFigure_db', 'Noise figure (dB)', struct('fmt', '%.1f', 'lim', [0 15]));
            app.addSlider(G, 'sysLoss_db', 'System losses (dB)', struct('fmt', '%.1f', 'lim', [0 20]));
            app.addSlider(G, 'atmLoss_dbpkm', 'Atmospheric loss (dB/km, one way)', struct('fmt', '%.4f', 'lim', [0 0.02]));
            app.addSlider(G, 'patternStep_deg', '3-D pattern grid step (°): resolution vs speed', struct('fmt', '%.1f'));
            app.C.roAnt = app.addReadout(G, 5);

            % ---------------- left 3: Waveform
            G = app.addSection('Waveform', false, 'waveform');
            app.addSlider(G, 'fc_hz', 'Centre frequency f_c (MHz)', struct('scale', 1e6, 'fmt', '%.0f', ...
                'lim', [100 12000], 'box', [100 12000]));
            app.C.lambda = app.addNumberBox(G, 'Wavelength λ (m)', [c/12e9 c/100e6], '%.4f', ...
                @(v) app.onControl('lambda', v, false), 'λ = c / f_c; type a wavelength to set f_c');
            app.addSlider(G, 'prf_hz', 'PRF (Hz)', struct('fmt', '%.0f', 'lim', [200 5000]));
            app.addSlider(G, 'cpi_s', 'CPI (ms): sets the number of pulses N', struct('scale', 1e-3, 'fmt', '%.0f', 'lim', [5 1000]));
            app.addSlider(G, 'duty', 'Duty cycle (%): pulse width T = duty × PRI', struct('scale', 0.01, 'fmt', '%.0f', 'lim', [1 40]));
            app.addSlider(G, 'bw_hz', 'Bandwidth B (MHz)', struct('scale', 1e6, 'fmt', '%.2f', 'lim', [0.05 20]));
            app.addSlider(G, 'osf', 'Oversampling f_s / B', struct('fmt', '%.0f'));
            app.addDropdown(G, 'modulation', 'Modulation', {'Rectangular', 'LFM', 'Tangent NLFM', 'Phase code'}, ch('modulation'));
            app.addDropdown(G, 'chirpDir', 'Chirp direction', {'Up', 'Down'}, ch('chirpDir'));
            app.addSlider(G, 'nlfm_a', 'NLFM mix a (0 = LFM)', struct('fmt', '%.2f'));
            app.addSlider(G, 'nlfm_g', 'NLFM steepness g', struct('fmt', '%.2f'));
            app.addDropdown(G, 'code', 'Phase code', ch('code'), ch('code'));
            app.addSlider(G, 'codeLen', 'Code length (chips)', struct('fmt', '%.0f'));
            app.C.roWave = app.addReadout(G, 5);

            % ---------------- left 4: Signal processing
            G = app.addSection('Signal processing', false, 'waveform');
            wins = ch('pcTaper');
            app.addSubhead(G, 'Pulse compression (fast time)');
            app.addDropdown(G, 'pcTaper', 'Range taper', wins, wins);
            app.addDropdown(G, 'pcTaperPlacement', 'Taper on', {'Receive filter (mismatched)', 'Transmit pulse (matched)'}, ch('pcTaperPlacement'));
            app.addSubhead(G, 'Doppler filtering (slow time)');
            app.addDropdown(G, 'dfTaper', 'Doppler taper', wins, wins);
            sl = app.addSlider(G, 'dopFftStep', 'Doppler FFT size (zero padding)', struct('fmt', '%.0f'));
            sl.MajorTicks = 0:4;  sl.MajorTickLabels = {'N', '2^k', '2x', '4x', '8x'};
            app.addSubhead(G, 'Beamforming (across channels)');
            app.addDropdown(G, 'bfMethod', 'Beamformer', {'Conventional', 'MVDR', 'Multi-bin post-Doppler STAP', 'JDL STAP'}, ch('bfMethod'));
            app.addSlider(G, 'numBeams', 'Output beams (half a 3-dB beamwidth apart)', struct('fmt', '%.0f'));
            app.addDropdown(G, 'bfStat', 'STAP map statistic', {'AMF (power, noise = 1)', 'ACE (coherence, 0 to 1)'}, ch('bfStat'));
            sub = app.addSubSection(G, 'Conventional and MVDR', true, 'bfFixed', [0.3 0.3 0.3]);
            app.addDropdown(sub.grid, 'bfTaper', 'Channel taper', wins, wins);
            app.addSlider(sub.grid, 'mvdrLoad', 'MVDR loading (x mean channel power)', struct('fmt', '%.4f', 'lim', [0 0.1]));
            app.BfSub.fixed = sub;
            sub = app.addSubSection(G, 'Multi-bin post-Doppler STAP', true, 'bfMb', [0.3 0.3 0.3]);
            app.addSlider(sub.grid, 'mbBanks', 'Doppler bins per snapshot', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'mbCutCells', 'Range cells per block (one covariance)', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'mbTrainCells', 'Training cells per block (both sides)', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'mbGuardCells', 'Guard cells each side of a block', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'mbDiagLoad', 'Loading (x noise power, noise-shaped)', struct('fmt', '%.1f'));
            app.BfSub.mb = sub;
            sub = app.addSubSection(G, 'JDL STAP', true, 'bfJdl', [0.3 0.3 0.3]);
            app.addSlider(sub.grid, 'jdlAngBins', 'Beams per processing region (centred on each output beam)', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'jdlDopBins', 'Doppler bins per processing region', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'jdlTrainCells', 'Training cells each side', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'jdlGuardCells', 'Guard cells each side (keep the target out)', struct('fmt', '%.0f'));
            app.addSlider(sub.grid, 'jdlDiagLoad', 'Loading (x noise power, noise-shaped)', struct('fmt', '%.2f'));
            app.BfSub.jdl = sub;
            app.C.roBf = app.addReadout(G, 6);
            app.addSubhead(G, 'Extent of interest (unfolded map)');
            ext = struct('scale', 1e3, 'fmt', '%.1f', 'dist', true, 'lim', [0 1000], 'box', [0 2000]);
            app.addSlider(G, 'rMin_m', 'Min range of interest (%s)', ext);
            app.addSlider(G, 'rMax_m', 'Max range of interest (%s)', setf(ext, 'lim', [1 1000], 'box', [1 2000]));
            rr = struct('fmt', '%.0f', 'lim', [-3000 3000]);
            app.addSlider(G, 'rdotMin_mps', 'Min range rate of interest (m/s, + opening)', rr);
            app.addSlider(G, 'rdotMax_mps', 'Max range rate of interest (m/s, + opening)', rr);
            app.C.roProc = app.addReadout(G, 6);

            % ---------------- left 5: Kinematics (sub-panels: Ownship, Target 1, Target 2, ...)
            G = app.addSection('Kinematics', true, 'scene');
            app.L.kin = G;
            gr = app.addRowGrid(G, {'1x', 150});
            uilabel(gr, 'Text', 'States at t = 0; target angles from the ownship heading', 'FontSize', 10, ...
                'FontColor', [0.35 0.35 0.35]);
            app.C.addBtn = uibutton(gr, 'Text', '+ Add target', 'ButtonPushedFcn', @(~, ~) app.addTarget(), ...
                'Tooltip', 'Copy of the selected target, 5 km beyond it');
            sub = app.addSubSection(G, 'Ownship', true, 'own', RadarAppExplorer.colOwn);
            g = sub.grid;
            km = struct('scale', 1e3, 'fmt', '%.1f', 'dist', true);
            app.addSlider(g, 'ownE_m', 'East (%s)', setf(km, 'lim', [-300 300]));
            app.addSlider(g, 'ownN_m', 'North (%s)', setf(km, 'lim', [-300 300]));
            app.addSlider(g, 'ownU_m', 'Up (%s)', setf(km, 'lim', [0 30]));
            vel = struct('fmt', '%.0f', 'lim', [-1000 1000]);
            app.addSlider(g, 'ownVE_mps', 'Velocity East (m/s)', vel);
            app.addSlider(g, 'ownVN_mps', 'Velocity North (m/s)', vel);
            app.addSlider(g, 'ownVU_mps', 'Velocity Up (m/s)', setf(vel, 'lim', [-300 300]));
            app.addSlider(g, 'ownHeading_deg', 'Heading θ from true North (°, +90 = East): the antenna boresight', struct('fmt', '%.1f'));
            app.addSlider(g, 'ownPitch_deg', 'Pitch φ above the North-East plane (°)', struct('fmt', '%.1f', 'lim', [-45 45]));
            gr = app.addRowGrid(g, {'1x'});
            uibutton(gr, 'Text', 'Align velocity to heading', 'ButtonPushedFcn', @(~, ~) app.alignVelocity(0), ...
                'Tooltip', 'Turn the velocity onto the heading, same speed (no crab)');
            acc = struct('fmt', '%.1f', 'lim', [-50 50]);
            app.addSlider(g, 'ownAE_mps2', 'Acceleration East (m/s²)', acc);
            app.addSlider(g, 'ownAN_mps2', 'Acceleration North (m/s²)', acc);
            app.addSlider(g, 'ownAU_mps2', 'Acceleration Up (m/s²)', acc);
            app.C.roOwn = app.addReadout(g, 3);

            % ---------------- view "scene": scenario
            gs = uigridlayout(app.L.scene, [2 1], 'RowHeight', {30, '1x'}, 'Padding', [4 2 4 4], 'RowSpacing', 2);
            gt = uigridlayout(gs, [1 5], 'ColumnWidth', {100, 128, 46, 100, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
            uilabel(gt, 'Text', 'Antenna pattern', 'FontSize', 10, 'FontWeight', 'bold');
            app.C.patGroup = RadarAppExplorer.toggles(gt, '', {'On', 'Off'}, {'on', 'off'}, [60 60], ...
                {'3-D shell shaped like tab 4 (array pattern), its tip at the range of 0 dB post-beamformed single-CPI SNR for the selected target''s RCS', ...
                 'Hide the pattern'}, @(v) app.onControl('patOverlay', v, false));
            uilabel(gt, 'Text', 'Opacity', 'FontSize', 10, 'HorizontalAlignment', 'right');
            app.C.patAlpha = uislider(gt, 'Limits', [0 0.5], 'MajorTicks', [], 'MinorTicks', [], ...
                'Tooltip', 'Opacity of the pattern overlay (0 = invisible)', ...
                'ValueChangingFcn', @(~, e) set(app.H.pat, 'FaceAlpha', e.Value), ...
                'ValueChangedFcn', @(h, ~) app.setParam('patAlpha', h.Value));
            H.patTxt = uilabel(gt, 'Text', '', 'FontSize', 9.5, 'FontColor', [0.35 0.35 0.35]);   % two lines
            ax = uiaxes(gs);
            ui.SignalChainAppBase.styleAxes(ax);
            view(ax, -20, 45);
            xlabel(ax, 'East (km)');  ylabel(ax, 'North (km)');  zlabel(ax, 'Up (km)');
            H.scene = ax;
            for o = 1:1 + RadarAppExplorer.maxT
                col = app.objColor(o);
                H.trk(o)  = scatter3(ax, NaN, NaN, NaN, 10, col, 'filled', 'HandleVisibility', 'off');
                H.cpi(o)  = plot3(ax, NaN, NaN, NaN, '-', 'Color', col, 'LineWidth', 3, 'HandleVisibility', 'off');
                H.drop(o) = plot3(ax, NaN, NaN, NaN, '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'HandleVisibility', 'off');
                H.vel(o)  = quiver3(ax, NaN, NaN, NaN, NaN, NaN, NaN, 0, 'Color', col, 'LineWidth', 1.5, ...
                    'MaxHeadSize', 0.6, 'HandleVisibility', 'off');
                H.hdg(o)  = quiver3(ax, NaN, NaN, NaN, NaN, NaN, NaN, 0, 'Color', col, 'LineWidth', 1.5, ...
                    'LineStyle', '--', 'MaxHeadSize', 0.6, 'HandleVisibility', 'off');     % heading (nose)
                H.mk(o)   = plot3(ax, NaN, NaN, NaN, 'o', 'MarkerSize', 8, 'Color', 'k', 'MarkerFaceColor', col, 'LineWidth', 1.5);
            end
            H.beam = plot3(ax, NaN, NaN, NaN, '-.', 'Color', [0.2 0.2 0.2], 'LineWidth', 1);
            H.legVel = plot3(ax, NaN, NaN, NaN, '-', 'Color', [0.3 0.3 0.3], 'LineWidth', 1.5);    % legend keys only
            H.legHdg = plot3(ax, NaN, NaN, NaN, '--', 'Color', [0.3 0.3 0.3], 'LineWidth', 1.5);
            H.pat = surf(ax, NaN(2), NaN(2), NaN(2), 'FaceColor', [0.25 0.45 0.85], 'EdgeColor', 'none', ...
                'FaceAlpha', 0.06, 'FaceLighting', 'none', 'Visible', 'off');   % plain translucent shell
            for o = 1:1 + RadarAppExplorer.maxT          % line of sight ownship -> target, in its colour
                H.los(o) = plot3(ax, NaN, NaN, NaN, '--', 'Color', app.objColor(o), 'LineWidth', 1.3, 'HandleVisibility', 'off');
            end
            H.sceneTxt = text(ax, 0.02, 0.97, '', 'Units', 'normalized', 'FontSize', 10, 'FontWeight', 'bold', ...
                'VerticalAlignment', 'top');

            % ---------------- view "scene": processed datacube (x = range rate, y = range)
            g = uigridlayout(app.L.map, [2 1], 'RowHeight', {30, '1x'}, 'Padding', [4 2 4 4], 'RowSpacing', 2);
            gt = uigridlayout(g, [1 3], 'ColumnWidth', {190, 340, '1x'}, 'Padding', [0 0 0 0]);
            app.C.foldGroup = RadarAppExplorer.toggles(gt, '', {'Folded', 'Unfolded'}, {'folded', 'unfolded'}, ...
                [86 86], {'One unambiguous interval in range and range rate (what the processor sees)', ...
                'The folded map tiled over the extents of interest (Signal processing panel): every R_unamb in range, every λ·PRF/2 in range rate'}, ...
                @(v) app.onControl('mapFold', v, false));
            app.C.bfGroup = RadarAppExplorer.toggles(gt, '', {'Conventional', 'MVDR', 'Multi-bin', 'JDL'}, ...
                {'conventional', 'mvdr', 'multibin', 'jdl'}, [92 64 78 56], ...
                {'Conventional beams: fixed weights (steering x taper)', ...
                 'MVDR: one adaptive spatial covariance over the whole CPI', ...
                 'Multi-bin post-Doppler STAP: channels x adjacent Doppler bins, covariance per range block', ...
                 'JDL STAP: 3 beams x 5 Doppler bins around each output beam, covariance per cell'}, ...
                @(v) app.onControl('bfMethod', v, false));
            H.foldTxt = uilabel(gt, 'Text', '', 'FontSize', 10, 'FontColor', [0.35 0.35 0.35]);
            ax = uiaxes(g);
            ui.SignalChainAppBase.styleAxes(ax);
            H.img = imagesc(ax, [0 1], [0 1], zeros(2));
            H.surf = surf(ax, NaN(2), NaN(2), NaN(2), NaN(2), 'EdgeColor', 'none', 'FaceColor', 'interp', ...
                'Visible', 'off');
            ax.YDir = 'normal';
            colormap(ax, parula(256));
            H.cbar = colorbar(ax);
            zlabel(ax, 'dB');
            H.ecl = patch(ax, 'Faces', 1:4, 'Vertices', NaN(4, 3), 'FaceColor', [0.6 0.6 0.6], 'FaceAlpha', 0.45, ...
                'EdgeColor', 'none');
            H.planes = patch(ax, 'Faces', 1:4, 'Vertices', NaN(4, 3), 'FaceColor', [0.5 0.5 0.5], 'FaceAlpha', 0.07, ...
                'EdgeColor', [0.45 0.45 0.45], 'EdgeAlpha', 0.3, 'Visible', 'off');   % faint: ambiguity edges
            H.runamb = plot3(ax, [NaN NaN], [NaN NaN], [0 0], 'w--', 'LineWidth', 1.5);
            H.runambTxt = text(ax, NaN, NaN, '', 'Color', 'w', 'FontSize', 10, 'HorizontalAlignment', 'left', ...
                'VerticalAlignment', 'top');
            for k = 1:RadarAppExplorer.maxT                % truth: target-coloured square on a white halo
                col = RadarAppExplorer.colTgt(k, :);
                H.truHalo(k) = plot3(ax, NaN, NaN, NaN, 's', 'MarkerSize', 14, 'Color', 'w', 'LineWidth', 4);
                H.truMk(k)   = plot3(ax, NaN, NaN, NaN, 's', 'MarkerSize', 11.5, 'Color', col, 'LineWidth', 1.5);
                H.measMk(k)  = plot3(ax, NaN, NaN, NaN, 'o', 'MarkerSize', 7, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0]);
                H.tgtTxt(k)  = text(ax, NaN, NaN, sprintf('    %d', k), 'Color', col, 'FontSize', 11, 'FontWeight', 'bold');
            end
            H.mapLeg = legend(ax, [plot(ax, NaN, NaN, 's', 'MarkerSize', 12, 'Color', [0.25 0.25 0.25], 'LineWidth', 2), ...
                plot(ax, NaN, NaN, 'o', 'MarkerSize', 7, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0])], ...
                {'Truth (target colour, CPI centre)', 'Measured peak (interpolated)'}, 'Location', 'northeast', ...
                'AutoUpdate', 'off');
            H.map = ax;

            % ---------------- view "waveform": the pulse
            vw = app.addView('waveform');
            H.pulseTabs = uitabgroup(vw);
            p = uitab(H.pulseTabs, 'Title', 'Single PRI: pulse, modulation, spectrum, tapers');
            H.tabCpi = uitab(H.pulseTabs, 'Title', 'Single CPI: pulse train and slow time');
            tl = tiledlayout(p, 2, 2, 'Padding', 'compact', 'TileSpacing', 'compact');
            for k = 1:4, H.wAx(k) = ui.SignalChainAppBase.styleAxes(nexttile(tl, k)); end
            H.wRe  = plot(H.wAx(1), NaN, NaN, '-', 'Color', [0 0.45 0.74]);
            H.wEnv = plot(H.wAx(1), NaN, NaN, 'k-', 'LineWidth', 1.2);
            H.wRef = plot(H.wAx(1), NaN, NaN, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2);
            legend(H.wAx(1), [H.wRe, H.wEnv, H.wRef], {'Re s(t)', '|s(t)| transmitted', '|r(t)| receive filter'}, ...
                'Location', 'southeast', 'AutoUpdate', 'off');
            xlabel(H.wAx(1), 't (µs)');
            H.wFi = plot(H.wAx(2), NaN, NaN, '-', 'Color', [0.2 0.6 0.2], 'LineWidth', 1.4);
            xlabel(H.wAx(2), 't (µs)');
            H.wSp = plot(H.wAx(3), NaN, NaN, '-', 'Color', [0.4 0.2 0.6]);
            H.wB  = plot(H.wAx(3), NaN, NaN, 'k--');
            xlabel(H.wAx(3), 'f (MHz)');  ylabel(H.wAx(3), 'dB');
            H.wTd = plot(H.wAx(4), NaN, NaN, '-', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.4);
            H.wTr = plot(H.wAx(4), NaN, NaN, '--', 'Color', [0 0.45 0.74], 'LineWidth', 2);
            legend(H.wAx(4), [H.wTr, H.wTd], {'Range taper across the pulse', 'Doppler taper across the CPI'}, ...
                'Location', 'south', 'AutoUpdate', 'off');
            xlabel(H.wAx(4), 'Position (fraction of the pulse / of the CPI)');  ylabel(H.wAx(4), 'Weight');
            tl = tiledlayout(H.tabCpi, 2, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
            for k = 1:2, H.cAx(k) = ui.SignalChainAppBase.styleAxes(nexttile(tl, k)); end
            H.cRx  = patch(H.cAx(1), 'Faces', 1:4, 'Vertices', NaN(4, 2), 'FaceColor', [0.47 0.67 0.19], ...
                'FaceAlpha', 0.12, 'EdgeColor', 'none');
            H.cRe  = plot(H.cAx(1), NaN, NaN, '-', 'Color', [0 0.45 0.74]);
            H.cEnv = plot(H.cAx(1), NaN, NaN, 'k-', 'LineWidth', 1.2);
            legend(H.cAx(1), [H.cRe, H.cEnv, H.cRx], {'Re s(t)', '|s(t)| (transmit on)', 'Receive window'}, ...
                'Location', 'southeast', 'AutoUpdate', 'off');
            xlabel(H.cAx(1), 't from the CPI start (ms)');  ylabel(H.cAx(1), 'Amplitude');
            H.sW    = plot(H.cAx(2), NaN, NaN, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1);
            H.sWn   = plot(H.cAx(2), NaN, NaN, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1, 'HandleVisibility', 'off');
            H.sCont = plot(H.cAx(2), NaN, NaN, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
            H.sFold = plot(H.cAx(2), NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.5);
            H.sMk   = plot(H.cAx(2), NaN, NaN, 'o', 'MarkerSize', 4, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0]);
            legend(H.cAx(2), [H.sCont, H.sMk, H.sFold, H.sW], {'Re e^{jφ(t)}: true Doppler, continuous', ...
                'Samples at the pulses (what the radar gets)', 'Sinusoid the samples trace (folded Doppler)', ...
                'Doppler taper w_n (±)'}, 'Location', 'southeast', 'AutoUpdate', 'off');
            xlabel(H.cAx(2), 't from the CPI start (ms)');  ylabel(H.cAx(2), 'Re of the echo phasor');

            % ---------------- view "antenna": tabs (left), gains along azimuth (right)
            va = app.addView('antenna');
            H.antTabs = uitabgroup(va);
            H.tabGeo  = uitab(H.antTabs, 'Title', '1. Array geometry');
            H.tabElem = uitab(H.antTabs, 'Title', '2. Element pattern');
            H.tabUV   = uitab(H.antTabs, 'Title', '3. Sine space (u-v)');
            H.tabArr  = uitab(H.antTabs, 'Title', '4. Array pattern');
            H.tabBeam = uitab(H.antTabs, 'Title', '5. Beam response');
            % 1. geometry: x along the array (right), y forward (boresight), z up, metres
            ax = uiaxes(uigridlayout(H.tabGeo, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            H.geoEl = scatter3(ax, NaN, NaN, NaN, 36, [0 0 0], 'filled', 'MarkerEdgeColor', 'k');
            H.geoFail = plot3(ax, NaN, NaN, NaN, 'rx', 'MarkerSize', 11, 'LineWidth', 2);
            H.geoPc = plot3(ax, NaN, NaN, NaN, 'k+', 'MarkerSize', 9, 'LineWidth', 1.5);
            H.geoBore = plot3(ax, NaN, NaN, NaN, 'k-', 'LineWidth', 1.5);
            H.geoBeam = plot3(ax, NaN, NaN, NaN, 'r-.', 'LineWidth', 1.5);
            legend(ax, [H.geoEl, H.geoFail, H.geoPc, H.geoBore, H.geoBeam], {'Elements (colour = channel)', ...
                'Failed element', 'Channel phase centres', 'Boresight (nose)', 'Beam'}, 'Location', 'southoutside', ...
                'NumColumns', 5, 'AutoUpdate', 'off');
            xlabel(ax, 'Along the array, right (m)');  ylabel(ax, 'Forward (m)');  zlabel(ax, 'Up (m)');
            ax.DataAspectRatio = [1 1 1];
            H.geo = ax;
            % 2. element pattern: 3-D surface, or az and el cuts
            [H.elG3, H.elG2, H.surfEl, H.elAz, H.elEl, H.elAzL, H.elElL] = RadarAppExplorer.patternTab(H.tabElem);
            % 3. sine space
            ax = uiaxes(uigridlayout(H.tabUV, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            H.uvImg = imagesc(ax, [-1 1], [-1 1], zeros(2));
            ax.YDir = 'normal';  colormap(ax, parula(256));  H.uvCbar = colorbar(ax);
            th = linspace(0, 2*pi, 361);
            plot(ax, cos(th), sin(th), 'k-', 'LineWidth', 1.2);
            H.uvFree = plot(ax, NaN, NaN, 'k--', 'LineWidth', 1);
            H.uvGLv = plot(ax, NaN, NaN, 'r-', 'LineWidth', 1.5);
            H.uvGLi = plot(ax, NaN, NaN, ':', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.2);
            H.uvCmd = plot(ax, NaN, NaN, 'k+', 'MarkerSize', 14, 'LineWidth', 2);
            legend(ax, [H.uvCmd, H.uvGLv, H.uvGLi, H.uvFree], {'Beam (commanded)', 'Grating lobe (visible)', ...
                'Grating lobe (outside)', 'GL-free scan limit'}, 'Location', 'southoutside', 'NumColumns', 2, ...
                'AutoUpdate', 'off');
            xlabel(ax, 'u = cos(el) sin(az)');  ylabel(ax, 'v = sin(el)');
            ax.XLim = [-2.2 2.2];  ax.YLim = [-1.1 1.1];  ax.DataAspectRatio = [1 1 1];
            H.uv = ax;
            % 4. array pattern
            [H.arG3, H.arG2, H.surfArr, H.arAz, H.arEl, H.arAzL, H.arElL] = RadarAppExplorer.patternTab(H.tabArr);
            % 5. beam response: gains along azimuth (el = 0)
            ax = uiaxes(uigridlayout(H.tabBeam, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            H.aTx = plot(ax, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.4);
            H.aRx = plot(ax, NaN, NaN, '-', 'Color', [0.47 0.67 0.19], 'LineWidth', 1.2);
            H.aEl = plot(ax, NaN, NaN, '--', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2);
            H.aBeam = plot(ax, NaN, NaN, 'k-.');
            H.aTgt = plot(ax, NaN, NaN, 'o', 'MarkerSize', 7, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0]);
            legend(ax, [H.aTx, H.aRx, H.aEl, H.aBeam, H.aTgt], {'Transmit (whole array)', 'Receive (one full channel)', ...
                'Element', 'Beam centre', 'Targets at t_0'}, 'Location', 'southwest', 'AutoUpdate', 'off');
            xlabel(ax, 'Azimuth from the nose (°, + right)');  ylabel(ax, 'Gain (dBi)');
            H.aAx = ax;

            % ---------------- view "math": the numbers behind the plots (LaTeX labels)
            vm = app.addView('math');
            pm = uipanel(vm, 'Title', 'Math: the numbers behind the plots (selected target)', 'BackgroundColor', 'w');
            gm = uigridlayout(pm, [1 2], 'ColumnWidth', {'1x', '1x'}, 'ColumnSpacing', 24, 'Padding', [16 8 16 8], ...
                'BackgroundColor', 'w');
            for side = 1:2
                gc = uigridlayout(gm, [26 1], 'RowHeight', repmat({'fit'}, 1, 26), 'RowSpacing', 4, ...
                    'Padding', [0 0 0 0], 'Scrollable', 'on', 'BackgroundColor', 'w');
                for i = 1:26
                    lb(i) = uilabel(gc, 'Text', '', 'FontSize', 15, 'BackgroundColor', 'w'); %#ok<AGROW>
                end
                H.math{side} = lb;
            end

            % ---------------- cuts
            H.tabRange = uitab(app.L.bottom, 'Title', 'Range cut (matched-filter response)');
            H.tabDop   = uitab(app.L.bottom, 'Title', 'Doppler cut (Doppler filter response)');
            [H.rc, H.rcLine, H.rcTru, H.rcTxt, H.rcNoise, H.rcTruTxt, H.rcB, H.rcK, gr] = RadarAppExplorer.cutAxes(H.tabRange, 'Range');
            app.C.rcFold = app.cutToggle(gr);
            [H.dc, H.dcLine, H.dcTru, H.dcTxt, H.dcNoise, H.dcTruTxt, H.dcB, H.dcK, gd] = RadarAppExplorer.cutAxes(H.tabDop, 'Range rate (m/s)');
            app.C.dcFold = app.cutToggle(gd);
            % angle cut (Blaine 2026-12-06): response across steering angle + adapted pattern
            H.tabAng = uitab(app.L.bottom, 'Title', 'Angle cut (beamformer at the target cell)');
            ga = uigridlayout(H.tabAng, [2 1], 'RowHeight', {28, '1x'}, 'Padding', [4 2 4 4], 'RowSpacing', 2);
            gt = uigridlayout(ga, [1 2], 'ColumnWidth', {230, '1x'}, 'Padding', [0 0 0 0]);   % toggle | info
            app.C.angGroup = RadarAppExplorer.toggles(gt, '', {'Subarray view', 'Full ±90°'}, {'subarray', 'full'}, ...
                [110 110], {'Azimuths inside the subarrays'' 3-dB field of view (no grating lobes of the channel spacing)', ...
                'Every azimuth: the channels are 4 elements apart, so the target reappears at grating lobes'}, ...
                @(v) app.onControl('angSpan', v, false));
            H.acTxt = uilabel(gt, 'Text', '', 'FontSize', 10, 'FontColor', [0.2 0.2 0.2], 'WordWrap', 'on');
            ax = uiaxes(ga);
            ui.SignalChainAppBase.styleAxes(ax);
            yyaxis(ax, 'left');
            H.acLpr = patch(ax, 'Faces', 1:4, 'Vertices', NaN(4, 2), 'FaceColor', [0.93 0.69 0.13], 'FaceAlpha', 0.15, ...
                'EdgeColor', 'none', 'Visible', 'off');
            H.acNoise = plot(ax, [-90 90], [0 0], ':', 'Color', [0.5 0.5 0.5]);
            H.acScan = plot(ax, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.3);
            H.acTru = plot(ax, [NaN NaN], [NaN NaN], 'r--', 'LineWidth', 1.2);
            H.acFov = plot(ax, NaN, NaN, '-.', 'Color', [0.4 0.4 0.4], 'LineWidth', 1);
            H.acBeams = plot(ax, NaN, NaN, 'v', 'MarkerSize', 8, 'Color', [0.2 0.2 0.2], 'MarkerFaceColor', 'w');
            H.acSel = plot(ax, NaN, NaN, 'v', 'MarkerSize', 10, 'Color', [0.2 0.2 0.2], 'MarkerFaceColor', [0.2 0.2 0.2]);
            yyaxis(ax, 'right');
            H.acPat = plot(ax, NaN, NaN, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.1);
            yyaxis(ax, 'left');
            xlabel(ax, 'Steering azimuth from the nose (°, + right)');
            legend(ax, [H.acScan, H.acPat, H.acTru, H.acSel, H.acFov, H.acLpr], {'Output steered across azimuth', ...
                'Adapted pattern of the map''s beam', 'Target truth (CPI centre)', 'Map''s beam (▼ = output beams)', ...
                'Subarray field of view', 'JDL processing region'}, 'Location', 'southwest', 'AutoUpdate', 'off', 'FontSize', 9);
            H.ac = ax;
            app.L.bottom.SelectionChangedFcn = @(~, e) app.onBottomTab(e.NewValue);
            app.H = H;
            app.showView('scene');
        end

        function buildTargetPanel(app, k)
            % Sub-panel of target k: placement (range, azimuth offset, elevation) linked to its
            % ENU position at t = 0, velocity, acceleration, RCS, read-out, Remove.
            col = RadarAppExplorer.colTgt(k, :);
            sub = app.addSubSection(app.L.kin, sprintf('Target %d', k), true, k, col);
            g = sub.grid;
            tg = @(o) setf(o, 'target', k);
            gr = app.addRowGrid(g, {'1x', '1x'});                  % Align (left) | Remove (right)
            uibutton(gr, 'Text', 'Align velocity to heading', 'ButtonPushedFcn', @(~, ~) app.alignVelocity(k), ...
                'Tooltip', 'Turn the velocity onto the heading, same speed (no crab)');
            uibutton(gr, 'Text', sprintf('Remove target %d', k), 'ButtonPushedFcn', @(~, ~) app.removeTarget(k));
            km = struct('scale', 1e3, 'fmt', '%.1f', 'dist', true);
            pos = @(lo, hi, d) struct('min', lo, 'max', hi, 'step', 100, 'desc', d);
            app.addSlider(g, 'range_m', 'Range from the ownship (%s)', tg(setf(km, 'lim', [0.1 400], 'box', [0.1 1000])));
            app.addSlider(g, 'az_deg', 'Azimuth from the ownship heading θ (°, + right)', tg(struct('fmt', '%.1f', 'lim', [-90 90])));
            app.addSlider(g, 'el_deg', 'Elevation from the ownship pitch φ (°)', tg(struct('fmt', '%.1f', 'lim', [-45 45])));
            app.addSlider(g, 'posE_m', 'Position East (%s)', tg(setf(km, 'lim', [-300 300], 'box', [-1000 1000], ...
                'row', pos(-1e6, 1e6, 'East at t = 0; updates range, azimuth offset and elevation'))));
            app.addSlider(g, 'posN_m', 'Position North (%s)', tg(setf(km, 'lim', [-300 300], 'box', [-1000 1000], ...
                'row', pos(-1e6, 1e6, 'North at t = 0; updates range, azimuth offset and elevation'))));
            app.addSlider(g, 'posU_m', 'Position Up (%s)', tg(setf(km, 'lim', [0 30], 'box', [-100 100], ...
                'row', pos(-1e5, 1e5, 'Up at t = 0; updates range, azimuth offset and elevation'))));
            vel = struct('fmt', '%.0f', 'lim', [-1000 1000]);
            acc = struct('fmt', '%.1f', 'lim', [-50 50]);
            app.addSlider(g, 'vE_mps', 'Velocity East (m/s)', tg(vel));
            app.addSlider(g, 'vN_mps', 'Velocity North (m/s)', tg(vel));
            app.addSlider(g, 'vU_mps', 'Velocity Up (m/s)', tg(setf(vel, 'lim', [-300 300])));
            app.addSlider(g, 'heading_deg', 'Heading θ from true North (°, +90 = East)', tg(struct('fmt', '%.1f')));
            app.addSlider(g, 'pitch_deg', 'Pitch φ above the North-East plane (°)', tg(struct('fmt', '%.1f', 'lim', [-45 45])));
            app.addSlider(g, 'aE_mps2', 'Acceleration East (m/s²)', tg(acc));
            app.addSlider(g, 'aN_mps2', 'Acceleration North (m/s²)', tg(acc));
            app.addSlider(g, 'aU_mps2', 'Acceleration Up (m/s²)', tg(acc));
            app.addSlider(g, 'rcs_dbsm', 'RCS (dBsm)', tg(struct('fmt', '%.1f', 'lim', [-20 50])));
            app.addDropdown(g, 'swerling', 'Swerling model', {'0 (nonfluctuating)', '1', '2', '3', '4'}, {0, 1, 2, 3, 4}, ...
                struct('target', k));
            gr = app.addRowGrid(g, {'1x'});
            uibutton(gr, 'Text', 'Randomize RCS draw', 'ButtonPushedFcn', @(~, ~) app.randomizeRcs(k), ...
                'Tooltip', 'New Swerling fluctuation draw for this target (one per CPI); noise and other targets unchanged');
            app.RoTgt{k} = app.addReadout(g, 7);
            app.TgtSub(k) = sub;
        end

        function onBottomTab(app, tab)
            if tab == app.H.tabAng && app.Stale.angle, app.drawAngleCut(); end
        end

        function bg = cutToggle(app, g)
            % Folded | Unfolded for both cuts (one parameter, a toggle in each tab).
            bg = RadarAppExplorer.toggles(g, '', {'Folded', 'Unfolded'}, {'folded', 'unfolded'}, [86 86], ...
                {'One unambiguous interval: 0 ... R_unamb, ±PRF/2 as range rate', ...
                 'Repeated over every ambiguity interval of the extents of interest (Signal processing panel), trimmed to them'}, ...
                @(v) app.onControl('cutFold', v, false));
            uilabel(g, 'Text', 'Dashed: ambiguity-interval edges; k = range fold, m = Doppler fold', 'FontSize', 10, ...
                'FontColor', [0.35 0.35 0.35]);
        end

    end

    methods (Static, Access = private)
        function fillMath(lb, L)
            % Put the rows of L ({'h', heading} or {'m', LaTeX math}) into the labels lb.
            for i = 1:numel(lb)
                if i > size(L, 1)
                    set(lb(i), 'Interpreter', 'none', 'Text', '');
                elseif L{i, 1} == 'h'
                    set(lb(i), 'Interpreter', 'none', 'FontWeight', 'bold', 'FontSize', 14, ...
                        'FontColor', [0.1 0.3 0.6], 'Text', L{i, 2});
                else
                    set(lb(i), 'Interpreter', 'latex', 'FontWeight', 'normal', 'FontSize', 14, ...
                        'FontColor', [0.1 0.1 0.1], 'Text', ['$' L{i, 2} '$']);
                end
            end
        end

        function g = cell3(T)
            g = uigridlayout(T, [1 3], 'ColumnWidth', {'1x', '1x', 80}, 'RowHeight', {0}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 2, 'ColumnSpacing', 6);
            g.UserData = 0;
        end

        function bg = toggles(T, title, labels, data, widths, tips, cb)
            % A titled row of mutually exclusive toggle buttons; cb(value) on a change.
            bg = uibuttongroup(T, 'Title', title, 'FontSize', 10, ...
                'SelectionChangedFcn', @(~, e) cb(e.NewValue.UserData));
            x = 6;  y = 6;
            if isempty(title), bg.BorderType = 'none'; x = 0; y = 3; end
            for k = 1:numel(labels)
                uitogglebutton(bg, 'Text', labels{k}, 'Position', [x y widths(k) 24], 'UserData', data{k}, ...
                    'Tooltip', tips{k});
                x = x + widths(k) + 4;
            end
        end

        function selectToggle(bg, value)
            b = findobj(bg.Children, 'UserData', value);
            if ~isempty(b) && bg.SelectedObject ~= b, bg.SelectedObject = b; end
        end

        function [ax, ln, tru, txt, nf, truTxt, bnd, lab, gt] = cutAxes(tab, xl)
            % A cut tab: a row for the Folded | Unfolded toggle (gt), then the axes. bnd = ambiguity
            % edges (light dashed), lab = fold labels.
            g = uigridlayout(tab, [2 1], 'RowHeight', {28, '1x'}, 'Padding', [4 2 4 4], 'RowSpacing', 2);
            gt = uigridlayout(g, [1 2], 'ColumnWidth', {190, '1x'}, 'Padding', [0 0 0 0]);
            ax = uiaxes(g);
            ui.SignalChainAppBase.styleAxes(ax);
            ln = plot(ax, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.2);
            nf = plot(ax, [-1e9 1e9], [0 0], ':', 'Color', [0.5 0.5 0.5]);       % noise floor
            tru = plot(ax, [NaN NaN], [NaN NaN], 'r--', 'LineWidth', 1.2);
            xlabel(ax, xl);  ylabel(ax, 'dB (noise = 0 dB)');
            txt = text(ax, 0.01, 0.98, '', 'Units', 'normalized', 'FontSize', 10, 'FontWeight', 'bold', ...
                'VerticalAlignment', 'top');
            truTxt = text(ax, 0.99, 0.98, 'red dashed: truth (folded, CPI centre)', 'Units', 'normalized', 'FontSize', 9, ...
                'Color', [0.8 0 0], 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
            bnd = plot(ax, NaN, NaN, '--', 'Color', [0.55 0.55 0.55], 'LineWidth', 1);
            for i = 1:24
                lab(i) = text(ax, NaN, NaN, '', 'FontSize', 9, 'Color', [0.4 0.4 0.4], 'HorizontalAlignment', 'center', ...
                    'VerticalAlignment', 'bottom', 'Visible', 'off'); %#ok<AGROW>
            end
        end

        function [g3, g2, surf3, axAz, axEl, lnAz, lnEl] = patternTab(tab)
            % A pattern tab: a 3-D surface (g3) or azimuth and elevation cuts (g2) in one cell.
            G = uigridlayout(tab, [1 1], 'Padding', [4 4 4 4]);
            g3 = uigridlayout(G, [1 1], 'Padding', [0 0 0 0]);  g3.Layout.Row = 1;  g3.Layout.Column = 1;
            surf3 = ui.PatternSurface3D(uiaxes(g3));
            ax3 = surf3.Ax;                                    % show the box with grid and minor grid
            axis(ax3, 'on');
            set(ax3, 'XGrid', 'on', 'YGrid', 'on', 'ZGrid', 'on', 'XMinorGrid', 'on', 'YMinorGrid', 'on', ...
                'ZMinorGrid', 'on', 'XTickLabel', [], 'YTickLabel', [], 'ZTickLabel', [], 'Box', 'on');
            g2 = uigridlayout(G, [2 1], 'Padding', [0 0 0 0], 'RowSpacing', 6, 'Visible', 'off');
            g2.Layout.Row = 1;  g2.Layout.Column = 1;
            axAz = ui.SignalChainAppBase.styleAxes(uiaxes(g2));
            axEl = ui.SignalChainAppBase.styleAxes(uiaxes(g2));
            lnAz = plot(axAz, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.3);
            lnEl = plot(axEl, NaN, NaN, '-', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.3);
            xlabel(axAz, 'Azimuth (°)');  xlabel(axEl, 'Elevation (°)');
            set([axAz, axEl], 'XTick', -180:45:180);
        end

        function [Z, yd, xd] = maxPool(A, y, x, nyMax, nxMax)
            % Shrink A (rows along y, columns along x) to at most nyMax x nxMax by taking the
            % maximum of each block, so peaks survive; yd, xd = block centres.
            qy = max(1, ceil(size(A, 1) / nyMax));  qx = max(1, ceil(size(A, 2) / nxMax));
            ny = ceil(size(A, 1) / qy);  nx = ceil(size(A, 2) / qx);
            B = -Inf(ny * qy, nx * qx);  B(1:size(A,1), 1:size(A,2)) = A;
            Z = max(max(reshape(B, qy, ny, qx, nx), [], 1), [], 3);
            Z = reshape(Z, ny, nx);
            yd = RadarAppExplorer.blockCentres(y(:), qy, ny);
            xd = RadarAppExplorer.blockCentres(x(:), qx, nx).';
        end

        function c = blockCentres(v, q, n)
            idx = min((0:n-1).' * q + (q + 1)/2, numel(v));
            c = interp1(1:numel(v), v, idx);
        end

        function [X, Y] = edgeLines(bR, bD, xl, yl)
            % Dashed edges of the ambiguity intervals: y = bR across, x = bD up (one NaN-separated line).
            X = [reshape([repmat(xl, numel(bR), 1), NaN(numel(bR), 1)].', 1, []), ...
                 reshape([bD(:), bD(:), NaN(numel(bD), 1)].', 1, [])];
            Y = [reshape([bR(:), bR(:), NaN(numel(bR), 1)].', 1, []), ...
                 reshape([repmat(yl, numel(bD), 1), NaN(numel(bD), 1)].', 1, [])];
            if isempty(X), X = NaN; Y = NaN; end
        end

        function [V, F] = edgePlanes(bR, bD, xl, yl, zl)
            % Vertical planes through the ambiguity edges (3-D map): y = bR and x = bD, from zl(1) to zl(2).
            V = zeros(0, 3);
            for b = bR(:).', V = [V; xl(1) b zl(1); xl(2) b zl(1); xl(2) b zl(2); xl(1) b zl(2)]; end %#ok<AGROW>
            for b = bD(:).', V = [V; b yl(1) zl(1); b yl(2) zl(1); b yl(2) zl(2); b yl(1) zl(2)]; end %#ok<AGROW>
            F = reshape(1:size(V, 1), 4, []).';
            if isempty(F), V = NaN(4, 3); F = zeros(0, 4); end
        end

        function lim = sceneLimits(objs, tEnd)
            % Box (m) around every object's track over 0 ... tEnd s, padded 10 km, ground up.
            t = linspace(0, tEnd, 31).';
            P = [];
            for o = 1:numel(objs), P = [P; core.scene.propagate(objs{o}, t)]; end %#ok<AGROW>
            pad = 10e3;
            lim = [min(P(:,1)) - pad, max(P(:,1)) + pad; min(P(:,2)) - pad, max(P(:,2)) + pad; ...
                   0, max(max(P(:,3)) + pad, pad)];
        end

        function yl = valLim(y, lin)
            % y-limits for a cut: linear 0 ... nice(1.1 max); dB from the floor to the peak, 5 dB steps
            hi = max(y(:));
            if lin, yl = [0, ui.SignalChainAppBase.niceUp(1.1 * max(hi, eps))]; return, end
            lo = max(min(median(y(:)) - 10, hi - 20), hi - 70);   % noise-free: peak - 70
            yl = 5 * [floor(lo / 5), ceil((hi + 3) / 5)];
        end

        function [X, Y] = vlines(x, h)
            % vertical lines at x from -h to h, as one NaN-separated line
            X = reshape([x(:) x(:) NaN(numel(x), 1)].', 1, []);
            Y = repmat([-h h NaN], 1, numel(x));
        end
    end
end

function s = upper1(s)
s(1) = upper(s(1));
end

function o = setf(o, varargin)
for k = 1:2:numel(varargin), o.(varargin{k}) = varargin{k+1}; end
end
