classdef DopplerFilterExplorer < ui.SignalChainAppBase
    %DOPPLERFILTEREXPLORER  Doppler filtering of an IQ datacube made by a target motion model.
    %
    %   app = DopplerFilterExplorer();                 % open the window
    %   app = DopplerFilterExplorer('Visible','off');  % headless (tests, scripts)
    %
    %   An ownship and targets move in East-North-Up (states set at t = 0). The scene-time
    %   slider moves them to t0, where one CPI starts. Pulse by pulse across the CPI the motion
    %   model gives each target's range, range rate and angle, which build the baseband IQ
    %   datacube [range sample x pulse x channel]. Pulse compression (fast time) and Doppler
    %   filtering (slow time) can each be switched off to see what the other one does.
    %
    %   Layout (ui.SignalChainAppBase)
    %     top      scene time t0, stage switches, max / mean over channels, plot dimension
    %              (2D / 3D) and plot scale (dB / linear) for every plot that has both,
    %              main-figure selector, update time, Reset
    %     left     Simulation | Antenna | Waveform | Signal processing | Kinematics; opening a
    %              section shows its figures: Simulation and Kinematics -> scene and datacube,
    %              Waveform and Signal processing -> the pulse, Antenna -> antenna patterns
    %     main     scene: scenario (3-D ENU, km) | range-rate x range map (dB, noise = 0 dB)
    %              pulse: s(t), f(t), spectrum, tapers;  antenna: tabs Array geometry |
    %              Element pattern | Sine space (u-v) | Array pattern, beside the gains along azimuth
    %     bottom   tabs: range cut (matched-filter response) | Doppler cut (filter response)
    %
    %   Public API (besides setParam / setParams / snapshot / close):
    %     app.setTarget(k, name, value)   one field of target k (core.scene.targetSchema)
    %     app.addTarget()                 a new target in the beam, 5 km beyond the selected one
    %     app.removeTarget(k)             app.selectTarget(k)
    %     app.showFigures(v)              'scene' | 'waveform' | 'antenna'
    %     app.showTab(name)               'range' | 'doppler' | 'geometry' | 'element' | 'uv' | 'array'
    %     app.randomizeRcs()              new Swerling draw;  app.newNoise()
    %     r = app.result()                the cached stages (cfg, truth, X, Y, Z, P, meas, ...)
    %     ms = app.timeParamUpdates(name, values)   ms per update including rendering

    properties (SetAccess = private)
        Sel = 1                 % selected target (0 = none)
        Nat = struct()          % natural axis limits (to keep the user's zoom)
        LegN = -1               % number of targets in the scene legend
        Timing = struct('total', 0)
        Stale = struct('waveform', true, 'antenna', true)
        MapMode = ''            % '2D' or '3D' as currently drawn
        LastLook = ''           % plot dimension + scale the side views were last drawn with
    end

    properties (Constant, Access = private)
        colOwn = [0.85 0.33 0.10]
        colTgt = [0.00 0.45 0.74; 0.47 0.67 0.19; 0.49 0.18 0.56; 0.30 0.75 0.93; ...
                  0.64 0.08 0.18; 0.93 0.69 0.13; 0.40 0.40 0.40; 0.55 0.35 0.15]
        maxT = 8
        tSpan = 30              % s, end of the scene-time slider
    end

    methods
        function app = DopplerFilterExplorer(varargin)
            vis = 'on';
            for k = 1:2:numel(varargin)
                if strcmpi(varargin{k}, 'Visible'), vis = varargin{k+1}; end
            end
            app.Headless = strcmpi(vis, 'off');
            app.P = core.doppler.defaultParams();
            app.buildUI(vis);
            app.applyParams(app.P, {'all'});
        end

        function setTarget(app, k, name, value)
            T = app.P.targets;
            if k < 1 || k > numel(T), error('doppler:badParam', 'No target %d', k); end
            T(k).(name) = value;
            app.Sel = k;
            app.setParams(struct('targets', T));
        end

        function addTarget(app)
            T = app.P.targets;
            if numel(T) >= DopplerFilterExplorer.maxT, return, end
            if isempty(T)
                t = core.scene.makeTarget();
            else
                t = T(max(app.Sel, 1));                    % same kinematics, in the beam centre
                t.azOffset_deg = 0;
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
            app.syncControls();
            app.redraw(4);
        end



        function showFigures(app, v)
            app.showView(v);
        end

        function showTab(app, name)
            switch lower(name)
                case 'range',    app.L.bottom.SelectedTab = app.H.tabRange;
                case 'doppler',  app.L.bottom.SelectedTab = app.H.tabDop;
                case 'geometry', app.H.antTabs.SelectedTab = app.H.tabGeo;
                case 'element',  app.H.antTabs.SelectedTab = app.H.tabElem;
                case 'uv',       app.H.antTabs.SelectedTab = app.H.tabUV;
                case 'array',    app.H.antTabs.SelectedTab = app.H.tabArr;
                otherwise, error('doppler:badParam', 'Unknown tab "%s"', name);
            end
        end

        function randomizeRcs(app)
            app.setParam('rcsSeed', randi(1e6));
        end

        function newNoise(app)
            app.setParam('seed', mod(app.P.seed, 1e6) + 1);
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
                cfg = core.doppler.config(newP);
            catch ME
                app.Shown = struct();          % put every control back at the accepted value
                app.syncControls();
                app.reportError(ME);
                return
            end
            level = app.levelOf(changed, newP);
            c = app.Cache;
            tAll = tic;  tm = struct('cube', 0, 'pc', 0, 'df', 0, 'map', 0);
            if level <= 1
                t = tic;
                c.sc = core.scene.trajectory(cfg);
                [c.X, c.gen] = core.scene.dataCube(cfg, c.sc);
                c.truth = core.scene.truth(cfg, c.sc, c.gen);
                tm.cube = 1e3 * toc(t);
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
            end
            t = tic;
            c.P = core.doppler.combineChannels(c.Z, cfg.sp.chanView, cfg.sp.chanSel);
            c.meas = core.doppler.measure(cfg, c.P, c.truth);
            tm.map = 1e3 * toc(t);
            c.cfg = cfg;
            app.Cache = c;
            app.P = cfg.p;
            K = numel(app.P.targets);
            app.Sel = min(max(app.Sel, double(K > 0)), K);
            tm.compute = 1e3 * toc(tAll);
            app.syncControls();
            app.refreshEnable();
            t = tic;
            app.redraw(level);
            tm.draw = 1e3 * toc(t);
            tm.total = tm.compute + tm.draw;
            tm.level = level;
            app.Timing = tm;
            app.drawStatus();
        end

        function level = levelOf(app, changed, newP)
            % 1 = everything (scene, cube), 2 = from pulse compression, 3 = from Doppler
            % filtering, 4 = map and display only.
            if ~isfield(app.Cache, 'X') || any(strcmp(changed, 'all')), level = 1; return, end
            level = 4;
            for k = 1:numel(changed)
                switch changed{k}
                    case {'chanView', 'chanSel', 'distUnit', 'plotDim', 'plotScale'}, lv = 4;
                    case {'dfOn', 'dfTaper', 'dopFftStep'},             lv = 3;
                    case {'pcOn', 'pcTaper'}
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
            if isTarget, S = core.scene.targetSchema(); else, S = core.doppler.paramSchema(); end
        end

        function k = selectedTarget(app)
            k = app.Sel;
        end

        function onControl(app, key, v, ~)
            if startsWith(key, 't_')
                if app.Sel > 0, app.setTarget(app.Sel, key(3:end), v); end
                return
            end
            switch key
                case 'numElem'                 % keep the channels an exact divisor of the elements
                    v = round(v);  d = divs(v);
                    app.setParams(struct('numElem', v, 'numChan', max(d(d <= app.P.numChan))));
                case 'numChan'
                    d = divs(app.P.numElem);
                    [~, i] = min(abs(d - v));
                    app.setParams(struct('numChan', d(i)));
                case 'lambda'
                    app.setParam('fc_hz', 299792458 / v);
                otherwise
                    app.setParam(key, v);
            end
        end

        function onViewShown(app, name)
            DopplerFilterExplorer.selectToggle(app.C.figGroup, name);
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
            K = numel(p.targets);
            ui.SignalChainAppBase.sset(app.C.addBtn, 'Enable', K < DopplerFilterExplorer.maxT);
            ui.SignalChainAppBase.sset(app.C.remBtn, 'Enable', K > 0);
            items = arrayfun(@(k) sprintf('Target %d', k), 1:K, 'UniformOutput', false);
            if K == 0, items = {'(no targets)'}; end
            if ~isequal(app.C.tgtSel.Items, items)
                set(app.C.tgtSel, 'Items', items, 'ItemsData', num2cell(1:max(K, 1)));
            end
            ui.SignalChainAppBase.sset(app.C.tgtSel, 'Value', max(app.Sel, 1), 'Enable', K > 0);
            DopplerFilterExplorer.selectToggle(app.C.viewGroup, p.chanView);
            DopplerFilterExplorer.selectToggle(app.C.dimGroup, p.plotDim);
            DopplerFilterExplorer.selectToggle(app.C.scaleGroup, p.plotScale);
            ui.SignalChainAppBase.sset(app.C.lambda, 'Value', 299792458 / p.fc_hz);
            % range slider in the display unit
            s = app.Spec.t_range_m;  du = app.distU();
            if s.scale ~= du
                s.scale = du;  s.lim = [0.1 400] * 1000 / du;
                s.sl.Limits = s.lim;  s.sl.MajorTicks = s.lim;
                s.sl.MajorTickLabels = arrayfun(@(v) sprintf('%.0f', v), s.lim, 'UniformOutput', false);
                s.ed.Limits = [0.1 1000] * 1000 / du;
                s.lbl.Text = sprintf('Range at t = 0 (%s)', p.distUnit);
                app.Spec.t_range_m = s;
                if isfield(app.Shown, 't_range_m'), app.Shown = rmfield(app.Shown, 't_range_m'); end
                app.syncControls();
            end
        end

        function d = distU(app)
            if strcmp(app.P.distUnit, 'nmi'), d = 1852; else, d = 1000; end
        end
    end

    % ====================================================================== drawing
    methods (Access = private)
        function redraw(app, level)
            if level <= 1, app.drawScene(); end
            app.drawMap();
            app.drawCuts();
            app.drawReadouts();
            look = [app.P.plotDim app.P.plotScale];
            if level <= 3 || ~strcmp(look, app.LastLook), app.Stale.waveform = true; end   % pulse and tapers
            if level <= 1 || ~strcmp(look, app.LastLook), app.Stale.antenna = true; end
            app.LastLook = look;
            if isfield(app.Stale, app.ActiveView) && app.Stale.(app.ActiveView)
                app.drawView(app.ActiveView);
            end
        end

        function drawView(app, name)
            switch name
                case 'waveform', app.drawWaveform();
                case 'antenna',  app.drawAntenna();
            end
            app.Stale.(name) = false;
        end

        function drawScene(app)
            cfg = app.Cache.cfg;  H = app.H;  ax = H.scene;
            t0 = cfg.sim.t0_s;  K = numel(cfg.tgt);
            objs = [{cfg.own}, num2cell(cfg.tgt(:).')];
            if ~isfield(app.Nat, 'sceneKey') || ~isequal(app.Nat.sceneKey, app.sceneKey(cfg))
                app.Nat.sceneKey = app.sceneKey(cfg);
                app.Nat.scene = DopplerFilterExplorer.sceneLimits(objs, DopplerFilterExplorer.tSpan);
            end
            lim = app.Nat.scene;
            xl = lim(1,:);  yl = lim(2,:);  zl = lim(3,:);
            arrow = 0.07 * max(diff(xl), diff(yl));
            tt = unique([0:0.2:t0, t0]).';
            po = core.scene.propagate(cfg.own, t0) / 1e3;
            for o = 1:1 + DopplerFilterExplorer.maxT
                on = o <= 1 + K;
                hs = [H.trk(o), H.cpi(o), H.mk(o), H.vel(o), H.drop(o)];
                if o > 1, hs = [hs, H.los(o)]; end %#ok<AGROW>
                set(hs, 'Visible', on);
                if ~on, continue, end
                obj = objs{o};  col = app.objColor(o);
                pos = core.scene.propagate(obj, tt) / 1e3;
                [p1, v1] = core.scene.propagate(obj, t0);  p1 = p1 / 1e3;
                cp = core.scene.propagate(obj, t0 + cfg.wave.t_pulse_s) / 1e3;
                f = linspace(0, 1, size(pos, 1)).';
                light = col + 0.8 * (1 - col);
                set(H.trk(o), 'XData', pos(:,1), 'YData', pos(:,2), 'ZData', pos(:,3), ...
                    'CData', (1 - f) .* light + f .* col);
                set(H.cpi(o), 'XData', cp(:,1), 'YData', cp(:,2), 'ZData', cp(:,3));
                set(H.mk(o), 'XData', p1(1), 'YData', p1(2), 'ZData', p1(3));
                sp = norm(v1);  u = v1 / max(sp, eps) * arrow * (sp > 1e-3);
                set(H.vel(o), 'XData', p1(1), 'YData', p1(2), 'ZData', p1(3), 'UData', u(1), 'VData', u(2), 'WData', u(3));
                set(H.drop(o), 'XData', [p1(1) p1(1) NaN p1(1) p1(1) NaN p1(1) xl(1)], ...
                    'YData', [p1(2) p1(2) NaN p1(2) yl(1) NaN p1(2) p1(2)], ...
                    'ZData', [p1(3) zl(1) NaN zl(1) zl(1) NaN zl(1) zl(1)]);
                if o > 1
                    set(H.los(o), 'XData', [po(1) p1(1)], 'YData', [po(2) p1(2)], 'ZData', [po(3) p1(3)]);
                end
            end
            % beam centre line from the ownship, as long as the farthest target (or 60 km)
            [h, pt] = core.scene.attitude(cfg.own.vel0 + t0 * cfg.own.acc0, cfg.own.heading0_deg);
            [bx, by] = core.scene.bodyAxes(h, pt);
            bdir = sind(cfg.ant.beamAz_deg) * bx + cosd(cfg.ant.beamAz_deg) * by;
            Rb = 60;  if K > 0, Rb = 1.1 * max([cfg.tgt.range0_m]) / 1e3; end
            set(H.beam, 'XData', po(1) + [0 Rb*bdir(1)], 'YData', po(2) + [0 Rb*bdir(2)], 'ZData', po(3) + [0 Rb*bdir(3)]);
            app.keepOrSetLimits3(ax, 'sceneAx', xl, yl, zl);
            if app.LegN ~= K
                names = [{'Ownship'}, arrayfun(@(k) sprintf('Target %d', k), 1:K, 'UniformOutput', false), {'Beam centre'}];
                legend(ax, [H.mk(1:1+K), H.beam], names, 'Location', 'northeast', 'AutoUpdate', 'off');
                app.LegN = K;
            end
            ui.SignalChainAppBase.sset(H.sceneTxt, 'String', sprintf('t_0 = %.1f s (CPI start); tracks drawn from t = 0', t0));
        end

        function drawMap(app)
            % x = range rate (or pulse n), y = range from 0 at the bottom; image (2D) or surface
            % (3D), in dB or linear power (noise = 0 dB = 1)
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  H = app.H;  du = app.distU();
            lin = strcmp(app.P.plotScale, 'linear');
            Pdb = 10*log10(max(c.P, 1e-30));                      % [range sample x Doppler bin]
            if lin, V = c.P; else, V = Pdb; end
            y = w.range_m / du;
            if sp.dfOn
                x = flipud(sp.rdot_mps);  img = V(:, end:-1:1);    % range rate ascending
                xlab = 'Range rate (m/s, folded; + opening)';
            else
                x = (0:w.N-1).';  img = V;
                xlab = 'Pulse n (slow time)';
            end
            if lin
                lo = 0;  hi = max(V(:)) * 1.05;  zlab = 'Power (linear, noise = 1)';
            else
                lo = 5 * floor((median(Pdb(:)) - 3) / 5);  hi = 5 * ceil((max(max(Pdb(:)), lo + 15) + 1) / 5);
                zlab = 'dB (noise power = 0 dB per channel)';
            end
            ui.SignalChainAppBase.sset(H.map, 'CLim', [lo hi]);       % dB: 5 dB steps, fewer re-layouts
            ui.SignalChainAppBase.sset(H.cbar.Label, 'String', zlab);
            ui.SignalChainAppBase.sset(H.map.ZLabel, 'String', zlab);
            is3 = strcmp(app.P.plotDim, '3D');
            if is3
                [Zd, yd, xd] = DopplerFilterExplorer.maxPool(img, y, x, 400, 256);   % fewer points, peaks kept
                set(H.surf, 'XData', xd, 'YData', yd, 'ZData', Zd, 'CData', Zd, 'Visible', 'on');
                set(H.img, 'Visible', 'off');
            else
                set(H.img, 'XData', [x(1) x(end)], 'YData', [y(1) y(end)], 'CData', img, 'Visible', 'on');
                set(H.surf, 'Visible', 'off');
            end
            if ~strcmp(app.MapMode, app.P.plotDim)
                if is3, view(H.map, -35, 35); else, view(H.map, 2); end
                app.MapMode = app.P.plotDim;
                if isfield(app.Nat, 'map'), app.Nat = rmfield(app.Nat, 'map'); end
            end
            dx = (x(end) - x(1)) / max(numel(x) - 1, 1);
            xl = [x(1) - dx/2, x(end) + dx/2];
            yu = w.Runamb_m / du;
            app.keepOrSetLimits(H.map, 'map', xl, [0, 1.03 * yu]);
            zt = hi * is3;                                             % overlays float above a surface
            ui.SignalChainAppBase.sset(H.map, 'ZLim', [lo, hi + 0.02 * (hi - lo)]);
            set(H.ecl, 'XData', xl([1 2 2 1]), 'YData', [0 0 1 1] * w.blank_m/du, 'ZData', lo * [1 1 1 1] * is3, ...
                'Visible', cfg.sim.eclipseOn);
            set(H.runamb, 'XData', xl, 'YData', [yu yu], 'ZData', [zt zt]);
            set(H.runambTxt, 'Position', [xl(1), yu, zt], 'String', sprintf(' R_{unamb} = %.1f %s', yu, app.P.distUnit));
            tc = [1 1 1] * ~is3;                                       % truth squares: white on the image, black over a surface
            set([H.truMk, H.legTru], 'Color', tc);
            set([H.runamb, H.runambTxt], 'Color', tc);
            K = numel(c.truth);
            for k = 1:DopplerFilterExplorer.maxT
                on = k <= K;
                set([H.truMk(k), H.measMk(k), H.tgtTxt(k)], 'Visible', on);
                if ~on, continue, end
                t = c.truth(k);  m = c.meas(k);
                if sp.dfOn, xt = t.Rdot_fold_mps; xm = m.Rdot_mps; else, xt = (w.N-1)/2; xm = xt; end
                if lin, pk = 10^(m.peak_db/10); else, pk = m.peak_db; end
                zk = is3 * (max(pk, lo) + 0.03 * (hi - lo));
                set(H.truMk(k), 'XData', xt, 'YData', t.R_fold_m/du, 'ZData', zk, 'LineWidth', 1.5 + (k == app.Sel));
                set(H.measMk(k), 'XData', xm, 'YData', m.R_m/du, 'ZData', zk);
                set(H.tgtTxt(k), 'Position', [xt, t.R_fold_m/du, zk]);
            end
            ui.SignalChainAppBase.sset(H.map.XLabel, 'String', xlab);
            ui.SignalChainAppBase.sset(H.map.YLabel, 'String', sprintf('Range (%s)', app.P.distUnit));
            onoff = {'off', 'on'};
            ui.SignalChainAppBase.sset(H.map.Title, 'String', sprintf('%s over %d channels   |   pulse compression %s, Doppler filtering %s', ...
                upper1(cfg.sp.chanView), cfg.ant.numChan, onoff{cfg.sp.pcOn + 1}, onoff{cfg.sp.dfOn + 1}));
        end

        function drawCuts(app)
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  H = app.H;  du = app.distU();
            lin = strcmp(app.P.plotScale, 'linear');
            if lin, V = c.P; ylab = 'Power (linear, noise = 1)'; nf = 1;
            else, V = 10*log10(max(c.P, 1e-30)); ylab = 'dB (noise = 0 dB)'; nf = 0; end
            if app.Sel > 0
                m = c.meas(app.Sel);  t = c.truth(app.Sel);  row = m.peakRow;  col = m.peakCol;
                lbl = sprintf('Target %d', app.Sel);
            else
                [~, i] = max(c.P(:));  [row, col] = ind2sub(size(c.P), i);  t = [];  lbl = 'map peak';
            end
            set([H.rcNoise, H.dcNoise], 'YData', [nf nf]);
            ui.SignalChainAppBase.sset(H.rc.YLabel, 'String', ylab);
            ui.SignalChainAppBase.sset(H.dc.YLabel, 'String', ylab);
            % range cut through the target's Doppler bin (or pulse): the matched-filter response
            x = w.range_m / du;
            set(H.rcLine, 'XData', x, 'YData', V(:, col));
            if sp.dfOn
                sl = sprintf('Doppler bin f_d = %+.1f Hz (%+.2f m/s)', sp.fd_hz(col), sp.rdot_mps(col));
            else
                sl = sprintf('pulse n = %d', col - 1);
            end
            if sp.pcOn, what = 'matched-filter output'; else, what = 'raw echo (no pulse compression)'; end
            ui.SignalChainAppBase.sset(H.rcTxt, 'String', sprintf('%s through %s at %s', what, lbl, sl));
            ui.SignalChainAppBase.sset(H.rc.XLabel, 'String', sprintf('Range (%s)', app.P.distUnit));
            app.keepOrSetLimits(H.rc, 'rc', [0 w.Runamb_m/du], DopplerFilterExplorer.valLim(V(:, col), lin));
            % Doppler cut through the target's range sample: the Doppler filter response
            if sp.dfOn, xd = sp.rdot_mps; xlab = 'Range rate (m/s, folded; + opening)';
            else, xd = (0:w.N-1).'; xlab = 'Pulse n (slow time)'; end
            set(H.dcLine, 'XData', xd, 'YData', V(row, :));
            if sp.dfOn, what = 'Doppler filter bank output'; else, what = 'slow-time samples (no Doppler filtering)'; end
            ui.SignalChainAppBase.sset(H.dcTxt, 'String', sprintf('%s through %s at range %.2f %s', what, lbl, x(row), app.P.distUnit));
            ui.SignalChainAppBase.sset(H.dc.XLabel, 'String', xlab);
            app.keepOrSetLimits(H.dc, 'dc', sort([xd(1) xd(end)]), DopplerFilterExplorer.valLim(V(row, :), lin));
            if isempty(t)
                set([H.rcTru, H.dcTru], 'Visible', 'off');
            else
                set(H.rcTru, 'XData', t.R_fold_m/du * [1 1], 'YData', H.rc.YLim, 'Visible', 'on');
                if sp.dfOn
                    set(H.dcTru, 'XData', t.Rdot_fold_mps * [1 1], 'YData', H.dc.YLim, 'Visible', 'on');
                else
                    set(H.dcTru, 'Visible', 'off');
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
            H.wAx(1).XLim = [0 Tus];  H.wAx(1).YLim = [-1.2 1.2];
            H.wAx(1).Title.String = sprintf('Transmitted pulse (T = %.1f µs, B = %.2f MHz, BT = %.0f)', ...
                Tus, Bm, w.bw_hz * w.T_s);
            if strcmp(w.modulation, 'PhaseCode')
                set(H.wFi, 'XData', t, 'YData', wf.phase_deg);
                H.wAx(2).YLim = [-200 200];  H.wAx(2).YLabel.String = 'Chip phase (deg)';
                H.wAx(2).Title.String = 'Phase φ(t) of the code';
            else
                set(H.wFi, 'XData', t, 'YData', wf.finst_hz / 1e6);
                H.wAx(2).YLim = [-0.6 0.6] * Bm;  H.wAx(2).YLabel.String = 'f (MHz)';
                H.wAx(2).Title.String = 'Instantaneous frequency f(t)';
            end
            H.wAx(2).XLim = [0 Tus];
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
            H.wAx(3).XLim = [-1 1] * Bm;  H.wAx(3).YLim = yl;
            H.wAx(3).Title.String = sprintf('Spectrum |S(f)| (f_s = %.3g MHz; dashed: ±B/2)', w.fs_hz/1e6);
            nr = numel(wf.win);  nd = numel(sp.w);
            wr = wf.win / max(wf.win);  wd = sp.w / max(sp.w);
            if lin
                H.wAx(4).YLim = [0 1.05];  H.wAx(4).YLabel.String = 'Weight (linear)';
            else
                wr = 20*log10(wr + 1e-12);  wd = 20*log10(wd + 1e-12);
                H.wAx(4).YLim = [-80 3];  H.wAx(4).YLabel.String = 'Weight (dB)';
            end
            set(H.wTr, 'XData', (0:nr-1) / max(nr-1, 1), 'YData', wr);
            set(H.wTd, 'XData', (0:nd-1) / max(nd-1, 1), 'YData', wd);
            H.wAx(4).Title.String = sprintf('Tapers: range %s (%.2f dB), Doppler %s (%.2f dB)', ...
                app.P.pcTaper, 10*log10(w.pcGain), app.P.dfTaper, 10*log10(sp.dfGain / w.N));
        end

        function drawAntenna(app)
            % Antenna figures (as in ArrayPatternExplorer), from the scene's own array model.
            % Tabs: array geometry | element pattern | sine space (u-v) | array pattern; right: gains
            % along azimuth. Plot dimension picks 3-D views or az/el cuts; plot scale dB or linear.
            cfg = app.Cache.cfg;  a = cfg.ant;  H = app.H;  lam = cfg.wave.lambda_m;
            lin = strcmp(app.P.plotScale, 'linear');  is3 = strcmp(app.P.plotDim, '3D');
            if lin, cv = @(g) g; unit = 'linear'; else, cv = @(g) 10*log10(max(g, 1e-30)); unit = 'dBi'; end
            dirCos = @(az, el) sind(az) .* cosd(el);                 % u along the array (right)

            % ---- 1. array geometry (x = along the array, right; y = forward/boresight; z = up)
            ch = repelem((1:a.numChan).', a.M);
            cols = lines(max(a.numChan, 1));
            set(H.geoEl, 'XData', a.yElem_m, 'YData', 0 * a.yElem_m, 'ZData', 0 * a.yElem_m, 'CData', cols(ch, :));
            set(H.geoPc, 'XData', a.yChan_m, 'YData', 0 * a.yChan_m, 'ZData', 0 * a.yChan_m);
            Lb = max(0.3 * (a.numElem - 1) * a.d_m, 0.5);
            set(H.geoBore, 'XData', [0 0], 'YData', [0 Lb], 'ZData', [0 0]);
            set(H.geoBeam, 'XData', [0 Lb*sind(a.beamAz_deg)], 'YData', [0 Lb*cosd(a.beamAz_deg)], 'ZData', [0 0]);
            span = max(abs(a.yElem_m)) + a.d_m;
            H.geo.XLim = [-span span];  H.geo.YLim = [-0.2 1.1] * Lb;  H.geo.ZLim = [-1 1] * max(span/4, 0.5);
            if is3, view(H.geo, -30, 25); else, view(H.geo, 0, 0); end
            H.geo.Title.String = sprintf('%d elements, d = %.3f m (%.2f λ), aperture %.2f m; colours: %d channels of %d', ...
                a.numElem, a.d_m, a.d_m / lam, (a.numElem - 1) * a.d_m, a.numChan, a.M);

            % ---- 2 and 4. element and array patterns: 3-D surfaces or az / el cuts
            set([H.elG3, H.arG3], 'Visible', is3);
            set([H.elG2, H.arG2], 'Visible', ~is3);
            if is3
                az = -180:2:180;  el = (-90:2:90).';
                Gt = reshape(core.scene.arrayGains(cfg, reshape(dirCos(az, el), [], 1)), numel(el), numel(az));
                Ge = a.ge * ones(size(Gt));
                if lin
                    H.surfArr.update(az, el, Gt, max(Gt(:)), 'Transmit gain (linear)');
                    H.surfEl.update(az, el, Ge, max(Ge(:)), 'Element gain (linear)');
                else
                    H.surfArr.update(az, el, cv(Gt), 40, 'Transmit gain (dBi)');
                    H.surfEl.update(az, el, cv(Ge), 40, 'Element gain (dBi)');
                end
            else
                ang = (-180:0.25:180).';
                gAz = core.scene.arrayGains(cfg, dirCos(ang, 0));                % el = 0
                gEl = core.scene.arrayGains(cfg, dirCos(a.beamAz_deg, ang));     % through the beam azimuth
                ge = cv(a.ge) * ones(size(ang));
                set(H.elAzL, 'XData', ang, 'YData', ge);
                set(H.elElL, 'XData', ang, 'YData', ge);
                set(H.arAzL, 'XData', ang, 'YData', cv(gAz));
                set(H.arElL, 'XData', ang, 'YData', cv(gEl));
                if lin, ylA = [0, 1.05 * max(gAz)]; ylE = [0, 1.5 * a.ge];
                else, ylA = max(cv(gAz)) + [-50 4]; ylE = cv(a.ge) + [-10 5]; end
                set([H.elAz, H.elEl], 'XLim', [-180 180], 'YLim', ylE);
                set([H.arAz, H.arEl], 'XLim', [-180 180], 'YLim', ylA);
                for hh = [H.elAz, H.elEl, H.arAz, H.arEl], hh.YLabel.String = sprintf('Gain (%s)', unit); end
                H.elAz.Title.String = sprintf('Element: azimuth cut (el = 0); all %d elements identical, isotropic', a.numElem);
                H.elEl.Title.String = 'Element: elevation cut (az = 0)';
                H.arAz.Title.String = sprintf('Transmit array: azimuth cut (el = 0), steered to %.1f°', a.beamAz_deg);
                H.arEl.Title.String = sprintf('Transmit array: elevation cut through az = %.1f°', a.beamAz_deg);
            end

            % ---- 3. sine space: u = cos(el) sin(az) (right), v = sin(el) (up)
            [U, Vv] = meshgrid(linspace(-1, 1, 201));
            G = reshape(core.scene.arrayGains(cfg, U(:)), size(U));
            set(H.uvImg, 'CData', cv(G), 'AlphaData', double(U.^2 + Vv.^2 <= 1));
            if lin, H.uv.CLim = [0 max(G(:))]; else, H.uv.CLim = max(cv(G(:))) + [-40 0]; end
            H.uvCbar.Label.String = sprintf('Transmit gain (%s)', unit);
            ub = a.uBeam;  sp_ = lam / a.d_m;                       % grating lobes at u_b + m lambda/d
            m = (-4:4);  m(m == 0) = [];  ug = ub + m * sp_;
            vis = abs(ug) <= 1;
            [X1, Y1] = DopplerFilterExplorer.vlines(ug(vis), 1);
            [X2, Y2] = DopplerFilterExplorer.vlines(ug(~vis & abs(ug) < 2.2), 2.2);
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
            [Gt, Gr] = core.scene.arrayGains(cfg, sind(azc));
            set(H.aTx, 'XData', azc, 'YData', cv(Gt));
            set(H.aRx, 'XData', azc, 'YData', cv(Gr));
            set(H.aEl, 'XData', azc([1 end]), 'YData', cv(a.ge) * [1 1]);
            if lin, yl = [0, 1.05 * max(Gt)]; else, yl = max(cv(Gt)) + [-50 4]; end
            set(H.aBeam, 'XData', a.beamAz_deg * [1 1], 'YData', yl);
            tz = arrayfun(@(t) t.kin.az_deg(1), app.Cache.sc.tgt);
            if isempty(tz)
                set(H.aTgt, 'XData', NaN, 'YData', NaN);
            else
                set(H.aTgt, 'XData', tz, 'YData', cv(core.scene.arrayGains(cfg, sind(tz))));
            end
            H.aAx.XLim = [-90 90];  H.aAx.YLim = yl;  H.aAx.YLabel.String = sprintf('Gain (%s)', unit);
            H.aAx.Title.String = sprintf('Azimuth cut (el = 0): %d elements, d = %.2f λ, %d channels of %d', ...
                a.numElem, a.d_m / lam, a.numChan, a.M);
        end

        function drawReadouts(app)
            c = app.Cache;  cfg = c.cfg;  w = cfg.wave;  sp = cfg.sp;  a = cfg.ant;  du = app.distU();  U = app.P.distUnit;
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
                'Doppler gain (Σw)²/Σw² = %.2f dB (10 log N = %.2f)'], ...
                10*log10(w.pcGain), app.P.pcTaper, app.P.pcTaperPlacement, sp.nfft, stops{app.P.dopFftStep + 1}, ...
                w.N, sp.dopRes_hz, sp.rdotRes_mps, w.prf_hz/sp.nfft, sp.rdotAmb_mps/2, sp.rdotAmb_mps, ...
                10*log10(sp.dfGain), 10*log10(w.N));
            app.C.roAnt.Text = sprintf([ ...
                'd = %.3f λ, aperture %.2f m, %d channels of %d elements\n', ...
                'Peak gains: transmit %.1f dBi, one channel %.1f dBi; total power %.0f W\n', ...
                'Beamwidth ≈ 0.886 λ/(N d) = %.2f° at broadside'], ...
                a.d_m / w.lambda_m, (a.numElem - 1) * a.d_m, a.numChan, a.M, ...
                10*log10(a.numElem * a.ge), 10*log10(a.M * a.ge), a.numElem * a.Pe_w, ...
                rad2deg(0.886 * w.lambda_m / (a.numElem * a.d_m)));
            [po, vo] = core.scene.propagate(cfg.own, cfg.sim.t0_s);
            [h, pt] = core.scene.attitude(vo, cfg.own.heading0_deg);
            app.C.roOwn.Text = sprintf('At t0: ENU (%.2f, %.2f, %.2f) km, speed %.1f m/s, heading %.1f°, pitch %.1f°', ...
                po/1e3, norm(vo), h, pt);
            if app.Sel == 0
                app.C.roTgt.Text = 'No targets: the cube holds noise only. Add one with "Add".';
                return
            end
            k = app.Sel;  t = c.truth(k);  m = c.meas(k);
            kin0 = c.sc.tgt(k).kin;
            app.C.roTgt.Text = sprintf([ ...
                'Target %d at t0 = %.1f s: R %.3f %s, Ṙ %+.2f m/s, az %.2f°, el %.2f°\n', ...
                'At CPI centre (t0 + %.1f ms): R %.3f %s, Ṙ %+.2f m/s, R̈ %+.2f m/s²\n', ...
                'f_d = %+.1f Hz → folded %+.2f Hz (%+d PRF), Ṙ folded %+.2f m/s\n', ...
                'Range folds %d time(s); %.0f %% of the echo eclipsed\n', ...
                'SNR per channel per pulse %.2f dB (Swerling factor %.2f)\n', ...
                'Peak %.2f dB, expected on a bin centre %.2f dB\n', ...
                'Errors: range %+.2f m (%+.3f bins), Ṙ %+.3f m/s (%+.3f bins)'], ...
                k, cfg.sim.t0_s, kin0.R_m(1)/du, U, kin0.Rdot_mps(1), kin0.az_deg(1), kin0.el_deg(1), ...
                1e3*(t.tc_s - cfg.sim.t0_s), t.R_c_m/du, U, t.Rdot_c_mps, t.Rddot_c_mps2, ...
                t.fd_c_hz, t.fd_fold_hz, t.dopAmb, t.Rdot_fold_mps, t.rangeAmb, 100*t.eclFrac, ...
                t.snrCh_c_db, t.swFactor, m.peak_db, m.expected_db, m.errR_m, m.errR_bins, m.errRdot_mps, m.errD_bins);
        end

        function drawStatus(app)
            tm = app.Timing;  lv = {'full recompute', 'from pulse compression', 'from Doppler filtering', 'map only'};
            app.C.status.Text = sprintf('Update %.0f ms (%s): cube %.0f, PC %.0f, DF %.0f, map %.0f, drawing %.0f ms', ...
                tm.total, lv{tm.level}, tm.cube, tm.pc, tm.df, tm.map, tm.draw);
        end

        function keepOrSetLimits(app, ax, key, natX, natY)
            % Keep the user's zoom while the natural window is unchanged.
            zoomed = false;
            if isfield(app.Nat, key)
                old = app.Nat.(key);
                if isequal(old.x, natX) && isequal(old.y, natY)
                    zoomed = any(abs(ax.XLim - natX) > 1e-9 * max(1, max(abs(natX)))) || ...
                        any(abs(ax.YLim - natY) > 1e-9 * max(1, max(abs(natY))));
                end
            end
            if ~zoomed, ax.XLim = natX;  ax.YLim = natY; end
            app.Nat.(key) = struct('x', natX, 'y', natY);
        end

        function keepOrSetLimits3(app, ax, key, natX, natY, natZ)
            % 3-D version: keep the user's zoom while the natural box is unchanged.
            k = [key 'Z'];
            same = isfield(app.Nat, k) && isequal(app.Nat.(k), natZ);
            app.keepOrSetLimits(ax, key, natX, natY);
            if ~same || isequal(ax.XLim, natX), ax.ZLim = natZ; end
            app.Nat.(k) = natZ;
        end

        function col = objColor(~, o)
            if o == 1, col = DopplerFilterExplorer.colOwn; else, col = DopplerFilterExplorer.colTgt(o-1, :); end
        end

        function k = sceneKey(~, cfg)
            k = {cfg.own, cfg.tgt};
        end
    end

    % ====================================================================== UI build
    methods (Access = private)
        function buildUI(app, vis)
            app.buildFrame('Doppler Filter Explorer (IQ datacube from a target motion model)', vis);
            c = 299792458;
            S = core.doppler.paramSchema();  ch = @(n) S(strcmp({S.name}, n)).choices;

            % ---------------- top bar
            T = app.L.top;
            T.RowHeight = {'1x'};
            T.ColumnWidth = {330, 175, 250, 130, 140, 330, '1x', 90};
            T.ColumnSpacing = 12;
            g = DopplerFilterExplorer.cell3(T);
            app.addSlider(g, 't0_s', 'Scene time t_0: the CPI starts here (s)', struct('fmt', '%.1f'));
            g = DopplerFilterExplorer.cell3(T);
            app.addCheck(g, 'pcOn', 'Pulse compression (fast time)');
            app.addCheck(g, 'dfOn', 'Doppler filtering (slow time)');
            app.C.viewGroup = DopplerFilterExplorer.toggles(T, 'Combine channels', ...
                {'Max over channels', 'Mean over channels'}, {'max', 'mean'}, [115 118], ...
                {'Largest power of the channels in each cell (pre-beamforming); raises the noise floor', ...
                 'Average power of the channels (noncoherent); noise floor stays at 0 dB and smooths'}, ...
                @(v) app.onControl('chanView', v, false));
            app.C.dimGroup = DopplerFilterExplorer.toggles(T, 'Plot dimension', {'2D', '3D'}, {'2D', '3D'}, [55 55], ...
                {'2-D views: datacube image, array geometry face-on, az/el pattern cuts', ...
                 '3-D views: datacube surface, array geometry, 3-D patterns (drag to rotate)'}, ...
                @(v) app.onControl('plotDim', v, false));
            app.C.scaleGroup = DopplerFilterExplorer.toggles(T, 'Plot scale', {'dB', 'Linear'}, {'dB', 'linear'}, [55 60], ...
                {'Powers and gains in dB', 'Powers and gains on a linear scale'}, ...
                @(v) app.onControl('plotScale', v, false));
            app.C.figGroup = DopplerFilterExplorer.toggles(T, 'Main figures', ...
                {'Scene & datacube', 'Pulse', 'Antenna'}, {'scene', 'waveform', 'antenna'}, [118 90 90], ...
                {'Scenario and processed datacube (Simulation, Kinematics panels)', ...
                 'Transmitted pulse, f(t), spectrum, tapers (Waveform, Signal processing panels)', ...
                 'Array and element patterns (Antenna panel)'}, @(v) app.showView(v));
            app.C.status = uilabel(T, 'Text', '', 'FontSize', 10, 'FontColor', [0.35 0.35 0.35], 'WordWrap', 'on');
            app.C.reset = uibutton(T, 'Text', 'Reset all', 'ButtonPushedFcn', @(~, ~) app.onReset(), ...
                'Tooltip', 'Back to the default scenario (GetParams look 1, narwal_acc geometry)');

            % ---------------- left 1: Simulation
            G = app.addSection('Simulation', true, 'scene');
            app.addDropdown(G, 'swerling', 'Swerling model', {'0 (nonfluctuating)', '1', '2', '3', '4'}, {0, 1, 2, 3, 4});
            gr = app.addRowGrid(G, {'1x', '1x'});
            uibutton(gr, 'Text', 'Randomize RCS draw', 'ButtonPushedFcn', @(~, ~) app.randomizeRcs(), ...
                'Tooltip', 'New Swerling fluctuation draw (one per CPI); the noise stays the same');
            uibutton(gr, 'Text', 'New noise', 'ButtonPushedFcn', @(~, ~) app.newNoise(), ...
                'Tooltip', 'New receiver-noise realization');
            app.addCheck(G, 'noiseOn', 'Receiver noise (unit power per sample)');
            app.addCheck(G, 'eclipseOn', 'Eclipsing: receiver off while transmitting');
            app.addCheck(G, 'fastTimeDop', 'Doppler shift within each pulse (range-Doppler coupling)');
            app.addDropdown(G, 'distUnit', 'Distance unit', {'km', 'nmi'}, {'km', 'nmi'});

            % ---------------- left 2: Antenna
            G = app.addSection('Antenna', false, 'antenna');
            app.addSlider(G, 'beamAz_deg', 'Beam azimuth from the nose (°): targets sit relative to it', struct('fmt', '%.1f'));
            app.addSlider(G, 'numElem', 'Array elements', struct('fmt', '%.0f', 'lim', [2 128]));
            app.addSlider(G, 'numChan', 'Receive channels (subarrays)', struct('fmt', '%.0f', 'lim', [1 64], ...
                'tip', 'Receive channels = subarrays of elements/channels elements. More channels make every update slower.'));
            app.addSlider(G, 'elemSpacing_m', 'Element spacing (m)', struct('fmt', '%.3f', 'lim', [0.05 2]));
            app.addSlider(G, 'elemPower_w', 'Power per element (W)', struct('fmt', '%.0f', 'lim', [1 1000]));
            app.addSlider(G, 'elemGain_db', 'Element gain (dB, isotropic pattern)', struct('fmt', '%.1f', 'lim', [-10 10]));
            app.addSlider(G, 'noiseFigure_db', 'Noise figure (dB)', struct('fmt', '%.1f', 'lim', [0 15]));
            app.addSlider(G, 'sysLoss_db', 'System losses (dB)', struct('fmt', '%.1f', 'lim', [0 20]));
            app.addSlider(G, 'atmLoss_dbpkm', 'Atmospheric loss (dB/km, one way)', struct('fmt', '%.4f', 'lim', [0 0.02]));
            app.C.roAnt = app.addReadout(G, 3);

            % ---------------- left 3: Waveform
            G = app.addSection('Waveform', false, 'waveform');
            app.addSlider(G, 'fc_hz', 'Centre frequency f_c (MHz)', struct('scale', 1e6, 'fmt', '%.0f', ...
                'lim', [100 12000], 'box', [100 12000]));
            app.C.lambda = app.addNumberBox(G, 'Wavelength λ (m)', [c/12e9 c/100e6], '%.4f', ...
                @(v) app.onControl('lambda', v, false), 'λ = c / f_c; type a wavelength to set f_c');
            app.addSlider(G, 'prf_hz', 'PRF (Hz)', struct('fmt', '%.0f', 'lim', [200 5000]));
            app.addSlider(G, 'cpi_s', 'CPI (ms): sets the number of pulses N', struct('scale', 1e-3, 'fmt', '%.0f', 'lim', [5 1000]));
            app.addSlider(G, 'duty', 'Duty cycle (%): pulse width T = duty x PRI', struct('scale', 0.01, 'fmt', '%.0f', 'lim', [1 40]));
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
            app.C.roProc = app.addReadout(G, 5);

            % ---------------- left 5: Kinematics
            G = app.addSection('Kinematics', true, 'scene');
            app.addSubhead(G, 'Ownship (state at t = 0; the nose follows the velocity)');
            km = struct('scale', 1e3, 'fmt', '%.1f');
            app.addSlider(G, 'ownE_m', 'East (km)', setf(km, 'lim', [-300 300]));
            app.addSlider(G, 'ownN_m', 'North (km)', setf(km, 'lim', [-300 300]));
            app.addSlider(G, 'ownU_m', 'Up (km)', setf(km, 'lim', [0 30]));
            vel = struct('fmt', '%.0f', 'lim', [-1000 1000]);
            app.addSlider(G, 'ownVE_mps', 'Velocity East (m/s)', vel);
            app.addSlider(G, 'ownVN_mps', 'Velocity North (m/s)', vel);
            app.addSlider(G, 'ownVU_mps', 'Velocity Up (m/s)', setf(vel, 'lim', [-300 300]));
            acc = struct('fmt', '%.1f', 'lim', [-50 50]);
            app.addSlider(G, 'ownAE_mps2', 'Acceleration East (m/s²)', acc);
            app.addSlider(G, 'ownAN_mps2', 'Acceleration North (m/s²)', acc);
            app.addSlider(G, 'ownAU_mps2', 'Acceleration Up (m/s²)', acc);
            app.C.roOwn = app.addReadout(G, 2);
            app.addSubhead(G, 'Targets (state at t = 0; placed relative to the beam)');
            gr = app.addRowGrid(G, {'1x', 70, 70});
            app.C.tgtSel = uidropdown(gr, 'Items', {'Target 1'}, 'ItemsData', {1}, ...
                'ValueChangedFcn', @(h, ~) app.selectTarget(h.Value), 'Tooltip', 'Target whose settings the sliders show');
            app.C.addBtn = uibutton(gr, 'Text', 'Add', 'ButtonPushedFcn', @(~, ~) app.addTarget(), ...
                'Tooltip', 'New target in the beam centre, 5 km beyond the selected one, same motion');
            app.C.remBtn = uibutton(gr, 'Text', 'Remove', 'ButtonPushedFcn', @(~, ~) app.removeTarget(), ...
                'Tooltip', 'Remove the selected target');
            tg = @(o) setf(o, 'target', true);
            app.addSlider(G, 'range_m', 'Range at t = 0 (km)', tg(struct('scale', 1e3, 'fmt', '%.1f', 'lim', [0.1 400], 'box', [0.1 1000])));
            app.addSlider(G, 'azOffset_deg', 'Azimuth offset from the beam centre (°)', tg(struct('fmt', '%.1f', 'lim', [-10 10])));
            app.addSlider(G, 'el_deg', 'Elevation (°)', tg(struct('fmt', '%.1f', 'lim', [-10 10])));
            app.addSlider(G, 'vE_mps', 'Velocity East (m/s)', tg(vel));
            app.addSlider(G, 'vN_mps', 'Velocity North (m/s)', tg(vel));
            app.addSlider(G, 'vU_mps', 'Velocity Up (m/s)', tg(setf(vel, 'lim', [-300 300])));
            app.addSlider(G, 'aE_mps2', 'Acceleration East (m/s²)', tg(acc));
            app.addSlider(G, 'aN_mps2', 'Acceleration North (m/s²)', tg(acc));
            app.addSlider(G, 'aU_mps2', 'Acceleration Up (m/s²)', tg(acc));
            app.addSlider(G, 'rcs_dbsm', 'RCS (dBsm)', tg(struct('fmt', '%.1f', 'lim', [-20 50])));
            app.C.roTgt = app.addReadout(G, 9);

            % ---------------- view "scene": scenario
            ax = uiaxes(uigridlayout(app.L.scene, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            view(ax, -20, 45);
            xlabel(ax, 'East (km)');  ylabel(ax, 'North (km)');  zlabel(ax, 'Up (km)');
            H.scene = ax;
            for o = 1:1 + DopplerFilterExplorer.maxT
                col = app.objColor(o);
                H.trk(o)  = scatter3(ax, NaN, NaN, NaN, 10, col, 'filled', 'HandleVisibility', 'off');
                H.cpi(o)  = plot3(ax, NaN, NaN, NaN, '-', 'Color', col, 'LineWidth', 3, 'HandleVisibility', 'off');
                H.drop(o) = plot3(ax, NaN, NaN, NaN, '--', 'Color', [0.45 0.45 0.45], 'LineWidth', 1, 'HandleVisibility', 'off');
                H.vel(o)  = quiver3(ax, NaN, NaN, NaN, NaN, NaN, NaN, 0, 'Color', col, 'LineWidth', 1.5, ...
                    'MaxHeadSize', 0.6, 'HandleVisibility', 'off');
                H.mk(o)   = plot3(ax, NaN, NaN, NaN, 'o', 'MarkerSize', 8, 'Color', 'k', 'MarkerFaceColor', col, 'LineWidth', 1.5);
            end
            H.beam = plot3(ax, NaN, NaN, NaN, '-.', 'Color', [0.2 0.2 0.2], 'LineWidth', 1);
            for o = 1:1 + DopplerFilterExplorer.maxT          % line of sight ownship -> target, in its colour
                H.los(o) = plot3(ax, NaN, NaN, NaN, '--', 'Color', app.objColor(o), 'LineWidth', 1.3, 'HandleVisibility', 'off');
            end
            H.sceneTxt = text(ax, 0.02, 0.97, '', 'Units', 'normalized', 'FontSize', 10, 'FontWeight', 'bold', ...
                'VerticalAlignment', 'top');

            % ---------------- view "scene": processed datacube (x = range rate, y = range)
            g = uigridlayout(app.L.map, [1 1], 'Padding', [4 4 4 4]);
            ax = uiaxes(g);
            ui.SignalChainAppBase.styleAxes(ax);
            grid(ax, 'off');
            H.img = imagesc(ax, [0 1], [0 1], zeros(2));
            H.surf = surf(ax, NaN(2), NaN(2), NaN(2), NaN(2), 'EdgeColor', 'none', 'FaceColor', 'interp', ...
                'Visible', 'off');
            ax.YDir = 'normal';
            colormap(ax, parula(256));
            H.cbar = colorbar(ax);
            H.cbar.Label.String = 'dB (noise power = 0 dB per channel)';
            zlabel(ax, 'dB');
            H.ecl = patch(ax, NaN(1, 4), NaN(1, 4), [0.6 0.6 0.6], 'FaceAlpha', 0.45, 'EdgeColor', 'none');
            H.runamb = plot3(ax, [NaN NaN], [NaN NaN], [0 0], 'w--', 'LineWidth', 1.5);
            H.runambTxt = text(ax, NaN, NaN, '', 'Color', 'w', 'FontSize', 10, 'HorizontalAlignment', 'left', ...
                'VerticalAlignment', 'top');
            truSty = {'s', 'MarkerSize', 14, 'Color', 'w', 'LineWidth', 1.5};
            measSty = {'o', 'MarkerSize', 7, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0]};
            for k = 1:DopplerFilterExplorer.maxT
                H.truMk(k)  = plot3(ax, NaN, NaN, NaN, truSty{:});
                H.measMk(k) = plot3(ax, NaN, NaN, NaN, measSty{:});
                H.tgtTxt(k) = text(ax, NaN, NaN, sprintf('   %d', k), 'Color', 'w', 'FontSize', 10, 'FontWeight', 'bold');
            end
            H.legTru = plot(ax, NaN, NaN, truSty{:});
            legend(ax, [H.legTru, plot(ax, NaN, NaN, measSty{:})], ...
                {'Truth (folded, CPI centre)', 'Measured peak (interpolated)'}, 'Location', 'northeast', ...
                'TextColor', 'w', 'Color', [0.45 0.45 0.52], 'EdgeColor', [0.3 0.3 0.3], 'AutoUpdate', 'off');
            H.map = ax;

            % ---------------- view "waveform": the pulse
            vw = app.addView('waveform');
            p = uipanel(vw, 'Title', 'Pulse: Waveform and Signal processing panels');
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
            H.wAx(4).XLim = [0 1];  H.wAx(4).YLim = [0 1.05];

            % ---------------- view "antenna": tabs (left), gains along azimuth (right)
            va = app.addView('antenna');
            va.ColumnWidth = {'1.25x', '1x'};  va.ColumnSpacing = 6;
            H.antTabs = uitabgroup(va);
            H.tabGeo  = uitab(H.antTabs, 'Title', '1. Array geometry');
            H.tabElem = uitab(H.antTabs, 'Title', '2. Element pattern');
            H.tabUV   = uitab(H.antTabs, 'Title', '3. Sine space (u-v)');
            H.tabArr  = uitab(H.antTabs, 'Title', '4. Array pattern');
            % 1. geometry: x along the array (right), y forward (boresight), z up, metres
            ax = uiaxes(uigridlayout(H.tabGeo, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            H.geoEl = scatter3(ax, NaN, NaN, NaN, 36, [0 0 0], 'filled', 'MarkerEdgeColor', 'k');
            H.geoPc = plot3(ax, NaN, NaN, NaN, 'kx', 'MarkerSize', 9, 'LineWidth', 1.5);
            H.geoBore = plot3(ax, NaN, NaN, NaN, 'k-', 'LineWidth', 1.5);
            H.geoBeam = plot3(ax, NaN, NaN, NaN, 'r-.', 'LineWidth', 1.5);
            legend(ax, [H.geoEl, H.geoPc, H.geoBore, H.geoBeam], {'Elements (colour = channel)', ...
                'Channel phase centres', 'Boresight (nose)', 'Beam'}, 'Location', 'southoutside', 'NumColumns', 4, ...
                'AutoUpdate', 'off');
            xlabel(ax, 'Along the array, right (m)');  ylabel(ax, 'Forward (m)');  zlabel(ax, 'Up (m)');
            ax.DataAspectRatio = [1 1 1];
            H.geo = ax;
            % 2. element pattern: 3-D surface, or az and el cuts
            [H.elG3, H.elG2, H.surfEl, H.elAz, H.elEl, H.elAzL, H.elElL] = DopplerFilterExplorer.patternTab(H.tabElem);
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
            [H.arG3, H.arG2, H.surfArr, H.arAz, H.arEl, H.arAzL, H.arElL] = DopplerFilterExplorer.patternTab(H.tabArr);
            % right: gains along azimuth
            p3 = uipanel(va, 'Title', 'Gains along azimuth (el = 0)');
            ax = uiaxes(uigridlayout(p3, [1 1], 'Padding', [4 4 4 4]));
            ui.SignalChainAppBase.styleAxes(ax);
            H.aTx = plot(ax, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.4);
            H.aRx = plot(ax, NaN, NaN, '-', 'Color', [0.47 0.67 0.19], 'LineWidth', 1.2);
            H.aEl = plot(ax, NaN, NaN, '--', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2);
            H.aBeam = plot(ax, NaN, NaN, 'k-.');
            H.aTgt = plot(ax, NaN, NaN, 'o', 'MarkerSize', 7, 'Color', [0.9 0 0], 'MarkerFaceColor', [0.9 0 0]);
            legend(ax, [H.aTx, H.aRx, H.aEl, H.aBeam, H.aTgt], {'Transmit (whole array)', 'Receive (one channel)', ...
                'Element', 'Beam centre', 'Targets at t_0'}, 'Location', 'southwest', 'AutoUpdate', 'off');
            xlabel(ax, 'Azimuth from the nose (°, + right)');  ylabel(ax, 'Gain (dBi)');
            H.aAx = ax;

            % ---------------- cuts
            H.tabRange = uitab(app.L.bottom, 'Title', 'Range cut (matched-filter response)');
            H.tabDop   = uitab(app.L.bottom, 'Title', 'Doppler cut (Doppler filter response)');
            [H.rc, H.rcLine, H.rcTru, H.rcTxt, H.rcNoise] = DopplerFilterExplorer.cutAxes(H.tabRange, 'Range');
            [H.dc, H.dcLine, H.dcTru, H.dcTxt, H.dcNoise] = DopplerFilterExplorer.cutAxes(H.tabDop, 'Range rate (m/s)');
            app.H = H;
            app.showView('scene');
        end

        function onReset(app)
            app.Sel = 1;
            app.applyParams(core.doppler.defaultParams(), {'all'});
        end
    end

    methods (Static, Access = private)
        function g = cell3(T)
            g = uigridlayout(T, [1 3], 'ColumnWidth', {'1x', '1x', 80}, 'RowHeight', {0}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 2, 'ColumnSpacing', 6);
            g.UserData = 0;
        end

        function bg = toggles(T, title, labels, data, widths, tips, cb)
            % A titled row of mutually exclusive toggle buttons; cb(value) on a change.
            bg = uibuttongroup(T, 'Title', title, 'FontSize', 10, ...
                'SelectionChangedFcn', @(~, e) cb(e.NewValue.UserData));
            x = 6;
            for k = 1:numel(labels)
                uitogglebutton(bg, 'Text', labels{k}, 'Position', [x 6 widths(k) 24], 'UserData', data{k}, ...
                    'Tooltip', tips{k});
                x = x + widths(k) + 4;
            end
        end

        function selectToggle(bg, value)
            b = findobj(bg.Children, 'UserData', value);
            if ~isempty(b) && bg.SelectedObject ~= b, bg.SelectedObject = b; end
        end

        function [ax, ln, tru, txt, nf] = cutAxes(tab, xl)
            g = uigridlayout(tab, [1 1], 'Padding', [4 4 4 4]);
            ax = uiaxes(g);
            ui.SignalChainAppBase.styleAxes(ax);
            ln = plot(ax, NaN, NaN, '-', 'Color', [0 0.45 0.74], 'LineWidth', 1.2);
            nf = plot(ax, [-1e9 1e9], [0 0], ':', 'Color', [0.5 0.5 0.5]);       % noise floor
            tru = plot(ax, [NaN NaN], [NaN NaN], 'r--', 'LineWidth', 1.2);
            xlabel(ax, xl);  ylabel(ax, 'dB (noise = 0 dB)');
            txt = text(ax, 0.01, 0.98, '', 'Units', 'normalized', 'FontSize', 10, 'FontWeight', 'bold', ...
                'VerticalAlignment', 'top');
            text(ax, 0.99, 0.98, 'red dashed: truth (folded, CPI centre)', 'Units', 'normalized', 'FontSize', 9, ...
                'Color', [0.8 0 0], 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
        end

        function [g3, g2, surf3, axAz, axEl, lnAz, lnEl] = patternTab(tab)
            % A pattern tab: a 3-D surface (g3) or azimuth and elevation cuts (g2) in one cell.
            G = uigridlayout(tab, [1 1], 'Padding', [4 4 4 4]);
            g3 = uigridlayout(G, [1 1], 'Padding', [0 0 0 0]);  g3.Layout.Row = 1;  g3.Layout.Column = 1;
            surf3 = ui.PatternSurface3D(uiaxes(g3));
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
            yd = DopplerFilterExplorer.blockCentres(y(:), qy, ny);
            xd = DopplerFilterExplorer.blockCentres(x(:), qx, nx).';
        end

        function c = blockCentres(v, q, n)
            idx = min((0:n-1).' * q + (q + 1)/2, numel(v));
            c = interp1(1:numel(v), v, idx);
        end

        function lim = sceneLimits(objs, tEnd)
            t = linspace(0, tEnd, 31).';
            P = [];
            for o = 1:numel(objs), P = [P; core.scene.propagate(objs{o}, t) / 1e3]; end %#ok<AGROW>
            pad = 10;
            lim = [min(P(:,1)) - pad, max(P(:,1)) + pad; min(P(:,2)) - pad, max(P(:,2)) + pad; ...
                   0, max(max(P(:,3)) + pad, pad)];
        end

        function yl = valLim(y, lin)
            % y-limits for a cut: linear 0 ... 1.1 max; dB from the floor to the peak + 3
            hi = max(y(:));
            if lin, yl = [0, 1.1 * max(hi, eps)]; return, end
            lo = min(median(y(:)) - 10, hi - 20);
            yl = [lo, hi + 3];
        end

        function [X, Y] = vlines(x, h)
            % vertical lines at x from -h to h, as one NaN-separated line
            X = reshape([x(:) x(:) NaN(numel(x), 1)].', 1, []);
            Y = repmat([-h h NaN], 1, numel(x));
        end

    end
end

function d = divs(n)
% divisors of a positive integer n
d = find(mod(n, 1:n) == 0);
end

function s = upper1(s)
s(1) = upper(s(1));
end

function o = setf(o, varargin)
for k = 1:2:numel(varargin), o.(varargin{k}) = varargin{k+1}; end
end
