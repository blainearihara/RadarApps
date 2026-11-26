classdef MatchedFilterExplorer < ui.TeachingAppBase
    %MATCHEDFILTEREXPLORER  Interactive pulse-compression matched-filter teaching app (App 1).
    %   app = MatchedFilterExplorer();                    % visible app
    %   app = MatchedFilterExplorer('Visible', 'off');    % hidden, for scripts/tests
    %   app.setParam('modulation', 'NLFM');  app.setTime(600e-6);  app.snapshot('out/figs/a.png');
    %   Time convention: t = 0 when transmission starts; setTime(t) = setLag(t). The output at t is
    %   y(tau = t), latency-free, so an echo from range R peaks at t = 2R/c and R = c*t/2.
    %   The slider runs from t = 0 to the end of the PRI.
    %   app.applyTargetPreset('Two targets, resolvable');  app.applyNlfmPreset(2);  app.close();
    %
    %   Plots: (1) fixed filter h(u) and delay-line contents x(tau-u) [or correlation form],
    %   (2) integrand h(u)x(tau-u) whose area is y(tau), (3) output y(tau) built up to the
    %   cursor, (4) instantaneous frequency and (5) spectrum of the pulse (tabs with 2 and 3).
    %   All signal math lives in +core; this class only indexes cached results.

    properties (Access = private)
        C = struct()     % UI controls
        H = struct()     % graphics handles, created once in buildUI
        D = struct()     % display arrays derived from Cache (rebuilt on parameter change)
        PlayTimer = []   % timer driving Play
        PlayClock        % tic of the last Play step
        DragTarget = 0   % index of the target slider being dragged (0 = none)
        LegKey = struct()  % current legend entries per axes (skip rebuilds)
        ResizeTimer = []   % one-shot timer that refreshes slider ticks after a resize
    end

    properties (Constant, Access = private)
        colMeas  = [0.95 0.50 0.00]   % measured (output-peak) line and labels
        cLight   = 299792458
        colFilt  = [0.85 0.33 0.10]
        colSig   = [0.00 0.45 0.74]
        colPrev  = [0.60 0.60 0.60]
        colEcl   = [0.93 0.55 0.55]
        colWin   = [1.00 0.88 0.55]
        colGhost = [0.75 0.75 0.75]
        laneOff  = 1.2           % plot-1 lanes: filter centred at +1.2, signal at -1.2
        laneAmp  = 0.9
    end

    % =====================================================================================
    methods
        function app = MatchedFilterExplorer(varargin)
            ip = inputParser;
            ip.addParameter('Visible', 'on');
            ip.parse(varargin{:});
            if isempty(which('core.simulate'))
                run(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'setupPaths.m'));
            end
            app.Headless = strcmpi(ip.Results.Visible, 'off');
            app.P = core.defaultParams();
            app.buildUI(ip.Results.Visible);
            app.applyParams(app.P, {'*'});
            tg = app.Cache.sim.scene.tgt;
            if ~isempty(tg), app.setLag(tg(1).delayWrapped_s); end
        end

        function applyTargetPreset(app, name)
            newP = core.targetPreset(name, app.P);
            app.applyParams(newP, {'targets', 'eclipseOn'});
            tg = app.Cache.sim.scene.tgt;
            if ~isempty(tg), app.setLag(min([tg.delayWrapped_s])); end
        end

        function applyNlfmPreset(app, k)
            pr = core.nlfmPresets();
            if ischar(k) || isstring(k), k = find(strcmp({pr.name}, k), 1); end
            app.setParams(struct('nlfm_a', pr(k).a, 'nlfm_g', pr(k).g));
        end

        function out = getCache(app)
            out = app.Cache;
        end

        function showPlot(app, which)
            % which = 'output' | 'product' | 'finst' | 'spectrum': select that tab in the lower plot
            % panel ('finst' and 'spectrum' share one tab).
            switch lower(which)
                case 'product',              app.C.plotTabs.SelectedTab = app.C.tabProd;
                case {'finst', 'spectrum'},  app.C.plotTabs.SelectedTab = app.C.tabFreq;
                otherwise,                   app.C.plotTabs.SelectedTab = app.C.tabOut;
            end
        end

        function setOutputScale(app, scale)
            % scale = 'linear' | 'dB'. dB applies to |y|, so choosing it switches Re/Im to |y|.
            if strcmpi(scale, 'dB')
                if strcmp(app.P.outComp, 'abs'), app.setParam('outDb', true);
                else, app.setParams(struct('outComp', 'abs', 'outDb', true)); end
            else
                app.setParam('outDb', false);
            end
        end

        function moveTarget(app, k, R, dragging)
            % Same as dragging target k's range slider (dragging = true while the mouse is down).
            % R is in the current distance unit (km or nmi, see setParam('distUnit', ...)).
            if nargin < 4, dragging = false; end
            app.onTargetRange(k, R, dragging);
        end

        function setTime(app, t_s)
            % Move the time slider: t = time since transmission STARTS (t = 0). The output shown
            % at t is y(tau = t) with the filter's latency removed, as a radar's range gates do,
            % so an echo from range R peaks at t = 2R/c and R = c*t/2 exactly. Slider: 0 <= t < PRI.
            app.setLag(t_s);
        end

        function t_s = time(app)
            t_s = app.Lag_s;
        end

        function play(app)
            % Animate time forward (timer-driven, so the UI stays responsive).
            if app.isPlaying(), return; end
            der = app.Cache.der;
            if app.Lag_s >= (der.N_PRI - 2) * der.dt_s, app.setLag(-Inf); end   % restart at end
            app.PlayClock = tic;
            app.PlayTimer = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.03, ...
                'BusyMode', 'drop', 'TimerFcn', @(~,~) app.tick(), 'Name', 'MatchedFilterExplorerPlay');
            start(app.PlayTimer);
            app.C.play.Text = 'Pause';
        end

        function pausePlay(app)
            if ~isempty(app.PlayTimer) && isvalid(app.PlayTimer)
                stop(app.PlayTimer);  delete(app.PlayTimer);
            end
            app.PlayTimer = [];
            if isfield(app.C, 'play') && isvalid(app.C.play), app.C.play.Text = 'Play'; end
        end

        function tf = isPlaying(app)
            tf = ~isempty(app.PlayTimer) && isvalid(app.PlayTimer) && strcmp(app.PlayTimer.Running, 'on');
        end

        function close(app)
            app.pausePlay();
            if ~isempty(app.ResizeTimer) && isvalid(app.ResizeTimer)
                stop(app.ResizeTimer);  delete(app.ResizeTimer);
            end
            close@ui.TeachingAppBase(app);
        end
    end

    % =====================================================================================
    methods (Access = protected)
        function applyParams(app, newP, changed)
            % Validate; recompute the expensive part once if a non-display parameter changed;
            % rebuild display arrays; redraw at the current lag.
            S = core.paramSchema();
            dispNames = {S(strcmp({S.group}, 'display')).name};
            sigChanged = any(strcmp(changed, '*')) || ~all(ismember(changed, dispNames));
            % pulse metrics depend only on the waveform/filter, not on targets, noise or eclipse
            sceneOnly = {'targets', 'fd_hz', 'eclipseOn', 'trec_s', 'noiseOn', 'snr_db', 'seed', 'duty', 'look'};
            needM = sigChanged && (any(strcmp(changed, '*')) || ...
                ~all(ismember(changed, [dispNames, sceneOnly])) || ~isfield(app.Cache, 'M'));
            try
                [newP, der] = core.validateParams(newP);
                if sigChanged
                    sim = core.simulate(newP);     % waveform, echoes, noise, full y(tau)
                    if needM, M = core.pulseMetrics(newP); else, M = app.Cache.M; end  % PSLR etc.
                end
            catch ME
                if isfield(app.Cache, 'der'), app.syncControls(); end
                app.reportError(ME);
                return
            end
            app.P = newP;
            app.Cache.der = der;
            if sigChanged
                app.Cache.sim = sim;
                app.Cache.M = M;
            end
            app.refreshStatic();
            app.syncControls();
            app.setLag(app.Lag_s);
        end

        function lag_s = clampLag(app, lag_s)
            der = app.Cache.der;
            n   = min(max(round(lag_s / der.dt_s), 0), der.N_PRI - 1);   % slider: 0 <= t < PRI
            lag_s = n * der.dt_s;
        end

        function updateLag(app)
            % Slider path: index cached arrays and update existing handles only.
            % D.sig is the displayed received signal: complex baseband x (coarse grid) or the
            % real passband x_p (fine grid, D.U samples per coarse sample).
            der = app.Cache.der;  D = app.D;  H = app.H;
            N = der.N_PRI;  NT = der.N_T;  dt = der.dt_s;
            n  = round(app.Lag_s / dt);              % corrected lag tau, coarse samples
            nS = n * D.U;                            % the same instant on the display grid
            fixed = strcmp(app.P.view, 'fixedFilter');

            % --- plot 1: source sample index of each displayed point
            %     fixed filter: delay-line tap m holds x[n_c - m], n_c = n + N_T - 1
            %     correlation : point j shows x[n + j]
            if fixed, src = nS + D.M - 1 - D.mGrid; else, src = nS + D.mGrid; end
            idx = mod(src, D.NS) + 1;
            yl = app.laneAmp * D.laneComp(D.sig(idx)) / D.sA - app.laneOff;
            cur = src >= 0 & src < D.NS;             % this PRI; others = previous / next PRI
            yc = yl;  yc(~cur) = NaN;
            yp = yl;  yp(cur)  = NaN;
            H.sigCur.YData  = yc;
            H.sigPrev.YData = yp;
            if D.showClean                           % noise-free reference under the noisy signal
                H.sigClean.YData = app.laneAmp * D.laneComp(D.sigClean(idx)) / D.sA - app.laneOff;
            end
            if D.isPb                                % envelope |x| around the RF signal
                e = app.laneAmp * D.env(idx) / D.sA;
                H.envSig.YData = [e - app.laneOff; NaN; -e - app.laneOff];
            end
            % eclipse shading moves with the echoes: blanked source times [0, N_blank) + k*N
            if app.P.eclipseOn
                s0 = (-1:1) * N;  s1 = s0 + der.N_blank;
                if fixed
                    a = (n + NT - 1 - s1) * dt;  b = (n + NT - 1 - s0) * dt;
                else
                    a = (s0 - n) * dt;  b = (s1 - n) * dt;
                end
                [V, F] = ui.TeachingAppBase.rectPatch(a*1e6, b*1e6, -2.4, 2.4);
            else
                [V, F] = ui.TeachingAppBase.rectPatch([], [], 0, 0);
            end
            set(H.ecl1, 'Faces', F, 'Vertices', V);

            % --- plot 2: integrand = filter taps x delay-line contents; its sum is the output now
            m = (0:D.M-1).';
            if fixed, s2 = nS + D.M - 1 - m; else, s2 = nS + m; end
            ig = D.igFilt .* D.sig(mod(s2, D.NS) + 1);
            yv = D.igScale * sum(ig) * D.dtS / D.yPeak;
            if D.isPb
                v2 = ig / D.sA;
                H.intRe.YData = v2;  H.intFill.YData = [v2; D.zM];
                H.ax2.Title.String = sprintf('%s = 2y_p = %.3f   (envelope |y| = %.3f)', ...
                    D.intTitle, yv, D.envFull(mod(nS, D.NS) + 1));
            else
                v2 = real(ig) / D.sA;
                H.intRe.YData = v2;  H.intFill.YData = [v2; D.zM];
                H.intIm.YData = imag(ig) / D.sA;
                H.ax2.Title.String = sprintf('%s = y = %.3f %+.3fj,   |y| = %.3f (%.1f dB re 0 dB tgt)', ...
                    D.intTitle, real(yv), imag(yv), abs(yv), 20*log10(max(abs(yv), 1e-6)));
            end

            % --- plot 3: output built up to now (erases when moving back)
            yb = D.yComp;  yb(D.nGrid > nS) = NaN;
            prev = D.nGrid < 0;
            ycur = yb;  ycur(prev) = NaN;
            yprv = yb;  yprv(~prev) = NaN;
            H.outCur.YData  = ycur;
            H.outPrev.YData = yprv;
            xc = app.xOut(n * dt);
            H.cursor3.Value = xc;
            k = nS - D.nGrid(1) + 1;
            if k >= 1 && k <= numel(D.nGrid)
                set(H.outDot, 'XData', xc, 'YData', D.yComp(k));
            else
                set(H.outDot, 'XData', NaN, 'YData', NaN);
            end

            % --- slider and label
            t = n * dt;                                 % time since transmit start
            sl = app.C.slider;
            sl.Value = min(max(t * 1e6, sl.Limits(1)), sl.Limits(2));
            u = app.distU();
            app.C.tauLbl.Text = sprintf('Time since transmit start t = %.1f µs\n→ R = c·t/2 = %.2f %s', t*1e6, ...
                app.cLight*t/2/u.m, u.lbl);
        end
    end

    % =====================================================================================
    methods (Access = private)
        function x = xOut(app, tau_s)
            % Output-axis value for time tau_s since transmit start (= slider time):
            %   'time'  : t (us)
            %   'range' : R = c*t/2 (km or nmi, P.distUnit)
            % A causal delay-line filter would put the peak T later (when the whole echo is in
            % the line); that latency is removed, so the peak sits at the echo arrival 2R/c.
            if strcmp(app.P.axisUnit, 'range'), x = app.cLight * tau_s / 2 / app.distU().m;
            else, x = tau_s * 1e6; end
        end

        function u = distU(app)
            % Distance unit for everything the app shows.
            %   u.m   metres per displayed unit (1000 for km, 1852 for nmi), u.lbl its name
            %   u.sm, u.slbl, u.sfmt   the same for small distances (resolution, shifts):
            %   metres in km mode, nmi with 4 decimals in nmi mode
            if strcmp(app.P.distUnit, 'nmi')
                u = struct('m', 1852, 'lbl', 'nmi', 'sm', 1852, 'slbl', 'nmi', 'sfmt', '%.4f');
            else
                u = struct('m', 1e3, 'lbl', 'km', 'sm', 1, 'slbl', 'm', 'sfmt', '%.1f');
            end
        end

        % ---------------------------------------------------------------------------------
        function refreshStatic(app)
            % Rebuild display arrays and static graphics after a parameter change.
            P = app.P;  sim = app.Cache.sim;  der = app.Cache.der;  M = app.Cache.M;
            wf = sim.wf;  H = app.H;  dt = der.dt_s;  N = der.N_PRI;  NT = der.N_T;
            fixed = strcmp(P.view, 'fixedFilter');

            % ---- what plots 1-2 show: complex baseband, or the real passband (fine grid)
            D.isPb = P.passband;
            if D.isPb
                pb = core.passband(sim, P.fcRatio);
                D.U = pb.U;  D.dtS = pb.dtF;  D.M = pb.M;  D.sig = pb.xP;  D.env = pb.xEnv;
                D.sigClean = [];  D.laneComp = @(z) z;  D.igScale = 2;   % 2*y_p has envelope |y|
                if fixed, D.igFilt = pb.hP; else, D.igFilt = pb.sP; end
                filtDisp = D.igFilt;
                D.sA = max(1, max(pb.xEnv));
            else
                D.U = 1;  D.dtS = dt;  D.M = NT;  D.sig = sim.scene.x;  D.env = [];
                D.sigClean = sim.scene.x_clean;  csel = P.sigComp;
                D.laneComp = @(z) MatchedFilterExplorer.comp(z, csel);  D.igScale = 1;
                if fixed, D.igFilt = wf.h; else, D.igFilt = conj(wf.s_ref); end
                filtDisp = D.laneComp(D.igFilt);
                D.sA = max(1, max(abs(sim.scene.x)));   % lane scale: 0 dB target amplitude = 1
            end
            D.NS = N * D.U;
            D.showClean = ~D.isPb && P.noiseOn;
            onoff = @(b) matlab.lang.OnOffSwitchState(b);

            % ---- plots 1-2 axis: same width as the output window, centred on the filter
            span = max(der.margin_s + P.zoom * der.PRI_s, 3 * der.T_s);
            uMin = der.T_s/2 - span/2;
            D.mGrid = (round(uMin/D.dtS) : round((uMin + span)/D.dtS)).';
            D.u_us  = D.mGrid * D.dtS * 1e6;
            uT = (0:D.M-1).' * D.dtS * 1e6;
            MatchedFilterExplorer.sset(H.filt, 'XData', uT, 'YData', app.laneAmp * filtDisp + app.laneOff);
            H.filt.Visible = onoff(P.showH);
            [V, F] = ui.TeachingAppBase.rectPatch(0, der.T_s*1e6, -2.4, 2.4);
            MatchedFilterExplorer.sset(H.win1, 'Faces', F, 'Vertices', V);
            [V, F] = ui.TeachingAppBase.rectPatch(0, der.T_s*1e6, -1.2, 1.2);
            MatchedFilterExplorer.sset(H.win2, 'Faces', F, 'Vertices', V);
            nanU = nan(size(D.u_us));
            MatchedFilterExplorer.setX(H.sigCur, D.u_us);
            MatchedFilterExplorer.setX(H.sigPrev, D.u_us);
            MatchedFilterExplorer.setX(H.sigClean, D.u_us);  H.sigClean.Visible = onoff(D.showClean);
            MatchedFilterExplorer.setX(H.envSig, [D.u_us; NaN; D.u_us]);  H.envSig.Visible = onoff(D.isPb);
            MatchedFilterExplorer.setX(H.intRe, uT);
            MatchedFilterExplorer.setX(H.intFill, [uT; flipud(uT)]);
            D.zM = zeros(D.M, 1);
            MatchedFilterExplorer.setX(H.intIm, uT);  H.intIm.Visible = onoff(~D.isPb);
            xl = [D.u_us(1), D.u_us(end)];
            D.natX1 = xl;
            app.keepOrSetLimits(H.ax1, xl, [], app.D, 'natX1', '');
            lh = [H.win1 H.ecl1 H.filt H.sigCur H.sigPrev];
            if D.showClean, lh(end+1) = H.sigClean; end
            if D.isPb, lh(end+1) = H.envSig; end
            app.setLegend(H.ax1, lh, 'a1');
            if D.isPb
                H.intFill.DisplayName = 'integrand (real)';
                app.setLegend(H.ax2, H.intFill, 'a2');
            else
                H.intFill.DisplayName = 'Re\{integrand\}  (area = Re y)';
                app.setLegend(H.ax2, [H.intFill H.intIm], 'a2');
            end
            if D.isPb, cs = 'real RF'; else, cs = [P.sigComp '\{\cdot\}']; end
            yTxt = 2.65;
            if fixed
                H.ax1.Title.String = sprintf(['Receiver: the matched filter (fixed taps) and the received signal ' ...
                    'flowing through its delay line   [%s]'], cs);
                H.ax1.YTickLabel = {'received x', 'filter h'};
                MatchedFilterExplorer.sset(H.txtLeft,  'Position', [D.u_us(1) + 2, yTxt], 'String', ...
                    'not yet received \rightarrow', 'HorizontalAlignment', 'left');
                MatchedFilterExplorer.sset(H.txtBox,   'Position', [der.T_s*1e6/2, yTxt], 'String', ...
                    'matched filter (delay line, length T)');
                MatchedFilterExplorer.sset(H.txtRight, 'Position', [D.u_us(end) - 2, yTxt], 'String', ...
                    '\rightarrow already passed', 'HorizontalAlignment', 'right');
                H.ax1.XLabel.String = ['newest sample enters the filter on the left, so an echo appears ' ...
                    'time-reversed inside it'];
                D.intTitle = 'Area of filter taps \times delay line';
            else
                H.ax1.Title.String = sprintf(['Correlation form: fixed reference s^*(t), received signal ' ...
                    'x(t+\\tau) slides left as time advances (no reversal)   [%s]'], cs);
                H.ax1.YTickLabel = {'received x', 'reference s^*'};
                MatchedFilterExplorer.sset(H.txtLeft,  'Position', [D.u_us(1) + 2, yTxt], 'String', ...
                    '\leftarrow  already correlated', 'HorizontalAlignment', 'left');
                MatchedFilterExplorer.sset(H.txtBox,   'Position', [der.T_s*1e6/2, yTxt], 'String', 'reference pulse s^*(t), length T');
                MatchedFilterExplorer.sset(H.txtRight, 'Position', [D.u_us(end) - 2, yTxt], 'String', ...
                    'arrives later  \leftarrow', 'HorizontalAlignment', 'right');
                H.ax1.XLabel.String = 'the received signal slides left past the fixed reference as time advances';
                D.intTitle = 'Area of s^*(t) \times x(t+\tau)';
            end
            H.ax2.XLabel.String = 'the shaded area is the filter output at this instant';
            if D.isPb
                H.ax1.Title.String = {sprintf(['PASSBAND view: carrier scaled down for display, f_c = %.2f MHz ' ...
                    '= %g B (a real radar uses hundreds of MHz); dashed = envelope |x|'], pb.fc/1e6, P.fcRatio), ...
                    H.ax1.Title.String};
            end

            % ---- plot 3: output on [-margin, zoom*PRI] (display grid: D.U samples per coarse one)
            nm = round(der.margin_s / dt);
            nMax = min(round(P.zoom * der.PRI_s / dt), N - 1);
            D.nGrid = (-nm*D.U : nMax*D.U).';
            % Normalize to the noise-free peak of a full (uneclipsed) 0 dB target,
            % |sum s_tx r* dt|, so target levels, eclipse and mismatch losses read directly in dB.
            D.yPeak = abs(wf.peak0);
            iG = mod(D.nGrid, D.NS) + 1;
            if D.isPb
                D.yComp = pb.yP(iG) / D.yPeak;           % 2*y_p: real, carrier-rate oscillation
                D.envFull = pb.yEnv / D.yPeak;
                env = D.envFull(iG);
                yTop = 1.05 * max(1, max(env));  yl = [-yTop, yTop];
                ylab = 'passband output 2y_p (re 0 dB target)';
                yGhostX = [];  yGhost = [env; NaN; -env];
                yCleanD = nan(size(iG));
            else
                yn  = sim.y(iG) / D.yPeak;
                ynC = sim.yClean(iG) / D.yPeak;
                yTop = 1.05 * max(1, max(abs(sim.y)) / D.yPeak);   % room for summed / noisy peaks
                switch P.outComp
                    case 'abs'
                        if P.outDb
                            f = @(z) 20*log10(max(abs(z), 1e-4));  yl = [-60, 20*log10(yTop) + 3];
                            ylab = '|y| (dB re 0 dB target)';
                        else
                            f = @abs;  yl = [0, yTop];  ylab = '|y| (re 0 dB target)';
                        end
                    case 'Re', f = @real;  yl = [-yTop, yTop];  ylab = 'Re\{y\} (re 0 dB target)';
                    case 'Im', f = @imag;  yl = [-yTop, yTop];  ylab = 'Im\{y\} (re 0 dB target)';
                end
                D.yComp = f(yn);  yCleanD = f(ynC);
                yGhostX = [];  yGhost = D.yComp;
            end
            D.xOut = app.xOut(D.nGrid * D.dtS);
            if D.isPb
                MatchedFilterExplorer.sset(H.ghost, 'XData', [D.xOut; NaN; D.xOut], 'YData', yGhost, 'Visible', 'on', ...
                    'DisplayName', 'envelope = baseband |y|', 'Color', [0.2 0.2 0.55], 'LineStyle', '--');
            else
                MatchedFilterExplorer.sset(H.ghost, 'XData', D.xOut, 'YData', yGhost, 'Visible', onoff(P.ghost), ...
                    'DisplayName', 'full output (ghost)', 'Color', app.colGhost, 'LineStyle', '-');
            end
            MatchedFilterExplorer.sset(H.cleanRef, 'XData', D.xOut, 'YData', yCleanD, 'Visible', onoff(D.showClean));
            MatchedFilterExplorer.setX(H.outCur, D.xOut);
            MatchedFilterExplorer.setX(H.outPrev, D.xOut);
            D.natX3 = [D.xOut(1), D.xOut(end)];  D.natY3 = yl;
            app.keepOrSetLimits(H.ax3, D.natX3, yl, app.D, 'natX3', 'natY3');
            H.ax3.YLabel.String = ylab;
            isRange = strcmp(P.axisUnit, 'range');
            if isRange
                H.ax3.XLabel.String = sprintf('Range R = c t/2 (%s)   (grey dashed: previous PRI)', app.distU().lbl);
            else
                H.ax3.XLabel.String = 'Time since transmit start t (\mus)   (grey dashed: previous PRI)';
            end
            if fixed, eq = sim.mf.eqFixed; else, eq = sim.mf.eqCorr; end
            H.ax3.Title.String = ['Matched-filter output    ' eq];
            % target markers (one NaN-separated line) and labels
            tg = sim.scene.tgt;
            tx = arrayfun(@(t) app.xOut(t.delayWrapped_s), tg);   % true delays / ranges
            vline = @(x) deal(reshape([x; x; nan(size(x))], [], 1), ...
                reshape(repmat([yl(1); yl(2); NaN], 1, numel(x)), [], 1));
            [X, Y] = vline(tx);
            MatchedFilterExplorer.sset(H.tgt3, 'XData', X, 'YData', Y);
            % measured: where the output actually peaks. Without Doppler this is the true delay
            % (filter latency removed); with Doppler, range-Doppler coupling moves it.
            pk = arrayfun(@(t) t.peakDelay_s, tg);  pk = pk(~isnan(pk));
            [X, Y] = vline(app.xOut(pk));
            MatchedFilterExplorer.sset(H.meas3, 'XData', X, 'YData', Y);
            MatchedFilterExplorer.sset(H.arr3, 'XData', NaN, 'YData', NaN, 'Visible', 'off');
            if isRange
                H.tgt3.DisplayName = 'true range R_k';
                H.meas3.DisplayName = 'measured range (output peak)';
            else
                H.tgt3.DisplayName = 'true echo delay t_k = 2R_k/c';
                H.meas3.DisplayName = 'measured delay (output peak)';
            end
            % Labels: red = true range (at the red line), orange = measured range (at the orange
            % line). Each sits on the outer side of its own line, so they never overlap: when the
            % peak is earlier than the true delay (shift <= 0) the orange label goes left and the
            % red one right; when the lines cross (shift > 0) the two swap sides.
            if numel(H.tgtTxt) ~= numel(tg) || ~all(isgraphics(H.tgtTxt)) || ~all(isgraphics(H.measTxt))
                delete(H.tgtTxt(isgraphics(H.tgtTxt)));  delete(H.measTxt(isgraphics(H.measTxt)));
                H.tgtTxt = gobjects(1, numel(tg));  H.measTxt = gobjects(1, numel(tg));
                for k = 1:numel(tg)
                    H.tgtTxt(k) = text(H.ax3, 0, 0, '', 'Color', [0.8 0 0], 'VerticalAlignment', 'top', ...
                        'FontSize', 10, 'Clipping', 'on', 'Tag', sprintf('trueLabel%d', k));
                    H.measTxt(k) = text(H.ax3, 0, 0, '', 'Color', app.colMeas, 'VerticalAlignment', 'top', ...
                        'FontSize', 10, 'Clipping', 'on', 'Tag', sprintf('measLabel%d', k));
                end
            end
            u = app.distU();
            for k = 1:numel(tg)
                yk = yl(2) - mod(k-1, 3) * 0.09 * diff(yl);     % stagger so close labels don't overlap
                lbl = sprintf('T%d (%.2f %s)', k, app.cLight*tg(k).delayWrapped_s/2/u.m, u.lbl);
                if tg(k).wrapped, lbl = [lbl ' (wrapped)']; end
                sh = tg(k).peakShift_s;
                measLeft = ~(sh > 0);                         % NaN (eclipsed) counts as left
                [trueAl, measAl] = deal('left', 'right');
                if ~measLeft, [trueAl, measAl] = deal('right', 'left'); end
                MatchedFilterExplorer.sset(H.tgtTxt(k), 'Position', [tx(k), yk, 0], ...
                    'String', MatchedFilterExplorer.pad(lbl, trueAl), 'HorizontalAlignment', trueAl);
                if isnan(sh)
                    MatchedFilterExplorer.sset(H.measTxt(k), 'String', '', 'Visible', 'off');
                else
                    mlbl = sprintf('T%d (%.2f %s)', k, app.cLight*tg(k).peakDelay_s/2/u.m, u.lbl);
                    MatchedFilterExplorer.sset(H.measTxt(k), 'Position', [app.xOut(tg(k).peakDelay_s), yk, 0], ...
                        'String', MatchedFilterExplorer.pad(mlbl, measAl), 'HorizontalAlignment', measAl, ...
                        'Visible', 'on');
                end
            end
            % blanked delays (eclipse): [0, T+t_rec), and echoes that run past the PRI end
            if P.eclipseOn && isRange
                % delays whose echoes are (partly) blanked
                a = [0, der.PRI_s - der.T_s, -der.T_s];  b = [der.N_blank*dt, der.PRI_s, 0];
                [V, F] = ui.TeachingAppBase.rectPatch(app.xOut(a), app.xOut(b), yl(1), yl(2));
                H.ecl3.DisplayName = 'eclipsed ranges';
            elseif P.eclipseOn
                % times when the receiver is off: [0, T + t_rec) of this and the next PRI
                a = [0, der.PRI_s];  b = a + der.N_blank*dt;
                [V, F] = ui.TeachingAppBase.rectPatch(a*1e6, b*1e6, yl(1), yl(2));
                H.ecl3.DisplayName = 'receiver blanked';
            else
                [V, F] = ui.TeachingAppBase.rectPatch([], [], 0, 0);
            end
            MatchedFilterExplorer.sset(H.ecl3, 'Faces', F, 'Vertices', V);
            lh = [H.ecl3 H.ghost H.outPrev H.outCur];
            if D.showClean, lh(end+1) = H.cleanRef; end
            lh = [lh H.tgt3 H.meas3 H.cursor3];
            app.setLegend(H.ax3, lh, 'a3');

            % ---- plot 4: instantaneous frequency and spectrum of the transmitted pulse
            D.natX4a = [0, der.T_s*1e6];
            if strcmp(P.modulation, 'PhaseCode')
                MatchedFilterExplorer.sset(H.finst, 'XData', wf.t_s*1e6, 'YData', wf.phase_deg);
                D.natY4a = [-200 200];
                H.ax4a.Title.String = 'Chip phase \phi(t)';  H.ax4a.YLabel.String = 'deg';
            else
                MatchedFilterExplorer.sset(H.finst, 'XData', wf.t_s*1e6, 'YData', wf.finst_hz/1e6);
                D.natY4a = [-0.6, 0.6] * P.bw_hz / 1e6;
                H.ax4a.Title.String = 'Instantaneous frequency f(t)';  H.ax4a.YLabel.String = 'MHz';
            end
            app.keepOrSetLimits(H.ax4a, D.natX4a, D.natY4a, app.D, 'natX4a', 'natY4a');
            nfft = 2^nextpow2(8*NT);
            S = fftshift(abs(fft(wf.s_tx, nfft)));
            fr = ((0:nfft-1).' - nfft/2) / nfft * der.fs_hz;
            MatchedFilterExplorer.sset(H.spec, 'XData', fr/1e6, 'YData', 20*log10(S/max(S) + 1e-12));
            D.natX4b = [-1, 1] * P.bw_hz / 1e6;  D.natY4b = [-50 3];
            app.keepOrSetLimits(H.ax4b, D.natX4b, D.natY4b, app.D, 'natX4b', 'natY4b');

            % ---- readouts
            c = app.cLight;  u = app.distU();  um = u.m;  ul = u.lbl;
            sfmt = @(m) sprintf([u.sfmt ' %s'], m / u.sm, u.slbl);    % small distance, e.g. 300.0 m / 0.1620 nmi
            if P.eclipseOn
                blind = sprintf('full %.1f-%.1f %s; partial %.1f-%.1f, %.1f-%.1f %s', ...
                    c*der.blindFull_s/2/um, ul, c*der.blindPartial_s(1,:)/2/um, c*der.blindPartial_s(2,:)/2/um, ul);
            else
                blind = 'eclipse off';
            end
            shfmt = @(sh) sprintf(['%+.3f µs (%+' u.sfmt(2:end) ' %s)'], sh*1e6, c*sh/2/u.sm, u.slbl);
            if isempty(tg)
                meas = 'no targets';
            elseif isnan(tg(1).peakShift_s)
                meas = 'T1 fully eclipsed';
            else
                meas = sprintf('%s at f_d = %g Hz', shfmt(tg(1).peakShift_s), tg(1).fd_hz);
            end
            sgn = 1 - 2*strcmp(P.chirpDir, 'down');
            switch P.modulation
                case 'LFM'
                    fd1 = P.fd_hz;  if ~isempty(tg), fd1 = tg(1).fd_hz; end
                    cpl = shfmt(-sgn * fd1 * der.T_s / P.bw_hz);   % up-chirp: +fd -> peak earlier
                case 'NLFM'
                    cpl = 'n/a: no single chirp slope (see measured)';
                case 'Rect'
                    cpl = 'none in theory; once |f_d|T > ~1 the peak breaks up (see measured)';
                otherwise
                    cpl = 'n/a for phase codes (see measured)';
            end
            gain = 10*log10(NT);
            if strcmp(P.modulation, 'Rect')
                gstr = sprintf('%.1f dB = 10log10(T fs)', gain);
            else
                gstr = sprintf('%.1f dB = %.1f (BT) + %.1f (fs/B)', gain, der.cg_db, 10*log10(der.fs_hz/P.bw_hz));
            end
            wl = 10*log10(abs(sum(wf.s_tx .* conj(wf.s_ref)))^2 / (NT * sum(abs(wf.s_ref).^2)));
            rd = {
                'Waveform',                        wf.label
                'Time-bandwidth BT',               sprintf('%.1f', der.BT)
                'Compression gain 10log10(BT)',    sprintf('%.1f dB', der.cg_db)
                'Resolution (theory)',             sfmt(der.res_m)
                'Measured -3 dB width',            sprintf('%.3f µs = %s', M.w3_s*1e6, sfmt(M.w3_m))
                'PSLR / ISLR',                     sprintf('%.1f / %.1f dB', M.pslr_db, M.islr_db)
                'Window loss (SNR)',               sprintf('%.2f dB', wl)
                'Matched-filter SNR gain',         gstr
                'PRI / PRF / duty',                sprintf('%.1f µs / %.1f Hz / %.4f', der.PRI_s*1e6, der.prf_hz, der.duty)
                'Unambiguous range cPRI/2',        sprintf('%.2f %s', der.Runamb_m/um, ul)
                'fs / samples per T / per PRI',    sprintf('%.2f MHz / %d / %d', der.fs_hz/1e6, NT, N)
                'Blind ranges',                    blind
                'Doppler peak shift, T1 (measured)', meas
                'LFM theory -f_d T/B',             cpl};
            dragging = app.DragTarget > 0;      % tables refresh on release, not on every drag step
            if ~dragging, MatchedFilterExplorer.sset(app.C.readout, 'Data', rd); end
            K = numel(tg);  Sn = sim.snr;
            Tc = cell(K, 7);
            for k = 1:K
                tk = sprintf('%.2f', tg(k).delayWrapped_s*1e6);
                if tg(k).wrapped, tk = [tk ' (wrap)']; end
                if isnan(Sn(k).measOut_db), ms = 'noise off'; else, ms = sprintf('%.1f', Sn(k).measOut_db); end
                if isnan(tg(k).peakShift_s), ps = 'eclipsed'; else, ps = sprintf('%+.3f', tg(k).peakShift_s*1e6); end
                Tc(k, :) = {k, tk, sprintf('%.1f', Sn(k).inSNR_db), sprintf('%.1f', Sn(k).predOut_db), ...
                    ms, sprintf('%.2f', tg(k).eclLoss_db), ps};
            end
            if ~dragging, MatchedFilterExplorer.sset(app.C.tgtInfo, 'Data', Tc); end
            pt = P.targets;
            if dragging
                % leave the targets table until the slider is released
            elseif isempty(pt)
                MatchedFilterExplorer.sset(app.C.tgt, 'Data', zeros(0, 5));
            else
                MatchedFilterExplorer.sset(app.C.tgt, 'Data', [[pt.delay_s].'*1e6, c*[pt.delay_s].'/2/um, ...
                    [pt.amp_db].', [pt.phase_deg].', [pt.fd_hz].']);
            end

            MatchedFilterExplorer.sset(app.C.tgt, 'ColumnName', {'Delay (µs)', sprintf('Range (%s)', ul), ...
                'Amp (dB)', 'Phase (°)', 'Doppler (Hz)'});
            app.syncTargetSliders(der);

            % ---- time-slider limits (always in us); ticks sized to the slider's width
            lim = [0, der.PRI_s - dt] * 1e6;   % time since transmit start
            MatchedFilterExplorer.sset(app.C.slider, 'Limits', lim);
            app.updateTimeTicks();
            app.D = D;
            app.H = H;
        end

        % ---------------------------------------------------------------------------------
        function syncControls(app)
            % Push P into the controls (programmatic Value changes do not fire callbacks).
            P = app.P;  C = app.C;
            MatchedFilterExplorer.sset(C.modulation, 'Value', P.modulation);
            der = app.Cache.der;
            isPc = strcmp(P.modulation, 'PhaseCode');
            if isPc, Teff = der.T_s; else, Teff = P.pw_s; end   % phase code: T = N/B
            MatchedFilterExplorer.sset(C.pw, 'Value', Teff * 1e6);
            MatchedFilterExplorer.sset(C.pw, 'Enable', matlab.lang.OnOffSwitchState(~isPc));
            MatchedFilterExplorer.sset(C.pwSl, 'Value', min(max(Teff * 1e6, C.pwSl.Limits(1)), C.pwSl.Limits(2)));
            MatchedFilterExplorer.sset(C.pwSl, 'Enable', matlab.lang.OnOffSwitchState(~isPc));
            prf = P.duty / Teff;                         % nominal PRF (before sample snapping)
            MatchedFilterExplorer.sset(C.prf, 'Value', min(max(prf, C.prf.Limits(1)), C.prf.Limits(2)));
            MatchedFilterExplorer.sset(C.prfSl, 'Value', min(max(prf, C.prfSl.Limits(1)), C.prfSl.Limits(2)));
            MatchedFilterExplorer.sset(C.bw, 'Value', P.bw_hz / 1e6);
            MatchedFilterExplorer.sset(C.bwSl, 'Value', min(max(P.bw_hz / 1e6, C.bwSl.Limits(1)), C.bwSl.Limits(2)));
            MatchedFilterExplorer.sset(C.chirpDir, 'Value', P.chirpDir);
            MatchedFilterExplorer.sset(C.a, 'Value', P.nlfm_a);  MatchedFilterExplorer.sset(C.g, 'Value', P.nlfm_g);
            MatchedFilterExplorer.sset(C.aSl, 'Value', P.nlfm_a);  MatchedFilterExplorer.sset(C.gSl, 'Value', P.nlfm_g);
            pr = core.nlfmPresets();
            k = find(abs([pr.a] - P.nlfm_a) < 1e-9 & abs([pr.g] - P.nlfm_g) < 1e-9, 1);
            if isempty(k), MatchedFilterExplorer.sset(C.nlfmPreset, 'Value', 0); else, MatchedFilterExplorer.sset(C.nlfmPreset, 'Value', k); end
            isNl = strcmp(P.modulation, 'NLFM');
            onoff = matlab.lang.OnOffSwitchState(isNl);
            MatchedFilterExplorer.sset(C.a, 'Enable', onoff);  MatchedFilterExplorer.sset(C.g, 'Enable', onoff);  MatchedFilterExplorer.sset(C.nlfmPreset, 'Enable', onoff);
            MatchedFilterExplorer.sset(C.aSl, 'Enable', onoff);  MatchedFilterExplorer.sset(C.gSl, 'Enable', onoff);
            MatchedFilterExplorer.sset(C.chirpDir, 'Enable', matlab.lang.OnOffSwitchState(any(strcmp(P.modulation, {'LFM', 'NLFM'}))));
            MatchedFilterExplorer.sset(C.code, 'Value', P.code);
            if strcmp(P.code, 'Barker'), want = [2 3 4 5 7 11 13]; else, want = (2:8).^2; end
            if ~isequal(C.codeLen.ItemsData, want)
                if strcmp(P.code, 'Barker')
                    C.codeLen.Items = arrayfun(@num2str, want, 'UniformOutput', false);
                else
                    C.codeLen.Items = arrayfun(@(m) sprintf('M = %d (%d chips)', m, m^2), 2:8, 'UniformOutput', false);
                end
                C.codeLen.ItemsData = want;
            end
            if ismember(P.codeLen, C.codeLen.ItemsData), MatchedFilterExplorer.sset(C.codeLen, 'Value', P.codeLen); end
            MatchedFilterExplorer.sset(C.code, 'Enable', matlab.lang.OnOffSwitchState(isPc));
            MatchedFilterExplorer.sset(C.codeLen, 'Enable', matlab.lang.OnOffSwitchState(isPc));
            MatchedFilterExplorer.sset(C.passband, 'Value', P.passband);
            MatchedFilterExplorer.sset(C.fcRatio, 'Value', P.fcRatio);
            MatchedFilterExplorer.sset(C.fcRatio, 'Enable', matlab.lang.OnOffSwitchState(P.passband));
            MatchedFilterExplorer.sset(C.speed, 'Value', P.playRate * der.PRI_s * 1e6);
            MatchedFilterExplorer.sset(C.duty, 'Value', P.duty);
            MatchedFilterExplorer.sset(C.dutySl, 'Value', min(max(P.duty, C.dutySl.Limits(1)), C.dutySl.Limits(2)));
            if ~ismember(P.osf, C.osf.ItemsData)
                C.osf.Items{end+1} = num2str(P.osf);
                C.osf.ItemsData(end+1) = P.osf;
            end
            MatchedFilterExplorer.sset(C.osf, 'Value', P.osf);
            MatchedFilterExplorer.sset(C.fd, 'Value', P.fd_hz / 1e3);   % kHz
            fdLim = [-1 1] * floor(P.bw_hz / 2 / 1e3 / 0.5 + 1e-9) * 0.5;   % |fd| <= B/2, on the 0.5 kHz grid
            if ~isequal(C.fdSl.Limits, fdLim) || numel(C.fdSl.MajorTicks) ~= 5
                C.fdSl.Limits = fdLim;
                C.fdSl.MajorTicks = fdLim(2) * [-1 -0.5 0 0.5 1];
                C.fdSl.MajorTickLabels = arrayfun(@(v) sprintf('%g', round(v, 4, 'significant')), ...
                    C.fdSl.MajorTicks, 'UniformOutput', false);
            end
            MatchedFilterExplorer.sset(C.fdSl, 'Value', min(max(P.fd_hz / 1e3, fdLim(1)), fdLim(2)));
            MatchedFilterExplorer.sset(C.mfWindow, 'Value', P.mfWindow);
            MatchedFilterExplorer.sset(C.windowPlacement, 'Value', P.windowPlacement);
            MatchedFilterExplorer.sset(C.eclipseOn, 'Value', P.eclipseOn);
            MatchedFilterExplorer.sset(C.trec, 'Value', P.trec_s * 1e6);
            MatchedFilterExplorer.sset(C.noiseOn, 'Value', P.noiseOn);
            MatchedFilterExplorer.sset(C.snr, 'Value', P.snr_db);
            MatchedFilterExplorer.sset(C.snrSl, 'Value', P.snr_db);
            MatchedFilterExplorer.sset(C.view, 'Value', P.view);
            MatchedFilterExplorer.sset(C.sigRe, 'Value', strcmp(P.sigComp, 'Re'));
            MatchedFilterExplorer.sset(C.sigIm, 'Value', strcmp(P.sigComp, 'Im'));
            MatchedFilterExplorer.sset(C.outComp, 'Value', P.outComp);
            MatchedFilterExplorer.sset(C.outDb, 'Value', P.outDb);
            MatchedFilterExplorer.sset(C.outDb, 'Enable', matlab.lang.OnOffSwitchState(strcmp(P.outComp, 'abs')));
            MatchedFilterExplorer.sset(C.ghost, 'Value', P.ghost);
            MatchedFilterExplorer.sset(C.showH, 'Value', P.showH);
            MatchedFilterExplorer.sset(C.axisUnit, 'Value', P.axisUnit);
            MatchedFilterExplorer.sset(C.distUnit, 'Value', P.distUnit);
            MatchedFilterExplorer.sset(C.zoom, 'Value', P.zoom);
            MatchedFilterExplorer.sset(C.margin, 'Value', der.margin_s * 1e6);
            outOn = matlab.lang.OnOffSwitchState(~P.passband);    % passband output is linear, real
            MatchedFilterExplorer.sset(C.outComp, 'Enable', outOn);  MatchedFilterExplorer.sset(C.sigRe, 'Enable', outOn);  MatchedFilterExplorer.sset(C.sigIm, 'Enable', outOn);
            if P.passband, MatchedFilterExplorer.sset(C.outDb, 'Enable', 'off'); end
            isDb = P.outDb && strcmp(P.outComp, 'abs') && ~P.passband;
            MatchedFilterExplorer.sset(C.scaleLin, 'Value', ~isDb);
            MatchedFilterExplorer.sset(C.scaleDb, 'Value', isDb);
            MatchedFilterExplorer.sset(C.scaleDb, 'Enable', outOn);
        end

        % ---------------------------------------------------------------------------------
        function onCtl(app, name, value)
            app.setParam(name, value);
        end

        function onPrf(app, prf)
            % PRF slider/box: keep the duty factor, so T = d / PRF.
            % Phase codes fix T = N/B, so there the PRF changes the duty factor: d = T * PRF.
            if strcmp(app.P.modulation, 'PhaseCode')
                app.setParam('duty', app.Cache.der.T_s * prf);
            else
                app.setParams(struct('pw_s', app.P.duty / prf, 'look', 0));
            end
        end

        function onBw(app, B_mhz)
            % Bandwidth: if the global Doppler would fall outside +-B/2, pull it to the edge
            % (instead of rejecting every step of a drag).
            b = B_mhz * 1e6;
            app.setParams(struct('bw_hz', b, 'fd_hz', min(max(app.P.fd_hz, -b/2), b/2)));
        end

        function onDuty(app, d)
            % Duty factor: keep the PRF (GetParams convention), so T = d / PRF.
            % Phase codes: T is fixed by the code, so the PRF follows.
            if strcmp(app.P.modulation, 'PhaseCode')
                app.setParam('duty', d);
            else
                prf = app.P.duty / app.P.pw_s;
                app.setParams(struct('duty', d, 'pw_s', d / prf, 'look', 0));
            end
        end

        function setLegend(app, ax, h, key)
            % Rebuilding a legend costs ~50 ms; only do it when its entries change.
            k = strjoin(arrayfun(@(x) get(x, 'DisplayName'), h, 'UniformOutput', false), '|');
            if ~isfield(app.LegKey, key) || ~strcmp(app.LegKey.(key), k)
                legend(ax, h, 'Location', 'eastoutside');
                app.LegKey.(key) = k;
            end
        end

        function keepOrSetLimits(~, ax, natX, natY, oldD, fx, fy)
            % Keep the user's zoom if the natural window is unchanged; otherwise show the new one.
            zoomed = false;
            if isfield(oldD, fx) && isequal(oldD.(fx), natX)
                zoomed = any(abs(ax.XLim - natX) > 1e-9 * max(1, max(abs(natX))));
                if ~isempty(fy) && isfield(oldD, fy)
                    zoomed = zoomed || any(abs(ax.YLim - oldD.(fy)) > 1e-9 * max(1, max(abs(oldD.(fy)))));
                end
            end
            if ~zoomed
                ax.XLim = natX;
                if ~isempty(natY), ax.YLim = natY; end
            end
        end

        function syncTargetSliders(app, der)
            % One range slider per target, limited to one PRI (unambiguous range). Rebuilt only
            % when the number of targets changes; the slider being dragged is not moved.
            C = app.C;  tg = app.P.targets;  K = numel(tg);
            u = app.distU();
            Rmax = app.cLight * (der.PRI_s - der.dt_s) / 2 / u.m;     % in the display unit
            if numel(C.tgtSl) ~= K
                delete(C.tgtSL.Children);
                C.tgtSl = gobjects(1, K);  C.tgtEd = gobjects(1, K);
                C.tgtSL.RowHeight = repmat({38}, 1, max(K, 1));
                for k = 1:K
                    lb = uilabel(C.tgtSL, 'Text', sprintf('T%d', k), 'FontWeight', 'bold');
                    lb.Layout.Row = k;  lb.Layout.Column = 1;
                    C.tgtSl(k) = uislider(C.tgtSL, 'MinorTicks', [], 'Interruptible', 'off', ...
                        'BusyAction', 'cancel', 'ValueChangingFcn', @(~,e) app.onTargetRange(k, e.Value, true), ...
                        'ValueChangedFcn', @(s,~) app.onTargetRange(k, s.Value, false), ...
                        'Tooltip', 'Target range within one PRI');
                    C.tgtSl(k).Layout.Row = k;  C.tgtSl(k).Layout.Column = 2;
                    C.tgtEd(k) = uieditfield(C.tgtSL, 'numeric', 'ValueDisplayFormat', ['%.2f ' u.lbl], ...
                        'ValueChangedFcn', @(s,~) app.onTargetRange(k, s.Value, false));
                    C.tgtEd(k).Layout.Row = k;  C.tgtEd(k).Layout.Column = 3;
                end
                app.C = C;
            end
            for k = 1:K
                sl = C.tgtSl(k);
                if ~isequal(sl.UserData, {Rmax, u.lbl})
                    sl.Limits = [0, Rmax];
                    C.tgtEd(k).ValueDisplayFormat = ['%.2f ' u.lbl];
                    sl.MajorTicks = linspace(0, Rmax, 5);
                    sl.MajorTickLabels = arrayfun(@(v) sprintf('%.0f', v), sl.MajorTicks, 'UniformOutput', false);
                    C.tgtEd(k).Limits = [0, Rmax];
                    sl.UserData = {Rmax, u.lbl};
                end
                Rk = min(app.cLight * app.Cache.sim.scene.tgt(k).delayWrapped_s / 2 / u.m, Rmax);
                if k ~= app.DragTarget, sl.Value = Rk; end
                C.tgtEd(k).Value = Rk;
            end
        end

        function onTargetRange(app, k, R, dragging)
            % Move target k to range R (display unit, within one PRI); the scene is recomputed live.
            if dragging, app.DragTarget = k; else, app.DragTarget = 0; end
            tg = app.P.targets;
            tg(k).delay_s = 2 * R * app.distU().m / app.cLight;
            app.setParam('targets', tg);
        end

        function updateTimeTicks(app)
            % Round-numbered ticks (1, 2 or 5 x 10^k) with enough room for every label at the
            % slider's current on-screen width; re-run when the window is resized.
            sl = app.C.slider;  lim = sl.Limits;  span = diff(lim);
            w = sl.Position(3);                                            % px, current layout
            labelPx = 7 * numel(sprintf('%.0f', max(abs(lim)))) + 18;    % label width + gap
            maxN = max(2, floor(w / labelPx));
            e = floor(log10(span));
            steps = sort(reshape(10.^(e-2:e+1).' * [1 2 5], 1, []));
            st = steps(find(span ./ steps <= maxN, 1));
            MatchedFilterExplorer.sset(sl, 'MajorTicks', (st*ceil(lim(1)/st) : st : lim(2)) + 0, ...
                'MinorTicks', []);                                        % +0 turns -0 into 0
        end

        function resetZoom(app)
            D = app.D;  H = app.H;
            H.ax1.XLim = D.natX1;
            H.ax3.XLim = D.natX3;  H.ax3.YLim = D.natY3;
            H.ax4a.XLim = D.natX4a;  H.ax4a.YLim = D.natY4a;
            H.ax4b.XLim = D.natX4b;  H.ax4b.YLim = D.natY4b;
        end

        function onFigureResize(app)
            % The grid re-lays out after this callback, so recompute the ticks a moment later
            % (one-shot timer, restarted while the user keeps resizing).
            if ~isfield(app.C, 'slider') || ~isfield(app.Cache, 'der'), return; end
            if ~isempty(app.ResizeTimer) && isvalid(app.ResizeTimer)
                stop(app.ResizeTimer);  delete(app.ResizeTimer);
            end
            app.ResizeTimer = timer('StartDelay', 0.3, 'ExecutionMode', 'singleShot', ...
                'TimerFcn', @(~,~) app.afterResize(), 'Name', 'MatchedFilterExplorerResize');
            start(app.ResizeTimer);
        end

        function afterResize(app)
            if ~isempty(app.Figure) && isvalid(app.Figure) && isvalid(app.C.slider)
                app.updateTimeTicks();
            end
        end

        function onCode(app, code)
            if strcmp(code, 'Barker'), len = 13; else, len = 16; end
            app.setParams(struct('code', code, 'codeLen', len));
        end

        function onSpeed(app, us_per_s)
            app.setParam('playRate', us_per_s * 1e-6 / app.Cache.der.PRI_s);
        end

        function onPlayButton(app)
            if app.isPlaying(), app.pausePlay(); else, app.play(); end
        end

        function onReset(app)
            app.pausePlay();
            app.setLag(-Inf);
        end

        function tick(app)
            % Timer step: advance time by playRate * PRI per real second.
            if isempty(app.Figure) || ~isvalid(app.Figure), app.pausePlay(); return; end
            dtw = toc(app.PlayClock);  app.PlayClock = tic;
            der = app.Cache.der;
            tEnd = (der.N_PRI - 1) * der.dt_s;
            t = app.time() + app.P.playRate * der.PRI_s * dtw;
            if t >= tEnd
                app.setTime(tEnd);  app.pausePlay();
            else
                app.setTime(t);
            end
            drawnow limitrate
        end

        function onPw(app, T_us)
            % Pulse width: keep the duty factor, so the PRF follows (PRF = d / T).
            app.setParams(struct('pw_s', T_us * 1e-6, 'look', 0));
        end

        function onTargetEdit(app, evt)
            tg = app.P.targets;
            r = evt.Indices(1);  v = evt.NewData;
            switch evt.Indices(2)
                case 1, tg(r).delay_s = v * 1e-6;
                case 2, tg(r).delay_s = 2 * v * app.distU().m / app.cLight;
                case 3, tg(r).amp_db = v;
                case 4, tg(r).phase_deg = v;
                case 5, tg(r).fd_hz = v;
            end
            app.setParam('targets', tg);
        end

        function onAddTarget(app)
            tg = app.P.targets;
            new = core.makeTargets(0.25 * app.Cache.der.PRI_s, 0, 0, 0);
            if isempty(tg), tg = new; else, tg(end+1) = new; end
            app.setParam('targets', tg);
        end

        function onRemoveTarget(app)
            tg = app.P.targets;
            if isempty(tg), return; end
            sel = app.C.tgt.Selection;
            if isempty(sel), r = numel(tg); else, r = sel(1, 1); end
            tg(r) = [];
            app.setParam('targets', tg);
        end

        function onPreset(app, src)
            if strcmp(src.Value, 'Presets...'), return; end
            app.applyTargetPreset(src.Value);
            src.Value = 'Presets...';
        end

        function onNlfmPreset(app, k)
            if k > 0, app.applyNlfmPreset(k); end
        end

        % ---------------------------------------------------------------------------------
        function buildUI(app, vis)
            fig = uifigure('Name', 'Matched-Filter Explorer (pulse compression)', ...
                'Position', [40 40 1600 1000], 'Visible', vis);
            app.Figure = fig;
            fig.AutoResizeChildren = 'off';            % the grid layouts still resize everything
            fig.SizeChangedFcn = @(~,~) app.onFigureResize();
            G = uigridlayout(fig, [1 2], 'ColumnWidth', {330, '1x'}, 'Padding', [6 6 6 6]);

            % ================= controls panel =================
            % Three columns: label | control (or slider) | numeric box next to a slider.
            pnl = uipanel(G, 'Title', 'Controls');
            nR = 45;
            L = uigridlayout(pnl, [nR 3], 'ColumnWidth', {118, '1x', 62}, ...
                'RowHeight', repmat({24}, 1, nR), 'RowSpacing', 4, 'Scrollable', 'on');
            r = 1;  tall = [];                     % rows holding sliders get extra height
            r = MatchedFilterExplorer.head(L, r, 'Waveform');
            C.modulation = uidropdown(L, 'Items', {'Rectangular', 'LFM', 'NLFM (tangent)', 'Phase code'}, ...
                'ItemsData', {'Rect', 'LFM', 'NLFM', 'PhaseCode'}, 'ValueChangedFcn', @(s,~) app.onCtl('modulation', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Modulation', C.modulation);
            [C.dutySl, C.duty, gS] = MatchedFilterExplorer.sliderPair(L, [0.01 0.5], '%.3f', [0.01 0.5], ...
                @(v) app.onDuty(v), 0.01);
            C.dutySl.Tag = 'dutySlider';
            C.dutySl.Tooltip = 'd = T/PRI = T*PRF. Changing d keeps the PRF and changes T.';
            C.duty.Tooltip = C.dutySl.Tooltip;
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'Duty factor d', gS);
            [C.pwSl, C.pw, gS] = MatchedFilterExplorer.sliderPair(L, [10 1000], '%.0f', [1 2000], ...
                @(v) app.onPw(v), 10);
            C.pw.ValueDisplayFormat = '%.2f';
            C.pwSl.Tag = 'pwSlider';
            C.pwSl.Tooltip = 'Changing T keeps d and changes the PRF (PRF = d/T). Slider: 10 µs steps; box accepts any 1-2000 µs.';
            C.pw.Tooltip = C.pwSl.Tooltip;
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'Pulse width T (µs)', gS);
            [C.prfSl, C.prf, gS] = MatchedFilterExplorer.sliderPair(L, [200 3000], '%.0f', [20 50000], ...
                @(v) app.onPrf(v), 10);
            C.prfSl.Tag = 'prfSlider';
            C.prfSl.Tooltip = 'Drag to change the PRF; T = d/PRF follows. GetParams looks span 580-820 Hz.';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'PRF (Hz)', gS);
            [C.bwSl, C.bw, gS] = MatchedFilterExplorer.sliderPair(L, [0.05 5], '%.2f', [0.01 50], ...
                @(v) app.onBw(v), 0.01);
            C.bw.ValueDisplayFormat = '%.3f';
            C.bwSl.Tag = 'bwSlider';
            C.bwSl.Tooltip = 'Sweep bandwidth B (also sets fs = osf*B). Box accepts 0.01-50 MHz.';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'Bandwidth B (MHz)', gS);
            C.chirpDir = uidropdown(L, 'Items', {'Up', 'Down'}, 'ItemsData', {'up', 'down'}, ...
                'ValueChangedFcn', @(s,~) app.onCtl('chirpDir', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Chirp direction', C.chirpDir);
            C.code = uidropdown(L, 'Items', {'Barker', 'Frank'}, 'ValueChangedFcn', @(s,~) app.onCode(s.Value), ...
                'Tooltip', 'Chip width 1/B, so T = (number of chips)/B');
            r = MatchedFilterExplorer.row(L, r, 'Phase code', C.code);
            C.codeLen = uidropdown(L, 'Items', {'13'}, 'ItemsData', 13, ...
                'ValueChangedFcn', @(s,~) app.onCtl('codeLen', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Code length', C.codeLen);
            pr = core.nlfmPresets();
            C.nlfmPreset = uidropdown(L, 'Items', [{'Custom'}, {pr.name}], 'ItemsData', 0:numel(pr), ...
                'ValueChangedFcn', @(s,~) app.onNlfmPreset(s.Value));
            r = MatchedFilterExplorer.row(L, r, 'NLFM preset', C.nlfmPreset);
            [C.aSl, C.a, gS] = MatchedFilterExplorer.sliderPair(L, [0 1], '%.2f', [0 1], ...
                @(v) app.onCtl('nlfm_a', v));
            C.aSl.Tooltip = 'Mix: 0 = LFM, 1 = pure tangent FM';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'NLFM a (mix)', gS);
            [C.gSl, C.g, gS] = MatchedFilterExplorer.sliderPair(L, [0.05 1.55], '%.2f', [0.05 1.55], ...
                @(v) app.onCtl('nlfm_g', v));
            C.gSl.Tooltip = 'Tangent steepness (< pi/2): higher = more time at the band edges';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'NLFM g (steepness)', gS);
            C.osf = uidropdown(L, 'Items', {'2 (as processed)', '4', '8', '16', '32'}, ...
                'ItemsData', [2 4 8 16 32], 'ValueChangedFcn', @(s,~) app.onCtl('osf', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Oversampling fs/B', C.osf);
            % Doppler slider limits follow +-B/2 (the model's limit); set in syncControls.
            [C.fdSl, C.fd, gS] = MatchedFilterExplorer.sliderPair(L, [-250 250], '%g', [-Inf Inf], ...
                @(v) app.onCtl('fd_hz', v * 1e3), 0.5);
            C.fd.ValueDisplayFormat = '%.3f';
            C.fdSl.Tag = 'fdSlider';
            C.fdSl.Tooltip = 'Doppler shift added to every target (kHz); slider spans -B/2 to +B/2';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'Doppler, all tgts (kHz)', gS);

            r = MatchedFilterExplorer.head(L, r, 'Filter');
            C.mfWindow = uidropdown(L, 'Items', {'none','Hamming','Hann','Blackman','Kaiser','Tukey','Taylor','Chebyshev'}, ...
                'ItemsData', {'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'}, ...
                'ValueChangedFcn', @(s,~) app.onCtl('mfWindow', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Window', C.mfWindow);
            C.windowPlacement = uidropdown(L, 'Items', {'Receive filter (mismatched)', 'Transmit pulse (matched)'}, ...
                'ItemsData', {'rx', 'tx'}, 'ValueChangedFcn', @(s,~) app.onCtl('windowPlacement', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Window applied to', C.windowPlacement);

            r = MatchedFilterExplorer.head(L, r, 'Receiver');
            C.eclipseOn = uicheckbox(L, 'Text', 'Blank during transmit', ...
                'ValueChangedFcn', @(s,~) app.onCtl('eclipseOn', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Eclipsing', C.eclipseOn);
            C.trec = uieditfield(L, 'numeric', 'Limits', [0 2000], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('trec_s', s.Value*1e-6));
            r = MatchedFilterExplorer.row(L, r, 'Recovery t_rec (µs)', C.trec);
            C.noiseOn = uicheckbox(L, 'Text', 'Add noise', 'ValueChangedFcn', @(s,~) app.onCtl('noiseOn', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Noise', C.noiseOn);
            [C.snrSl, C.snr, gS] = MatchedFilterExplorer.sliderPair(L, [-30 40], '%.0f', [-30 40], ...
                @(v) app.onCtl('snr_db', v), 1);
            C.snr.ValueDisplayFormat = '%.1f';
            C.snrSl.Tag = 'snrSlider';
            C.snrSl.Tooltip = 'Input (pre-compression) SNR per sample of a 0 dB target; needs Add noise on';
            tall(end+1) = r + 1;
            r = MatchedFilterExplorer.row3(L, r, 'Input SNR, 0 dB tgt (dB)', gS);
            C.newNoise = uibutton(L, 'Text', 'New noise realization', ...
                'ButtonPushedFcn', @(~,~) app.onCtl('seed', app.P.seed + 1));
            r = MatchedFilterExplorer.row(L, r, '', C.newNoise);

            r = MatchedFilterExplorer.head(L, r, 'Display');
            C.view = uidropdown(L, 'Items', {'Fixed filter (delay line)', 'Correlation form'}, ...
                'ItemsData', {'fixedFilter', 'correlation'}, 'ValueChangedFcn', @(s,~) app.onCtl('view', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'View', C.view);
            bg = uibuttongroup(L, 'BorderType', 'none', ...
                'SelectionChangedFcn', @(s,e) app.onCtl('sigComp', e.NewValue.UserData));
            C.sigRe = uitogglebutton(bg, 'Text', 'Re', 'UserData', 'Re', 'Position', [2 1 75 22]);
            C.sigIm = uitogglebutton(bg, 'Text', 'Im', 'UserData', 'Im', 'Position', [80 1 75 22]);
            r = MatchedFilterExplorer.row(L, r, 'Signal component', bg);
            C.outComp = uidropdown(L, 'Items', {'|y|', 'Re{y}', 'Im{y}'}, 'ItemsData', {'abs', 'Re', 'Im'}, ...
                'ValueChangedFcn', @(s,~) app.onCtl('outComp', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Output component', C.outComp);
            C.outDb = uicheckbox(L, 'Text', 'dB (|y| only)', 'ValueChangedFcn', @(s,~) app.onCtl('outDb', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Output scale', C.outDb);
            C.ghost = uicheckbox(L, 'Text', 'Full-output ghost', 'ValueChangedFcn', @(s,~) app.onCtl('ghost', s.Value));
            r = MatchedFilterExplorer.row(L, r, '', C.ghost);
            C.showH = uicheckbox(L, 'Text', 'Show filter h(u)', 'ValueChangedFcn', @(s,~) app.onCtl('showH', s.Value));
            r = MatchedFilterExplorer.row(L, r, '', C.showH);
            C.axisUnit = uidropdown(L, 'Items', {'Time since transmit (µs)', 'Range R = c·t/2'}, ...
                'ItemsData', {'time', 'range'}, 'ValueChangedFcn', @(s,~) app.onCtl('axisUnit', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Output axis', C.axisUnit);
            C.distUnit = uidropdown(L, 'Items', {'km (and m)', 'nmi (nautical miles)'}, 'ItemsData', {'km', 'nmi'}, ...
                'ValueChangedFcn', @(s,~) app.onCtl('distUnit', s.Value), ...
                'Tooltip', 'Unit for every distance: slider label, range axis, target table and sliders, readouts. 1 nmi = 1852 m');
            r = MatchedFilterExplorer.row(L, r, 'Distance unit', C.distUnit);
            C.zoom = uieditfield(L, 'numeric', 'Limits', [0.001 1], 'ValueDisplayFormat', '%.3f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('zoom', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Zoom z (to z·PRI)', C.zoom);
            C.margin = uieditfield(L, 'numeric', 'Limits', [0 1e5], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('margin_s', s.Value*1e-6));
            r = MatchedFilterExplorer.row(L, r, 'Margin (µs)', C.margin);
            C.passband = uicheckbox(L, 'Text', 'Passband (real RF) view', ...
                'ValueChangedFcn', @(s,~) app.onCtl('passband', s.Value), ...
                'Tooltip', 'Real signal Re{x e^{j2\pi f_c t}} with a scaled-down display carrier');
            r = MatchedFilterExplorer.row(L, r, '', C.passband);
            C.fcRatio = uieditfield(L, 'numeric', 'Limits', [1 10], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('fcRatio', s.Value));
            r = MatchedFilterExplorer.row(L, r, 'Display carrier f_c / B', C.fcRatio);
            hts = repmat({24}, 1, r-1);  hts(tall) = {40};
            L.RowHeight = [hts, {'1x'}];

            % ================= right side =================
            R = uigridlayout(G, [4 1], 'RowHeight', {'1x', '1x', 46, 195}, ...
                'Padding', [0 0 0 0], 'RowSpacing', 4);
            % Receiver (main illustration) on its own; output and product share a tabbed panel
            pp = uipanel(R, 'BorderType', 'none', 'BackgroundColor', 'w');
            tl = tiledlayout(pp, 1, 1, 'Padding', 'compact');
            H.ax1 = MatchedFilterExplorer.styleAxes(nexttile(tl));
            ptg = uitabgroup(R);
            tabO = uitab(ptg, 'Title', 'Matched-filter output', 'BackgroundColor', 'w');
            tabP = uitab(ptg, 'Title', 'Product of filter taps and signal', 'BackgroundColor', 'w');
            tabFS = uitab(ptg, 'Title', 'Instantaneous frequency and spectrum', 'BackgroundColor', 'w');
            C.plotTabs = ptg;  C.tabOut = tabO;  C.tabProd = tabP;  C.tabFreq = tabFS;
            % output tab: a Linear | dB switch above the plot
            OG = uigridlayout(tabO, [2 1], 'RowHeight', {26, '1x'}, 'Padding', [6 2 2 0], ...
                'RowSpacing', 0, 'BackgroundColor', 'w');
            SB = uigridlayout(OG, [1 4], 'ColumnWidth', {'1x', 84, 64, 54}, 'Padding', [0 0 0 0], ...
                'ColumnSpacing', 4, 'BackgroundColor', 'w');
            sp0 = uilabel(SB, 'Text', '');  sp0.Layout.Column = 1;
            uilabel(SB, 'Text', 'Output scale', 'HorizontalAlignment', 'right', 'FontSize', 11);
            C.scaleLin = uibutton(SB, 'state', 'Text', 'Linear', 'FontSize', 11, ...
                'ValueChangedFcn', @(~,~) app.setOutputScale('linear'), ...
                'Tooltip', 'Plot the output on a linear scale');
            C.scaleDb = uibutton(SB, 'state', 'Text', 'dB', 'FontSize', 11, ...
                'ValueChangedFcn', @(~,~) app.setOutputScale('dB'), ...
                'Tooltip', 'Plot 20log10|y| (switches the output component to |y|; not available in passband view)');
            po = uipanel(OG, 'BorderType', 'none', 'BackgroundColor', 'w');
            tl3 = tiledlayout(po, 1, 1, 'Padding', 'compact');
            H.ax3 = MatchedFilterExplorer.styleAxes(nexttile(tl3));
            tl2 = tiledlayout(tabP, 1, 1, 'Padding', 'compact');
            H.ax2 = MatchedFilterExplorer.styleAxes(nexttile(tl2));
            % Mouse-wheel zoom and drag-pan. Plots 1-2 share the delay-line axis and zoom in x only
            % (the lanes stay put); the output, f(t) and spectrum plots zoom in x and y.
            % "Reset zoom" restores the view of every plot.
            for ax = [H.ax1 H.ax2]
                enableDefaultInteractivity(ax);
                ax.Interactions = [zoomInteraction('Dimensions', 'x'), panInteraction('Dimensions', 'x')];
            end
            enableDefaultInteractivity(H.ax3);
            H.ax3.Interactions = [zoomInteraction, panInteraction];
            linkaxes([H.ax1 H.ax2], 'x');
            % plot 1: two lanes + filter window + eclipse shading
            ax = H.ax1;
            H.win1 = patch(ax, 'Faces', zeros(0,4), 'Vertices', zeros(0,2), 'FaceColor', app.colWin, ...
                'FaceAlpha', 0.35, 'EdgeColor', [0.85 0.65 0.2], 'DisplayName', 'filter window [0, T)');
            H.ecl1 = patch(ax, 'Faces', zeros(0,4), 'Vertices', zeros(0,2), 'FaceColor', app.colEcl, ...
                'FaceAlpha', 0.3, 'EdgeColor', 'none', 'DisplayName', 'blanked (eclipse)');
            H.filt = plot(ax, NaN, NaN, '-', 'Color', app.colFilt, 'DisplayName', 'filter');
            H.sigCur = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'DisplayName', 'received, this PRI');
            H.sigPrev = plot(ax, NaN, NaN, '--', 'Color', app.colPrev, 'DisplayName', 'received, adjacent PRI');
            H.sigClean = plot(ax, NaN, NaN, '-', 'Color', [0.1 0.5 0.1 0.8], 'LineWidth', 1, ...
                'DisplayName', 'noise-free reference', 'Visible', 'off');
            H.envSig = plot(ax, NaN, NaN, '--', 'Color', [0.1 0.1 0.4], 'LineWidth', 0.8, ...
                'DisplayName', 'envelope |x|', 'Visible', 'off');
            yline(ax, [-app.laneOff app.laneOff], ':', 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
            ax.YLim = [-2.4 2.95];  ax.YTick = [-app.laneOff app.laneOff];
            ax.XTickLabel = {};  ax.XGrid = 'off';
            tArgs = {'FontSize', 10, 'Color', [0.35 0.35 0.35], 'VerticalAlignment', 'middle', ...
                'HorizontalAlignment', 'center', 'Clipping', 'on'};
            H.txtLeft  = text(ax, 0, 0, '', tArgs{:});
            H.txtBox   = text(ax, 0, 0, '', tArgs{:}, 'FontWeight', 'bold', 'Color', [0.6 0.45 0.1]);
            H.txtRight = text(ax, 0, 0, '', tArgs{:});
            legend(ax, [H.win1 H.ecl1 H.filt H.sigCur H.sigPrev], 'Location', 'eastoutside');
            % plot 2: integrand
            ax = H.ax2;
            H.win2 = patch(ax, 'Faces', zeros(0,4), 'Vertices', zeros(0,2), 'FaceColor', app.colWin, ...
                'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
            % filled polygon + outline (an area object redraws ~3x slower in uifigures)
            H.intFill = patch(ax, 'XData', NaN, 'YData', NaN, 'FaceColor', app.colSig, 'FaceAlpha', 0.35, ...
                'EdgeColor', 'none', 'DisplayName', 'Re\{integrand\}  (area = Re y)');
            H.intRe = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'HandleVisibility', 'off');
            H.intIm = plot(ax, NaN, NaN, '-', 'Color', [0.85 0.35 0.65 0.6], 'LineWidth', 0.5, ...
                'DisplayName', 'Im\{integrand\}  (area = Im y)');
            yline(ax, 0, 'k-', 'HandleVisibility', 'off');
            ax.YLim = [-1.2 1.2];
            ax.YLabel.String = 'product (norm.)';
            ax.XTickLabel = {};  ax.XGrid = 'off';
            legend(ax, [H.intFill H.intIm], 'Location', 'eastoutside');
            % plot 3: output
            ax = H.ax3;
            H.ecl3 = patch(ax, 'Faces', zeros(0,4), 'Vertices', zeros(0,2), 'FaceColor', app.colEcl, ...
                'FaceAlpha', 0.25, 'EdgeColor', 'none', 'DisplayName', 'eclipsed delays');
            H.ghost = plot(ax, NaN, NaN, '-', 'Color', app.colGhost, 'DisplayName', 'full output (ghost)');
            H.cleanRef = plot(ax, NaN, NaN, '-', 'Color', [0.1 0.6 0.1 0.6], 'LineWidth', 1, ...
                'DisplayName', 'noise-free output', 'Visible', 'off');
            H.outPrev = plot(ax, NaN, NaN, '--', 'Color', app.colPrev, 'LineWidth', 1.2, ...
                'DisplayName', 'output, previous PRI');
            H.outCur = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'LineWidth', 1.4, ...
                'DisplayName', 'output y(\tau) so far');
            H.outDot = plot(ax, NaN, NaN, 'o', 'MarkerFaceColor', app.colSig, 'MarkerEdgeColor', 'k', ...
                'HandleVisibility', 'off');
            H.arr3 = plot(ax, NaN, NaN, ':', 'Color', [0.8 0.4 0.4], 'LineWidth', 1.2, ...
                'DisplayName', 'echo starts arriving (t_k)');
            H.tgt3 = plot(ax, NaN, NaN, '--', 'Color', [0.8 0 0], 'DisplayName', 'true echo delay t_k = 2R_k/c', ...
                'Tag', 'trueDelayLine');
            H.meas3 = plot(ax, NaN, NaN, '-.', 'Color', app.colMeas, ...
                'DisplayName', 'measured delay (output peak)', 'Tag', 'measPeakLine');
            H.cursor3 = xline(ax, 0, '-', 'Color', [0 0 0], 'LineWidth', 1, 'DisplayName', 'now (slider time)');
            xline(ax, 0, ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
            H.tgtTxt = gobjects(0);  H.measTxt = gobjects(0);
            legend(ax, [H.ecl3 H.ghost H.outPrev H.outCur H.tgt3 H.meas3 H.cursor3], 'Location', 'eastoutside');

            % slider row
            % time readout (2 lines) | slider (gets all spare width) | compact buttons
            S = uigridlayout(R, [1 7], 'ColumnWidth', {205, '1x', 54, 54, 46, 62, 78}, ...
                'Padding', [4 0 4 0], 'ColumnSpacing', 6);
            C.tauLbl = uilabel(S, 'Text', '', 'FontSize', 12, 'WordWrap', 'on');
            C.slider = uislider(S, 'Limits', [0 1], ...
                'Tooltip', 'Drag to move time forward/back: the received signal flows through the fixed filter', ...
                'ValueChangedFcn', @(s,~) app.setTime(s.Value*1e-6), ...
                'ValueChangingFcn', @(~,e) app.setTime(e.Value*1e-6));
            C.play = uibutton(S, 'Text', 'Play', 'ButtonPushedFcn', @(~,~) app.onPlayButton(), ...
                'Tooltip', 'Animate time forward at the chosen speed');
            C.reset = uibutton(S, 'Text', 'Reset', 'ButtonPushedFcn', @(~,~) app.onReset());
            uilabel(S, 'Text', 'Speed µs/s', 'HorizontalAlignment', 'right', 'WordWrap', 'on', 'FontSize', 11);
            C.speed = uieditfield(S, 'numeric', 'Limits', [0.01 1e6], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.onSpeed(s.Value), ...
                'Tooltip', 'Simulated microseconds per real second during Play');
            C.resetZoom = uibutton(S, 'Text', 'Reset zoom', 'ButtonPushedFcn', @(~,~) app.resetZoom(), ...
                'Tooltip', 'Mouse wheel zooms the plots, drag pans; this restores the full view');

            % bottom row: tab group (Targets | Readout) and the pulse panel
            % bottom row: Targets | Readout across the full width (the pulse plots are tabs above)
            B = uigridlayout(R, [1 1], 'Padding', [0 0 0 0]);
            tgp = uitabgroup(B);
            tabT = uitab(tgp, 'Title', 'Targets');
            tabR = uitab(tgp, 'Title', 'Readout');
            C.tabs = tgp;
            % Targets tab: table + buttons (left), one range slider per target (right)
            TG = uigridlayout(tabT, [2 2], 'RowHeight', {'1x', 24}, 'ColumnWidth', {'1.15x', '1x'}, ...
                'Padding', [4 4 4 4], 'RowSpacing', 4, 'ColumnSpacing', 8);
            C.tgt = uitable(TG, 'ColumnName', {'Delay (µs)', 'Range (km)', 'Amp (dB)', 'Phase (°)', 'Doppler (Hz)'}, ...
                'ColumnEditable', true(1, 5), 'RowName', 'numbered', ...
                'CellEditCallback', @(~,e) app.onTargetEdit(e), 'FontSize', 11, ...
                'ColumnWidth', repmat({'1x'}, 1, 5), 'ColumnFormat', repmat({'shortG'}, 1, 5), ...
                'Tooltip', 'Editable. Delays past the PRI wrap (range ambiguity).');
            C.tgt.Layout.Row = 1;  C.tgt.Layout.Column = 1;
            BG = uigridlayout(TG, [1 3], 'ColumnWidth', {70, 80, '1x'}, 'Padding', [0 0 0 0]);
            BG.Layout.Row = 2;  BG.Layout.Column = 1;
            C.add = uibutton(BG, 'Text', 'Add', 'ButtonPushedFcn', @(~,~) app.onAddTarget());
            C.remove = uibutton(BG, 'Text', 'Remove', 'ButtonPushedFcn', @(~,~) app.onRemoveTarget());
            C.preset = uidropdown(BG, 'Items', [{'Presets...'}, core.targetPresetNames()], ...
                'ValueChangedFcn', @(s,~) app.onPreset(s));
            sp = uipanel(TG, 'Title', 'Target ranges (drag to move a target)', 'FontSize', 11);
            sp.Layout.Row = [1 2];  sp.Layout.Column = 2;
            C.tgtSL = uigridlayout(sp, [1 3], 'ColumnWidth', {34, '1x', 64}, 'RowHeight', {38}, ...
                'Scrollable', 'on', 'Padding', [6 2 6 2], 'RowSpacing', 2, 'ColumnSpacing', 6);
            C.tgtSl = gobjects(0);  C.tgtEd = gobjects(0);
            % Readout tab: waveform readout (left), per-target SNR / eclipse (right)
            RG = uigridlayout(tabR, [1 2], 'ColumnWidth', {'1x', '1.05x'}, 'Padding', [4 4 4 4]);
            C.readout = uitable(RG, 'ColumnName', {'Quantity', 'Value'}, 'RowName', {}, ...
                'ColumnWidth', {190, 'auto'}, 'FontSize', 11);
            C.tgtInfo = uitable(RG, 'ColumnName', {'#', 't_k mod PRI (µs)', 'SNR in', ...
                'SNR out pred.', 'SNR out meas.', 'Eclipse', 'Peak shift (µs)'}, 'RowName', {}, 'FontSize', 11, ...
                'ColumnWidth', {28, 115, 60, 100, 105, 65, 105}, ...
                'Tooltip', ['Input SNR per sample (noise in fs). Output: predicted = input + 10log10(T fs) ' ...
                '+ window, eclipse and Doppler losses; measured = this noise realization. All in dB. ' ...
                'Peak shift: measured output peak minus true delay (range-Doppler coupling).']);
            % f(t) on the left third, spectrum on the right two thirds of one tab
            tl4 = tiledlayout(tabFS, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
            H.ax4a = MatchedFilterExplorer.styleAxes(nexttile(tl4, 1));
            H.finst = plot(H.ax4a, NaN, NaN, '-', 'Color', [0.2 0.6 0.2], 'LineWidth', 1.2);
            H.ax4a.Title.String = 'Instantaneous frequency f(t)';
            H.ax4a.XLabel.String = 't (\mus)';  H.ax4a.YLabel.String = 'MHz';
            H.ax4b = MatchedFilterExplorer.styleAxes(nexttile(tl4, 2, [1 2]));
            H.spec = plot(H.ax4b, NaN, NaN, '-', 'Color', [0.4 0.2 0.6]);
            H.ax4b.Title.String = 'Spectrum of the transmitted pulse |S(f)|';
            H.ax4b.XLabel.String = 'f (MHz)';  H.ax4b.YLabel.String = 'dB';
            % same mouse-wheel zoom (x and y) and drag-pan as the output plot
            H.ax4a.Tag = 'finstAxes';  H.ax4b.Tag = 'specAxes';
            for ax = [H.ax4a H.ax4b]
                enableDefaultInteractivity(ax);
                ax.Interactions = [zoomInteraction, panInteraction];
            end
            app.C = C;
            app.H = H;
        end
    end

    % =====================================================================================
    methods (Static, Access = private)
        function v = comp(z, which)
            switch which
                case 'Re',  v = real(z);
                case 'Im',  v = imag(z);
                case 'abs', v = abs(z);
            end
        end

        function t = pad(t, al)
            % A space between a label and its line, on the line's side.
            if strcmp(al, 'left'), t = [' ' t]; else, t = [t ' ']; end
        end

        function sset(h, varargin)
            % set(h, name, value, ...) but only for values that actually changed: re-setting
            % unchanged data or table contents still costs a redraw in a uifigure.
            for k = 1:2:numel(varargin)
                if ~isequaln(get(h, varargin{k}), varargin{k+1}), set(h, varargin{k}, varargin{k+1}); end
            end
        end

        function setX(h, X)
            % New x grid for a line whose y data updateLag fills in: reset only if the grid changed.
            if ~isequal(h.XData(:), X(:)), set(h, 'XData', X, 'YData', nan(size(X))); end
        end

        function ax = mkAxes(parent)
            ax = MatchedFilterExplorer.styleAxes(uiaxes(parent));
        end

        function ax = styleAxes(ax)
            hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
            ax.FontSize = 10;
            ax.Toolbar.Visible = 'off';
            disableDefaultInteractivity(ax);
        end

        function r = row(L, r, label, comp)
            if ~isempty(label)
                lb = uilabel(L, 'Text', label, 'FontSize', 11);
                lb.Layout.Row = r;  lb.Layout.Column = 1;
                comp.Layout.Row = r;  comp.Layout.Column = [2 3];
            else
                comp.Layout.Row = r;  comp.Layout.Column = [1 3];
            end
            r = r + 1;
        end

        function r = row3(L, r, label, g)
            % Slider row: label on its own line, then slider + numeric box across the panel.
            lb = uilabel(L, 'Text', label, 'FontSize', 11);
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
            g.Layout.Row = r + 1;  g.Layout.Column = [1 3];
            r = r + 2;
        end

        function [sl, ed, g] = sliderPair(L, lim, fmt, edLim, cb, step)
            % Slider (live while dragging) + numeric box in one sub-grid; both call cb(value).
            % With a step, the slider moves in jumps of that size (values on the grid k*step,
            % within its limits); the box takes any value inside edLim. A value set by the app
            % (e.g. a PRF that follows a pulse-width change) is shown exactly, off the grid.
            % Interruptible off + BusyAction cancel drops drag events that arrive while a
            % recompute is still running, so dragging stays responsive.
            if nargin < 6, step = []; end
            g = uigridlayout(L, [2 2], 'RowHeight', {24, '1x'}, 'ColumnWidth', {'1x', 70}, ...
                'Padding', [8 0 0 0], 'ColumnSpacing', 10, 'RowSpacing', 0);
            sl = uislider(g, 'Limits', lim, 'MajorTicks', lim, 'MinorTicks', [], ...
                'Interruptible', 'off', 'BusyAction', 'cancel');
            if ~isempty(step) && isprop(sl, 'Step'), sl.Step = step; end   % Step: newer releases; the callback snaps anyway
            sl.MajorTickLabels = arrayfun(@(v) sprintf(fmt, v), lim, 'UniformOutput', false);
            sl.Layout.Row = [1 2];  sl.Layout.Column = 1;
            ed = uieditfield(g, 'numeric', 'Limits', edLim, 'ValueDisplayFormat', fmt, ...
                'ValueChangedFcn', @(s,~) cb(s.Value));
            ed.Layout.Row = 1;  ed.Layout.Column = 2;
            sl.ValueChangingFcn = @(s,e) MatchedFilterExplorer.onStepSlider(s, e.Value, ed, cb, step, true);
            sl.ValueChangedFcn  = @(s,~) MatchedFilterExplorer.onStepSlider(s, s.Value, ed, cb, step, false);
        end

        function v = snapStep(v, step, lim)
            % Nearest grid value k*step inside lim (rounded to drop float noise like 0.30000000004).
            if isempty(step), return; end
            v = round(round(v / step) * step, 10);
            if v < lim(1), v = v + step * ceil(round((lim(1) - v) / step, 10)); end
            if v > lim(2), v = v - step * ceil(round((v - lim(2)) / step, 10)); end
            v = round(v, 10);
        end

        function onStepSlider(sl, v, ed, cb, step, dragging)
            % Slider event: snap to the step grid. While dragging, skip the recompute when the
            % snapped value has not changed (the box already shows the model's current value).
            v = MatchedFilterExplorer.snapStep(v, step, sl.Limits);
            if dragging && ~isempty(step) && abs(v - ed.Value) < 1e-9 * max(1, abs(v)), return; end
            if ~dragging && ~isempty(step), sl.Value = v; end
            cb(v);
        end

        function r = head(L, r, text)
            lb = uilabel(L, 'Text', text, 'FontWeight', 'bold', 'FontSize', 12, 'FontColor', [0.1 0.3 0.6]);
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
            r = r + 1;
        end
    end
end
