classdef ArrayPatternExplorer < ui.TeachingAppBase
    %ARRAYPATTERNEXPLORER Interactive 2-D phased-array pattern explorer (App 2).
    %
    %   app = ArrayPatternExplorer();                 % open the window
    %   app = ArrayPatternExplorer('Visible','off');  % headless (tests, scripts)
    %
    %   Layout
    %     left    Controls: preset, array, element, taper, steering & hardware,
    %             subarrays, failed elements, display
    %     centre  3D directivity pattern (toolbox look) + steering sliders
    %     right   tabs: Array geometry (click an element to fail it) |
    %             Sine space (u-v) with grating lobes | Element pattern (3D)
    %     bottom  tabs: Azimuth cut | Elevation cut (total = element x array
    %             factor) and the Array Characteristics table
    %
    %   Public API (besides setParam / setParams / snapshot / close):
    %     app.steer(az_deg, el_deg)     move the beam
    %     app.toggleElement(n)          fail / restore element n
    %     app.failRandom(fraction)      fail a random fraction of elements
    %     app.applyPreset(name)         see ArrayPatternExplorer.presetNames
    %     app.showTab(name)             'geometry' | 'uv' | 'element' | 'az' | 'el'
    %     r = app.result()              last core.array.simulate result
    %     ms = app.timeSteer(azList)    average ms per steering update (incl. render)
    %
    %   Real-time pattern: parameter changes go through core.array.simulate with
    %   the previous cache, so steering/taper/hardware changes reuse the
    %   geometry, quadrature and display bases; plots only update existing
    %   graphics objects.

    properties (SetAccess = private)
        C = struct()            % controls
        H = struct()            % plot handles
        Surf3D                  % ui.PatternSurface3D, array
        SurfElem                % ui.PatternSurface3D, element
        ElemKey = {}            % element pattern drawn in SurfElem
        Rng                     % RandStream for failRandom
        Dragging = false        % a slider is being dragged (or a scan plays): coarser 3D grid, table deferred
        ScanTimer               % timer for the scan animation
        ScanDir = 1             % +1 / -1 sweep direction
        ScanClock               % tic of the previous scan tick
        Trail = struct('beam', zeros(0,2), 'lobe', zeros(0,2))   % u-v history while scanning
        Stale = struct('geo', true, 'uv', true, 'element', true, 'az', true, 'el', true, 'table', true)
    end

    properties (Constant)
        DragStep_deg = 2        % 3D grid step while dragging (4x fewer vertices than 1 deg)
        TrailMax = 600          % u-v trail points kept while scanning
    end

    properties (Constant)
        GeoNames = {'shape','lattice','nRows','nCols','dy_lam','dz_lam','ringN','ringRadius_lam'}
    end

    methods
        function app = ArrayPatternExplorer(varargin)
            ip = inputParser;
            ip.addParameter('Visible', 'on');
            ip.parse(varargin{:});
            if isempty(which('core.array.simulate'))
                run(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'setupPaths.m'));
            end
            app.Headless = strcmpi(ip.Results.Visible, 'off');
            app.Rng = RandStream('mt19937ar', 'Seed', 1);
            app.P = core.array.defaultParams();
            app.buildUI(ip.Results.Visible);
            app.applyParams(app.P, {'*'});
        end

        function steer(app, az_deg, el_deg)
            app.setParams(struct('steerAz_deg', az_deg, 'steerEl_deg', el_deg));
        end

        function toggleElement(app, n)
            f = app.P.failed;
            if any(f == n), f(f == n) = []; else, f = [f n]; end
            app.setParam('failed', f);
        end

        function failRandom(app, fraction)
            N = app.Cache.res.g.N;
            k = round(fraction * N);
            app.setParam('failed', sort(randperm(app.Rng, N, k)));
        end

        function applyPreset(app, name)
            [s, ok] = ArrayPatternExplorer.preset(name);
            if ~ok, error('arr:badPreset', 'Unknown preset "%s"', name); end
            p = core.array.defaultParams();
            f = fieldnames(s);
            for k = 1:numel(f), p.(f{k}) = s.(f{k}); end
            app.applyParams(p, {'*'});
            app.C.preset.Value = name;
        end

        function r = result(app)
            r = app.Cache.res;
        end

        function setDragging(app, tf)
            %SETDRAGGING Coarse-grid mode used while a slider moves (public for timing scripts).
            app.Dragging = logical(tf);
            if ~app.Dragging, app.applyParams(app.P, {'gridStep_deg'}); end
        end

        function startScan(app)
            %STARTSCAN Sweep the beam back and forth (axis and speed from the controls).
            if app.isScanning, return, end
            app.Trail = struct('beam', zeros(0,2), 'lobe', zeros(0,2));
            app.Dragging = true;
            app.ScanClock = tic;
            app.ScanTimer = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.03, ...
                'BusyMode', 'drop', 'TimerFcn', @(~,~) app.scanTick(), 'Name', 'ArrayScan');
            start(app.ScanTimer);
            app.C.scanBtn.Text = char([9208 32 'Stop']);
        end

        function stopScan(app)
            if ~isempty(app.ScanTimer) && isvalid(app.ScanTimer)
                stop(app.ScanTimer); delete(app.ScanTimer);
            end
            app.ScanTimer = [];
            if isfield(app.C, 'scanBtn') && isvalid(app.C.scanBtn)
                app.C.scanBtn.Text = char([9654 32 'Scan']);
            end
            if app.Dragging
                app.Dragging = false;
                if isvalid(app.Figure), app.applyParams(app.P, {'gridStep_deg'}); end
            end
        end

        function tf = isScanning(app)
            tf = ~isempty(app.ScanTimer) && isvalid(app.ScanTimer) && strcmp(app.ScanTimer.Running, 'on');
        end

        function scanStep(app, dt)
            %SCANSTEP Advance the scan by dt seconds (what each timer tick does).
            ax = app.C.scanAxis.Value;
            name = 'steerAz_deg'; if strcmp(ax, 'El'), name = 'steerEl_deg'; end
            lim = app.C.scanLim.Value;
            a = app.P.(name) + app.ScanDir * app.C.scanSpeed.Value * dt;
            if a > lim,  a = 2*lim - a;  app.ScanDir = -1; end
            if a < -lim, a = -2*lim - a; app.ScanDir = 1;  end
            app.setParam(name, max(min(a, lim), -lim));
            r = app.Cache.res;
            app.Trail.beam(end+1, :) = [r.der.u0(2) r.der.u0(3)];
            P = r.gl.pos(r.gl.visible, :);
            app.Trail.lobe = [app.Trail.lobe; P];
            app.Trail.beam = app.Trail.beam(max(1, end-app.TrailMax+1):end, :);
            app.Trail.lobe = app.Trail.lobe(max(1, end-app.TrailMax+1):end, :);
            set(app.H.uvTrailB, 'XData', app.Trail.beam(:,1), 'YData', app.Trail.beam(:,2));
            set(app.H.uvTrailL, 'XData', app.Trail.lobe(:,1), 'YData', app.Trail.lobe(:,2));
        end

        function close(app)
            app.stopScan();
            close@ui.TeachingAppBase(app);
        end

        function showTab(app, name)
            switch name
                case 'geometry', app.C.tabsR.SelectedTab = app.C.tabGeo;
                case 'uv',       app.C.tabsR.SelectedTab = app.C.tabUV;
                case 'element',  app.C.tabsR.SelectedTab = app.C.tabEl;
                case 'az',       app.C.tabsB.SelectedTab = app.C.tabAz;
                case 'el',       app.C.tabsB.SelectedTab = app.C.tabElc;
            end
            app.refreshVisible();
        end

        function ms = timeSteer(app, az)
            drawnow;
            t = tic;
            for k = 1:numel(az)
                app.setParam('steerAz_deg', az(k));
                drawnow limitrate
            end
            drawnow;
            ms = 1e3 * toc(t) / numel(az);
        end
    end

    methods (Static)
        function names = presetNames()
            names = {'Textbook 8x8', 'Uniform 16x16', 'Taylor 16x16 (30 dB)', ...
                'Grating lobes (1 lambda)', 'Triangular lattice', 'Circular aperture', ...
                'Ring (UCA)', 'Linear 32 (ULA)', 'GetParams radar (60-el linear)', ...
                'Wideband squint', 'Subarray quantization lobes', '3-bit phase shifters'};
        end

        function [s, ok] = preset(name)
            ok = true;
            switch name
                case 'Textbook 8x8'
                    s = struct();
                case 'Uniform 16x16'
                    s = struct('nRows', 16, 'nCols', 16, 'steerAz_deg', 30);
                case 'Taylor 16x16 (30 dB)'
                    s = struct('nRows', 16, 'nCols', 16, 'colTaper', 'Taylor', 'rowTaper', 'Taylor', 'steerAz_deg', 30);
                case 'Grating lobes (1 lambda)'
                    s = struct('nRows', 8, 'nCols', 8, 'dy_lam', 1, 'dz_lam', 1, 'steerAz_deg', 20);
                case 'Triangular lattice'
                    s = struct('lattice', 'Triangular', 'nRows', 12, 'nCols', 10, 'dy_lam', 0.65, ...
                        'dz_lam', 0.65*sqrt(3)/2, 'steerAz_deg', 35, 'steerEl_deg', 15);
                case 'Circular aperture'
                    s = struct('shape', 'Circular aperture', 'nRows', 16, 'nCols', 16, ...
                        'colTaper', 'Taylor', 'rowTaper', 'Taylor', 'steerAz_deg', 20, 'steerEl_deg', 20);
                case 'Ring (UCA)'
                    s = struct('shape', 'Ring', 'ringN', 24, 'ringRadius_lam', 2, 'element', 'Isotropic', 'backBaffle', true);
                case 'Linear 32 (ULA)'
                    s = struct('shape', 'Linear', 'nCols', 32, 'steerAz_deg', 30);
                case 'GetParams radar (60-el linear)'
                    % ref/GetParams.m: 60 elements, spacing lambda_min/(1+sin 75) for a
                    % +-75 deg scan, RF 470-550 MHz, isotropic gain pattern, 2-element subarrays
                    c = physconst('LightSpeed');
                    fc = 510e6;
                    d = c/550e6 / (1 + sind(75));
                    s = struct('shape', 'Linear', 'nCols', 60, 'fc_hz', fc, 'f_hz', fc, ...
                        'dy_lam', d/(c/fc), 'element', 'Isotropic', 'backBaffle', true, ...
                        'subCols', 2, 'steerAz_deg', 60, 'colTaper', 'Chebyshev');
                case 'Wideband squint'
                    s = struct('shape', 'Linear', 'nCols', 32, 'element', 'Isotropic', 'backBaffle', true, ...
                        'steerAz_deg', 45, 'f_hz', 330e6);
                case 'Subarray quantization lobes'
                    s = struct('nRows', 8, 'nCols', 16, 'subCols', 4, 'subSteer', 'Subarray', 'steerAz_deg', 10);
                case '3-bit phase shifters'
                    s = struct('nRows', 16, 'nCols', 16, 'colTaper', 'Taylor', 'rowTaper', 'Taylor', ...
                        'colSll_db', 40, 'rowSll_db', 40, 'phaseBits', 3, 'steerAz_deg', 23);
                otherwise
                    s = struct(); ok = false;
            end
        end
    end

    % =====================================================================
    methods (Access = protected)
        function applyParams(app, newP, changed)
            if ~any(strcmp(changed, '*')) && any(ismember(changed, app.GeoNames)) ...
                    && ~any(strcmp(changed, 'failed'))
                newP.failed = [];                  % element numbers change with the geometry
            end
            cache = struct();
            if isfield(app.Cache, 'res'), cache = app.Cache.res.cache; end
            pSim = newP;
            if app.Dragging, pSim.gridStep_deg = max(app.DragStep_deg, newP.gridStep_deg); end
            try
                res = core.array.simulate(pSim, cache, app.Dragging);
            catch ME
                if isfield(app.Cache, 'res'), app.syncControls(); end
                app.reportError(ME);
                return
            end
            app.P = res.p;
            app.P.gridStep_deg = newP.gridStep_deg;   % the drag grid is temporary
            app.Cache.res = res;
            app.redraw();
            if app.Dragging
                app.syncSteering();          % full control sync on release
            else
                app.syncControls();
            end
        end

        function updateLag(~)
        end

        function lag = clampLag(~, lag)
        end
    end

    methods (Access = private)
        % ------------------------------------------------------------ drawing
        function redraw(app)
            r = app.Cache.res; p = app.P;
            app.Surf3D.update(r.az, r.el, r.D_dbi, p.dynRange_db, 'Directivity (dBi)');
            t2 = sprintf('%g MHz steered at %.1f Az, %.1f El', p.fc_hz/1e6, p.steerAz_deg, p.steerEl_deg);
            if abs(p.f_hz - p.fc_hz) > 1e-6 * p.fc_hz
                t2 = sprintf('%s; operating at %.4g MHz', t2, p.f_hz/1e6);
            end
            ArrayPatternExplorer.sset(app.H.ax3.Title, 'String', {'3D Directivity Pattern', t2});
            ek = {p.element, p.backBaffle, p.cosPowAz, p.cosPowEl, p.sincBwAz_deg, p.sincBwEl_deg, p.gridStep_deg, p.dynRange_db};
            if ~isequal(ek, app.ElemKey)
                app.SurfElem.update(r.az, r.el, r.Delem_dbi, p.dynRange_db, 'Element directivity (dBi)');
                app.H.axE.Title.String = {'Element pattern', sprintf('%s, peak %.2f dBi', app.elemLabel(p), r.m.Delem_dbi)};
                app.ElemKey = ek;
            end
            app.drawLobes3D();
            % hidden tabs are redrawn when they are opened; the table waits
            % for the slider to be released
            f = fieldnames(app.Stale);
            for k = 1:numel(f), app.Stale.(f{k}) = true; end
            app.refreshVisible();
        end

        function refreshVisible(app)
            C = app.C;
            if app.Stale.geo && C.tabsR.SelectedTab == C.tabGeo, app.drawGeometry(); app.Stale.geo = false; end
            if app.Stale.uv  && C.tabsR.SelectedTab == C.tabUV,  app.drawUV();       app.Stale.uv = false;  end
            if app.Stale.az  && C.tabsB.SelectedTab == C.tabAz,  app.drawCuts(1);    app.Stale.az = false;  end
            if app.Stale.el  && C.tabsB.SelectedTab == C.tabElc, app.drawCuts(2);    app.Stale.el = false;  end
            if app.Stale.table && ~app.Dragging, app.drawTable(); app.Stale.table = false; end
            if app.Dragging
                ArrayPatternExplorer.sset(C.charPanel, 'Title', 'Array Characteristics (updates when released)');
            else
                ArrayPatternExplorer.sset(C.charPanel, 'Title', 'Array Characteristics');
            end
        end

        function drawLobes3D(app)
            % Red markers at the tips of visible grating lobes on the 3D pattern,
            % and a warning line under the 3D title.
            r = app.Cache.res; gl = r.gl; p = app.P;
            lo = max(r.D_dbi(:)) - p.dynRange_db;
            n = numel(gl.az);
            U = core.array.azel2u(gl.az, gl.el);
            rad = max(gl.D_dbi - lo, 0) * 1.06;
            P = U .* rad;
            if n == 0, P = zeros(0, 3); end
            ArrayPatternExplorer.sset(app.H.gl3, 'XData', P(:,1), 'YData', P(:,2), 'ZData', P(:,3));
            for k = 1:numel(app.H.gl3txt)
                if k <= n
                    set(app.H.gl3txt(k), 'Position', P(k,:) * 1.08, 'Visible', 'on', ...
                        'String', sprintf('GL %+.1f dB', gl.rel_db(k)));
                else
                    ArrayPatternExplorer.sset(app.H.gl3txt(k), 'Visible', 'off');
                end
            end
            if n > 0
                [mx, i] = max(gl.rel_db);
                s = sprintf('%d grating lobe(s) visible; strongest at [%.1f, %.1f], %+.1f dB re main beam', ...
                    n, gl.az(i), gl.el(i), mx);
            else
                s = '';
            end
            ArrayPatternExplorer.sset(app.H.ax3.Subtitle, 'String', s);
        end

        function drawGeometry(app)
            r = app.Cache.res; p = r.p; g = r.g; lam = r.der.lambda_m;
            y = g.pos_m(:,2)/lam; z = g.pos_m(:,3)/lam;
            ax = app.H.axG;
            if strcmp(p.geoColor, 'Phase')
                c = mod(rad2deg(-angle(r.w)), 360);       % applied phase shift (deg)
                c(r.w == 0) = NaN;
                cl = [0 360]; cm = hsv(256); lbl = 'Applied phase (deg)';
            else
                c = r.a; cl = [0 1]; cm = parula(256); lbl = 'Amplitude weight';
            end
            sz = max(12, min(70, 2600 / g.N));
            ArrayPatternExplorer.sset(app.H.geoSc, 'XData', y, 'YData', z, 'CData', c, 'SizeData', sz);
            if ~isequal(ax.Colormap, cm), colormap(ax, cm); end
            ArrayPatternExplorer.sset(ax, 'CLim', cl);
            ArrayPatternExplorer.sset(app.H.geoCb.Label, 'String', lbl);
            f = p.failed(p.failed >= 1 & p.failed <= g.N);
            ArrayPatternExplorer.sset(app.H.geoX, 'XData', y(f), 'YData', z(f));
            % subarray outlines
            [X, Y] = deal([]);
            nSub = max(r.winfo.sub);
            if nSub < g.N && nSub > 1
                hy = p.dy_lam/2; hz = p.dz_lam/2;
                for s = 1:nSub
                    m = r.winfo.sub == s;
                    x0 = min(y(m)) - hy; x1 = max(y(m)) + hy;
                    z0 = min(z(m)) - hz; z1 = max(z(m)) + hz;
                    X = [X, x0 x1 x1 x0 x0 NaN]; %#ok<AGROW>
                    Y = [Y, z0 z0 z1 z1 z0 NaN]; %#ok<AGROW>
                end
            end
            ArrayPatternExplorer.sset(app.H.geoSub, 'XData', X, 'YData', Y);
            ext = max([abs(y); abs(z); 0.5]) + max(p.dy_lam, p.dz_lam);
            ArrayPatternExplorer.sset(ax, 'XLim', [-ext ext], 'YLim', [-ext ext]);
            ArrayPatternExplorer.sset(ax.Title, 'String', {'Array geometry (face view)', ...
                sprintf('%d of %d elements on; click an element to fail / restore it', r.m.nOn, g.N)});
        end

        function drawUV(app)
            r = app.Cache.res; p = r.p; gl = r.gl;
            pk = r.peak.D_dbi;
            D = r.uv.D_dbi;
            ArrayPatternExplorer.sset(app.H.uvIm, 'XData', r.uv.ax, 'YData', r.uv.ax, 'CData', D, ...
                'AlphaData', double(~isnan(D)));
            ArrayPatternExplorer.sset(app.H.axUV, 'CLim', [pk - p.dynRange_db, pk]);
            % commanded beam (+) and where the main beam really is (o)
            u0 = r.der.u0; upk = core.array.azel2u(r.peak.az, r.peak.el);
            ArrayPatternExplorer.sset(app.H.uvCmd, 'XData', u0(2), 'YData', u0(3));
            ArrayPatternExplorer.sset(app.H.uvPk, 'XData', upk(2), 'YData', upk(3));
            % grating-lobe-free scan circle
            th = linspace(0, 2*pi, 181);
            sm = sind(gl.maxScanFree_deg);
            if gl.periodic && gl.maxScanFree_deg < 90 && ~gl.linear
                ArrayPatternExplorer.sset(app.H.uvFree, 'XData', sm*cos(th), 'YData', sm*sin(th), 'Visible', 'on');
            elseif gl.periodic && gl.linear && gl.maxScanFree_deg < 90
                ArrayPatternExplorer.sset(app.H.uvFree, 'XData', [-sm -sm NaN sm sm], 'YData', [-1 1 NaN -1 1], 'Visible', 'on');
            else
                ArrayPatternExplorer.sset(app.H.uvFree, 'Visible', 'off');
            end
            % grating lobes: visible ones red, invisible ones hollow grey
            lim = 2.2;
            P = gl.pos; vis = gl.visible;
            if gl.linear
                keep = abs(P(:,1)) <= lim;
                xv = P(keep & vis, 1); xi = P(keep & ~vis, 1);
                [X1, Y1] = ArrayPatternExplorer.vlines(xv, 1);
                [X2, Y2] = ArrayPatternExplorer.vlines(xi, lim);
                ArrayPatternExplorer.sset(app.H.uvGLv, 'XData', X1, 'YData', Y1, 'LineStyle', '-', 'Marker', 'none');
                ArrayPatternExplorer.sset(app.H.uvGLi, 'XData', X2, 'YData', Y2, 'LineStyle', ':', 'Marker', 'none');
            else
                keep = all(abs(P) <= lim, 2);
                ArrayPatternExplorer.sset(app.H.uvGLv, 'XData', P(keep & vis, 1), 'YData', P(keep & vis, 2), 'LineStyle', 'none', 'Marker', 'v');
                ArrayPatternExplorer.sset(app.H.uvGLi, 'XData', P(keep & ~vis, 1), 'YData', P(keep & ~vis, 2), 'LineStyle', 'none', 'Marker', 'o');
            end
            if ~gl.periodic
                s2 = 'Ring: no lattice, so no true grating lobes';
            elseif gl.maxScanFree_deg >= 90
                s2 = 'No grating lobes at any scan angle';
            else
                s2 = sprintf('Grating-lobe-free scan: %.1f deg (dashed); %d lobe(s) visible now', ...
                    gl.maxScanFree_deg, nnz(gl.visible));
            end
            ArrayPatternExplorer.sset(app.H.axUV.Title, 'String', {'Sine space: v = cos(el)sin(az), w = sin(el)', s2});
            if ~app.isScanning
                set([app.H.uvTrailB app.H.uvTrailL], 'XData', NaN, 'YData', NaN);
            end
        end

        function drawCuts(app, which)
            r = app.Cache.res; p = app.P; gl = r.gl;
            cuts = {r.cut.az, r.cut.el};
            hs = {app.H.cutAz, app.H.cutEl};
            axs = [app.H.axAz, app.H.axEl];
            st = [p.steerAz_deg, p.steerEl_deg];
            ttl = {sprintf('Azimuth cut through the beam peak (El = %.1f deg)', r.peak.el), ...
                   sprintf('Elevation cut through the beam peak (Az = %.1f deg)', r.peak.az)};
            % grating lobes lying in each cut plane (within 1.5 deg)
            onAz = abs(gl.el - r.peak.el) < 1.5;  onEl = abs(gl.az - r.peak.az) < 1.5;
            glx = {gl.az(onAz), gl.el(onEl)};
            gly = {gl.rel_db(onAz), gl.rel_db(onEl)};
            for k = which
                c = cuts{k}; h = hs{k};
                ArrayPatternExplorer.sset(h.tot, 'XData', c.ang, 'YData', c.tot_db);
                ArrayPatternExplorer.sset(h.af, 'XData', c.ang, 'YData', c.af_db);
                ArrayPatternExplorer.sset(h.elem, 'XData', c.ang, 'YData', c.elem_db);
                ArrayPatternExplorer.sset(h.steer, 'XData', [st(k) st(k)]);
                ArrayPatternExplorer.sset(h.gl, 'XData', glx{k}(:)', 'YData', gly{k}(:)' + 1.5);
                ArrayPatternExplorer.sset(axs(k), 'YLim', [-p.dynRange_db 3]);
                ArrayPatternExplorer.sset(axs(k).Title, 'String', ttl{k});
            end
        end

        function drawTable(app)
            r = app.Cache.res; p = r.p; m = r.m; g = r.g; lam = r.der.lambda_m;
            f2 = @(a, b, u) sprintf('%.2f%s / %.2f%s', a, u, b, u);
            rows = {
                'Peak directivity',            sprintf('%.2f dBi at [%.1f, %.1f]', r.peak.D_dbi, r.peak.az, r.peak.el)
                'Commanded steering',          sprintf('[%g, %g]  (%s)', p.steerAz_deg, p.steerEl_deg, p.steerMode)
                'Directivity at commanded',    sprintf('%.2f dBi', m.Dsteer_dbi)
                'Beam pointing error',         sprintf('%.2f deg', m.pointErr_deg)
                'Broadside directivity',       sprintf('%.2f dBi', m.Dbroad_dbi)
                'Scan loss (at commanded)',    sprintf('%.2f dB', m.scanLoss_db)
                'Aperture limit 4piA/lam^2 cos', ArrayPatternExplorer.dbOrDash(m.Dap_dbi, 'dBi')
                'Element peak directivity',    sprintf('%.2f dBi', m.Delem_dbi)
                'Elements on / total',         sprintf('%d / %d', m.nOn, g.N)
                'Taper efficiency (loss)',     sprintf('%.3f (%.2f dB)', m.taperEff, abs(m.taperLoss_db))
                'HPBW Az / El',                f2(m.hpbwAz, m.hpbwEl, ' deg')
                'FNBW Az / El',                f2(m.fnbwAz, m.fnbwEl, ' deg')
                'SLL Az / El',                 f2(m.sllAz, m.sllEl, ' dB')
                'Array span y / z',            sprintf('%.2f / %.2f m  (%.2f / %.2f lam)', g.span_m, g.span_m/lam)
                'Grating-lobe-free scan',      ArrayPatternExplorer.dbOrDash(r.gl.maxScanFree_deg, 'deg')
                'Visible grating lobes',       sprintf('%d', nnz(r.gl.visible))
                'Strongest grating lobe',      ArrayPatternExplorer.lobeText(r.gl)
                'Wavelength (design / op.)',   sprintf('%.4f / %.4f m', lam, r.der.lambdaOp_m)};
            ArrayPatternExplorer.sset(app.C.table, 'Data', rows);
        end

        % ------------------------------------------------------------ controls
        function syncControls(app)
            p = app.P; C = app.C;
            S = core.array.paramSchema();
            for k = 1:numel(S)
                n = S(k).name;
                if ~isfield(C, n), continue, end
                v = p.(n);
                if isa(C.(n), 'matlab.ui.control.CheckBox'), v = logical(v); end
                ArrayPatternExplorer.sset(C.(n), 'Value', v);
            end
            ArrayPatternExplorer.sset(C.fcMHz, 'Value', p.fc_hz/1e6);
            ArrayPatternExplorer.sset(C.fRatio, 'Value', p.f_hz/p.fc_hz);
            ArrayPatternExplorer.sset(C.fRatioSl, 'Value', min(max(p.f_hz/p.fc_hz, 0.7), 1.3));
            ArrayPatternExplorer.sset(C.fLbl, 'Text', sprintf('Operating frequency f/fc  (f = %.4g MHz)', p.f_hz/1e6));
            ArrayPatternExplorer.sset(C.azSl, 'Value', p.steerAz_deg);
            ArrayPatternExplorer.sset(C.elSl, 'Value', p.steerEl_deg);
            ArrayPatternExplorer.sset(C.azEd, 'Value', p.steerAz_deg);
            ArrayPatternExplorer.sset(C.elEd, 'Value', p.steerEl_deg);
            ArrayPatternExplorer.sset(C.geoColor, 'Value', p.geoColor);
            ArrayPatternExplorer.sset(C.failLbl, 'Text', sprintf('%d failed', numel(p.failed)));
            % enable only what applies to the current array
            ring = strcmp(p.shape, 'Ring'); lin = strcmp(p.shape, 'Linear');
            en = @(names, tf) cellfun(@(n) ArrayPatternExplorer.sset(C.(n), 'Enable', matlab.lang.OnOffSwitchState(tf)), names);
            en({'lattice','nRows','nCols','dy_lam','dz_lam','colTaper','rowTaper','subRows','subCols'}, ~ring);
            en({'ringN','ringRadius_lam'}, ring);
            en({'nRows','dz_lam','rowTaper','subRows','lattice'}, ~ring && ~lin);
            en({'cosPowAz','cosPowEl'}, strcmp(p.element, 'Cosine'));
            en({'sincBwAz_deg','sincBwEl_deg'}, strcmp(p.element, 'Sinc'));
            en({'backBaffle'}, strcmp(p.element, 'Isotropic'));
            sl = @(t) any(strcmp(t, {'Taylor','Chebyshev'}));
            en({'colSll_db'}, ~ring && sl(p.colTaper));
            en({'rowSll_db'}, ~ring && ~lin && sl(p.rowTaper));
            en({'nbar'}, ~ring && (strcmp(p.colTaper, 'Taylor') || (~lin && strcmp(p.rowTaper, 'Taylor'))));
            en({'phaseBits'}, strcmp(p.steerMode, 'Phase shifters'));
            en({'subSteer'}, ~ring && (p.subRows * p.subCols > 1));
        end

        function syncSteering(app)
            p = app.P; C = app.C;
            ArrayPatternExplorer.sset(C.azEd, 'Value', p.steerAz_deg);
            ArrayPatternExplorer.sset(C.elEd, 'Value', p.steerEl_deg);
            ArrayPatternExplorer.sset(C.fRatio, 'Value', p.f_hz/p.fc_hz);
            if app.isScanning
                ArrayPatternExplorer.sset(C.azSl, 'Value', p.steerAz_deg);
                ArrayPatternExplorer.sset(C.elSl, 'Value', p.steerEl_deg);
            end
        end

        function onCtl(app, name, value)
            app.setParam(name, value);
            app.C.preset.Value = '(custom)';
        end

        function onFc(app, MHz)
            ratio = app.P.f_hz / app.P.fc_hz;
            app.setParams(struct('fc_hz', MHz*1e6, 'f_hz', ratio*MHz*1e6));
        end

        function onRatio(app, ratio)
            app.setParam('f_hz', ratio * app.P.fc_hz);
        end

        function onScanButton(app)
            if app.isScanning, app.stopScan(); else, app.startScan(); end
        end

        function scanTick(app)
            if ~isvalid(app.Figure), app.stopScan(); return, end
            dt = min(toc(app.ScanClock), 0.2);       % real elapsed time, capped after a stall
            app.ScanClock = tic;
            try
                app.scanStep(dt);
                drawnow limitrate
            catch ME
                app.stopScan();
                if ~app.Headless, uialert(app.Figure, ME.message, 'Scan stopped'); end
            end
        end

        function drag(app, fn)
            app.Dragging = true;
            fn();
        end

        function release(app, fn)
            app.Dragging = false;
            fn();
        end

        function onGeoClick(app, evt)
            r = app.Cache.res; lam = r.der.lambda_m;
            pt = evt.IntersectionPoint(1:2);
            d = hypot(r.g.pos_m(:,2)/lam - pt(1), r.g.pos_m(:,3)/lam - pt(2));
            [dm, n] = min(d);
            if dm <= max(r.p.dy_lam, r.p.dz_lam)
                app.toggleElement(n);
            end
        end

        function onPreset(app, name)
            if strcmp(name, '(custom)'), return, end
            app.applyPreset(name);
        end

        % ------------------------------------------------------------ UI build
        function buildUI(app, vis)
            fig = uifigure('Name', 'Array Pattern Explorer (2-D phased arrays)', ...
                'Position', [30 30 1640 1010], 'Visible', vis);
            app.Figure = fig;
            G = uigridlayout(fig, [1 2], 'ColumnWidth', {320, '1x'}, 'Padding', [6 6 6 6]);

            % ======================= controls =======================
            pnl = uipanel(G, 'Title', 'Controls');
            nR = 60;
            L = uigridlayout(pnl, [nR 2], 'ColumnWidth', {132, '1x'}, ...
                'RowHeight', repmat({24}, 1, nR), 'RowSpacing', 4, 'Scrollable', 'on');
            C = struct(); r = 1; tall = [];
            S = core.array.paramSchema();
            sch = @(n) S(strcmp({S.name}, n));

            C.preset = uidropdown(L, 'Items', [{'(custom)'}, ArrayPatternExplorer.presetNames()], ...
                'Value', 'Textbook 8x8', 'ValueChangedFcn', @(s,~) app.onPreset(s.Value), ...
                'Tooltip', 'Load a teaching case (replaces every setting)');
            r = ArrayPatternExplorer.row(L, r, 'Preset', C.preset);

            r = ArrayPatternExplorer.head(L, r, 'Array');
            [C, r] = app.addCtl(L, C, r, sch('shape'), 'Shape');
            [C, r] = app.addCtl(L, C, r, sch('lattice'), 'Lattice');
            [C, r] = app.addCtl(L, C, r, sch('nRows'), 'Rows (along z)');
            [C, r] = app.addCtl(L, C, r, sch('nCols'), 'Columns (along y)');
            [C, r] = app.addCtl(L, C, r, sch('dy_lam'), 'Spacing dy (λ)');
            [C, r] = app.addCtl(L, C, r, sch('dz_lam'), 'Spacing dz (λ)');
            [C, r] = app.addCtl(L, C, r, sch('ringN'), 'Ring elements');
            [C, r] = app.addCtl(L, C, r, sch('ringRadius_lam'), 'Ring radius (λ)');
            C.fcMHz = uieditfield(L, 'numeric', 'Limits', [1 1e5], 'ValueDisplayFormat', '%.4g', ...
                'ValueChangedFcn', @(s,~) app.onFc(s.Value), ...
                'Tooltip', 'Design frequency. Spacings in λ refer to it; changing it keeps f/fc.');
            r = ArrayPatternExplorer.row(L, r, 'Design freq fc (MHz)', C.fcMHz);

            r = ArrayPatternExplorer.head(L, r, 'Element');
            [C, r] = app.addCtl(L, C, r, sch('element'), 'Element pattern');
            [C, r] = app.addCtl(L, C, r, sch('cosPowAz'), 'Cosine power (az)');
            [C, r] = app.addCtl(L, C, r, sch('cosPowEl'), 'Cosine power (el)');
            [C, r] = app.addCtl(L, C, r, sch('sincBwAz_deg'), 'Sinc 3-dB BW az (°)');
            [C, r] = app.addCtl(L, C, r, sch('sincBwEl_deg'), 'Sinc 3-dB BW el (°)');
            [C, r] = app.addCtl(L, C, r, sch('backBaffle'), 'Back baffle');

            r = ArrayPatternExplorer.head(L, r, 'Amplitude taper');
            [C, r] = app.addCtl(L, C, r, sch('colTaper'), 'Column taper (az)');
            [C, r] = app.addCtl(L, C, r, sch('colSll_db'), 'Column SLL (dB)');
            [C, r] = app.addCtl(L, C, r, sch('rowTaper'), 'Row taper (el)');
            [C, r] = app.addCtl(L, C, r, sch('rowSll_db'), 'Row SLL (dB)');
            [C, r] = app.addCtl(L, C, r, sch('nbar'), 'Taylor nbar');

            r = ArrayPatternExplorer.head(L, r, 'Steering hardware');
            [C, r] = app.addCtl(L, C, r, sch('steerMode'), 'Steering');
            [C, r] = app.addCtl(L, C, r, sch('phaseBits'), 'Phase bits (0 = ideal)');
            C.fLbl = uilabel(L, 'Text', 'Operating frequency f/fc', 'FontSize', 11);
            C.fLbl.Layout.Row = r; C.fLbl.Layout.Column = [1 2]; r = r + 1;
            g = uigridlayout(L, [2 2], 'RowHeight', {24, '1x'}, 'ColumnWidth', {'1x', 64}, ...
                'Padding', [8 0 0 0], 'ColumnSpacing', 10, 'RowSpacing', 0);
            C.fRatioSl = uislider(g, 'Limits', [0.7 1.3], 'MajorTicks', [0.7 0.85 1 1.15 1.3], 'MinorTicks', [], ...
                'Interruptible', 'off', 'BusyAction', 'cancel', ...
                'ValueChangingFcn', @(~,e) app.drag(@() app.onRatio(e.Value)), ...
                'ValueChangedFcn', @(s,~) app.release(@() app.onRatio(s.Value)), ...
                'Tooltip', 'Phase shifters are set at fc: off-frequency the beam squints (time delay does not)');
            C.fRatioSl.Layout.Row = [1 2]; C.fRatioSl.Layout.Column = 1;
            C.fRatio = uieditfield(g, 'numeric', 'Limits', [0.01 100], 'ValueDisplayFormat', '%.3f', ...
                'ValueChangedFcn', @(s,~) app.onRatio(s.Value));
            C.fRatio.Layout.Row = 1; C.fRatio.Layout.Column = 2;
            g.Layout.Row = r; g.Layout.Column = [1 2]; tall(end+1) = r; r = r + 1;

            r = ArrayPatternExplorer.head(L, r, 'Subarrays');
            [C, r] = app.addCtl(L, C, r, sch('subRows'), 'Rows per subarray');
            [C, r] = app.addCtl(L, C, r, sch('subCols'), 'Columns per subarray');
            [C, r] = app.addCtl(L, C, r, sch('subSteer'), 'Phase applied per');

            r = ArrayPatternExplorer.head(L, r, 'Failed elements');
            g = uigridlayout(L, [1 3], 'ColumnWidth', {'1x', '1x', 70}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
            uibutton(g, 'Text', 'Fail 10%', 'ButtonPushedFcn', @(~,~) app.failRandom(0.10), ...
                'Tooltip', 'Switch off a random 10% of the elements');
            uibutton(g, 'Text', 'Restore all', 'ButtonPushedFcn', @(~,~) app.setParam('failed', []));
            C.failLbl = uilabel(g, 'Text', '0 failed');
            g.Layout.Row = r; g.Layout.Column = [1 2]; r = r + 1;
            lb = uilabel(L, 'Text', 'Or click elements in Array geometry.', 'FontSize', 10, 'FontColor', [0.4 0.4 0.4]);
            lb.Layout.Row = r; lb.Layout.Column = [1 2]; r = r + 1;

            r = ArrayPatternExplorer.head(L, r, 'Display');
            [C, r] = app.addCtl(L, C, r, sch('dynRange_db'), 'Dynamic range (dB)');
            [C, r] = app.addCtl(L, C, r, sch('gridStep_deg'), '3D grid step (°)');
            C.geoColor = uidropdown(L, 'Items', {'Amplitude', 'Phase'}, ...
                'ValueChangedFcn', @(s,~) app.setParam('geoColor', s.Value));
            r = ArrayPatternExplorer.row(L, r, 'Geometry colour', C.geoColor);
            hts = repmat({24}, 1, r - 1);
            for k = tall, hts{k} = 44; end
            L.RowHeight = [hts, {'1x'}];

            % ======================= right side =======================
            R = uigridlayout(G, [3 1], 'RowHeight', {'1x', 50, 290}, 'Padding', [0 0 0 0], 'RowSpacing', 6);
            T = uigridlayout(R, [1 2], 'ColumnWidth', {'1.25x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);

            % 3D array pattern
            p3 = uipanel(T, 'BackgroundColor', 'w');
            g3 = uigridlayout(p3, [1 1], 'Padding', [2 2 2 2], 'BackgroundColor', 'w');
            ax3 = uiaxes(g3, 'Color', 'w');
            app.Surf3D = ui.PatternSurface3D(ax3);
            ax3.Title.FontSize = 12;
            ax3.Subtitle.Color = [0.80 0.05 0.05];
            ax3.Subtitle.FontWeight = 'bold';
            hold(ax3, 'on');
            app.H.gl3 = plot3(ax3, NaN, NaN, NaN, 'v', 'MarkerSize', 10, 'LineWidth', 1.5, ...
                'Color', [0.8 0.05 0.05], 'MarkerFaceColor', [1 0.25 0.2], 'PickableParts', 'none');
            app.H.gl3txt = gobjects(1, 8);
            for k = 1:8
                app.H.gl3txt(k) = text(ax3, 0, 0, 0, '', 'Color', [0.75 0.05 0.05], 'FontWeight', 'bold', ...
                    'FontSize', 10, 'Visible', 'off', 'PickableParts', 'none');
            end
            hold(ax3, 'off');
            app.H.ax3 = ax3;

            % right tabs
            C.tabsR = uitabgroup(T, 'SelectionChangedFcn', @(~,~) app.refreshVisible());
            C.tabGeo = uitab(C.tabsR, 'Title', 'Array geometry');
            C.tabUV  = uitab(C.tabsR, 'Title', 'Sine space (u-v)');
            C.tabEl  = uitab(C.tabsR, 'Title', 'Element pattern');
            gg = uigridlayout(C.tabGeo, [1 1], 'Padding', [2 2 2 2]);
            axG = ArrayPatternExplorer.mkAxes(gg);
            axG.DataAspectRatio = [1 1 1];
            xlabel(axG, 'y (λ)'); ylabel(axG, 'z (λ)');
            app.H.geoSub = plot(axG, NaN, NaN, '-', 'Color', [0.55 0.55 0.55], 'LineWidth', 1, 'PickableParts', 'none');
            app.H.geoSc = scatter(axG, NaN, NaN, 40, NaN, 'filled', 'MarkerEdgeColor', [0.2 0.2 0.2], ...
                'ButtonDownFcn', @(~,e) app.onGeoClick(e));
            app.H.geoX = plot(axG, NaN, NaN, 'x', 'Color', [0.85 0.1 0.1], 'MarkerSize', 11, 'LineWidth', 2.2, ...
                'PickableParts', 'none');
            app.H.geoCb = colorbar(axG);
            app.H.axG = axG;

            gu = uigridlayout(C.tabUV, [1 1], 'Padding', [2 2 2 2]);
            axUV = ArrayPatternExplorer.mkAxes(gu);
            axUV.DataAspectRatio = [1 1 1]; axUV.Layer = 'top';
            app.H.uvIm = imagesc(axUV, [-1 1], [-1 1], nan(2), 'AlphaData', 0);
            axUV.YDir = 'normal'; colormap(axUV, parula(256));
            th = linspace(0, 2*pi, 361);
            plot(axUV, cos(th), sin(th), 'k-', 'LineWidth', 1.2, 'PickableParts', 'none');
            app.H.uvFree = plot(axUV, NaN, NaN, '--', 'Color', [0.2 0.2 0.2], 'LineWidth', 1, 'PickableParts', 'none');
            app.H.uvGLi = plot(axUV, NaN, NaN, 'o', 'Color', [0.55 0.55 0.55], 'MarkerSize', 7, 'LineWidth', 1);
            app.H.uvGLv = plot(axUV, NaN, NaN, 'v', 'Color', [0.85 0.1 0.1], 'MarkerFaceColor', [0.85 0.1 0.1], 'MarkerSize', 8, 'LineWidth', 1.5);
            app.H.uvPk = plot(axUV, NaN, NaN, 'o', 'Color', 'w', 'MarkerSize', 10, 'LineWidth', 2);
            app.H.uvTrailL = plot(axUV, NaN, NaN, '.', 'Color', [1 0.45 0.4], 'MarkerSize', 6, 'PickableParts', 'none');
            app.H.uvTrailB = plot(axUV, NaN, NaN, '.', 'Color', [1 1 1], 'MarkerSize', 6, 'PickableParts', 'none');
            app.H.uvCmd = plot(axUV, NaN, NaN, '+', 'Color', 'k', 'MarkerSize', 12, 'LineWidth', 1.8);
            axUV.XLim = [-2.2 2.2]; axUV.YLim = [-2.2 2.2];
            xlabel(axUV, 'v = cos(el) sin(az)'); ylabel(axUV, 'w = sin(el)');
            legend(axUV, [app.H.uvCmd app.H.uvPk app.H.uvGLv app.H.uvGLi app.H.uvFree], ...
                {'commanded', 'main beam', 'grating lobe (visible)', 'grating lobe (outside)', 'GL-free scan limit'}, ...
                'Location', 'southoutside', 'NumColumns', 3, 'FontSize', 9);
            cb = colorbar(axUV); cb.Label.String = 'Directivity (dBi)';
            app.H.axUV = axUV;

            ge = uigridlayout(C.tabEl, [1 1], 'Padding', [2 2 2 2], 'BackgroundColor', 'w');
            axE = uiaxes(ge, 'Color', 'w');
            app.SurfElem = ui.PatternSurface3D(axE);
            app.H.axE = axE;

            % steering sliders + scan animation
            Sg = uigridlayout(R, [1 12], 'ColumnWidth', {84, '1x', 54, 84, '1x', 54, 82, 52, 56, 56, 84, 84}, ...
                'Padding', [6 0 6 0], 'ColumnSpacing', 6);
            uilabel(Sg, 'Text', 'Steer Az (°)', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
            C.azSl = uislider(Sg, 'Limits', [-90 90], 'MajorTicks', -90:30:90, 'MinorTicks', -90:10:90, ...
                'Interruptible', 'off', 'BusyAction', 'cancel', ...
                'ValueChangingFcn', @(~,e) app.drag(@() app.setParam('steerAz_deg', e.Value)), ...
                'ValueChangedFcn', @(s,~) app.release(@() app.setParam('steerAz_deg', round(s.Value, 1))));
            C.azEd = uieditfield(Sg, 'numeric', 'Limits', [-90 90], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.setParam('steerAz_deg', s.Value));
            uilabel(Sg, 'Text', 'Steer El (°)', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
            C.elSl = uislider(Sg, 'Limits', [-90 90], 'MajorTicks', -90:30:90, 'MinorTicks', -90:10:90, ...
                'Interruptible', 'off', 'BusyAction', 'cancel', ...
                'ValueChangingFcn', @(~,e) app.drag(@() app.setParam('steerEl_deg', e.Value)), ...
                'ValueChangedFcn', @(s,~) app.release(@() app.setParam('steerEl_deg', round(s.Value, 1))));
            C.elEd = uieditfield(Sg, 'numeric', 'Limits', [-90 90], 'ValueDisplayFormat', '%.1f', ...
                'ValueChangedFcn', @(s,~) app.setParam('steerEl_deg', s.Value));
            C.scanBtn = uibutton(Sg, 'Text', char([9654 32 'Scan']), 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~,~) app.onScanButton(), ...
                'Tooltip', 'Sweep the beam back and forth; grating lobes leave a red trail in the u-v tab');
            C.scanAxis = uidropdown(Sg, 'Items', {'Az', 'El'}, 'Tooltip', 'Which angle the scan sweeps');
            C.scanLim = uieditfield(Sg, 'numeric', 'Limits', [5 90], 'Value', 75, 'ValueDisplayFormat', '±%g°', ...
                'Tooltip', 'Scan sweeps between -limit and +limit');
            C.scanSpeed = uieditfield(Sg, 'numeric', 'Limits', [1 180], 'Value', 20, 'ValueDisplayFormat', '%g°/s', ...
                'Tooltip', 'Scan speed (deg per second)');
            uibutton(Sg, 'Text', 'Broadside', 'ButtonPushedFcn', @(~,~) app.steer(0, 0));
            uibutton(Sg, 'Text', 'Reset view', 'ButtonPushedFcn', @(~,~) app.resetViews(), ...
                'Tooltip', 'Back to the toolbox view angle [135 20]. Drag in the 3D plot to rotate.');

            % bottom: cuts + characteristics
            B = uigridlayout(R, [1 2], 'ColumnWidth', {'1.55x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
            C.tabsB = uitabgroup(B, 'SelectionChangedFcn', @(~,~) app.refreshVisible());
            C.tabAz = uitab(C.tabsB, 'Title', 'Azimuth cut');
            C.tabElc = uitab(C.tabsB, 'Title', 'Elevation cut');
            [app.H.axAz, app.H.cutAz] = app.mkCut(C.tabAz, 'Azimuth (deg)', [-180 180]);
            [app.H.axEl, app.H.cutEl] = app.mkCut(C.tabElc, 'Elevation (deg)', [-90 90]);
            pc = uipanel(B, 'Title', 'Array Characteristics');
            C.charPanel = pc;
            gc = uigridlayout(pc, [1 1], 'Padding', [2 2 2 2]);
            C.table = uitable(gc, 'ColumnName', {'Quantity', 'Value'}, 'RowName', {}, ...
                'ColumnWidth', {190, 'auto'}, 'FontSize', 11);
            app.C = C;
        end

        function [C, r] = addCtl(app, L, C, r, s, label)
            n = s.name;
            if ~isempty(s.choices)
                h = uidropdown(L, 'Items', s.choices, 'ValueChangedFcn', @(src,~) app.onCtl(n, src.Value));
            elseif islogical(s.default)
                h = uicheckbox(L, 'Text', '', 'ValueChangedFcn', @(src,~) app.onCtl(n, src.Value));
            elseif any(strcmp(n, {'nRows','nCols','ringN','nbar','phaseBits','subRows','subCols'}))
                h = uispinner(L, 'Limits', [s.min s.max], 'Step', 1, 'RoundFractionalValues', 'on', ...
                    'ValueChangedFcn', @(src,~) app.onCtl(n, src.Value));
            else
                h = uieditfield(L, 'numeric', 'Limits', [s.min s.max], 'ValueDisplayFormat', '%.4g', ...
                    'ValueChangedFcn', @(src,~) app.onCtl(n, src.Value));
            end
            h.Tooltip = s.desc;
            C.(n) = h;
            r = ArrayPatternExplorer.row(L, r, label, h);
        end

        function [ax, h] = mkCut(~, tab, xl, xlim)
            g = uigridlayout(tab, [1 1], 'Padding', [2 2 2 2]);
            ax = ArrayPatternExplorer.mkAxes(g);
            h.elem = plot(ax, NaN, NaN, '--', 'Color', [0.85 0.33 0.10], 'LineWidth', 1.2);
            h.af = plot(ax, NaN, NaN, '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.9);
            h.tot = plot(ax, NaN, NaN, '-', 'Color', [0 0.447 0.741], 'LineWidth', 1.6);
            % plain lines, not xline/yline: moving a labelled ConstantLine in a
            % uiaxes with an outside legend took over a minute per update
            plot(ax, xlim, [-3 -3], ':', 'Color', [0.5 0.5 0.5], 'PickableParts', 'none');
            text(ax, xlim(2), -3, '-3 dB ', 'Color', [0.45 0.45 0.45], 'FontSize', 9, ...
                'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'PickableParts', 'none');
            h.steer = plot(ax, [0 0], [-200 10], ':', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.2);
            h.gl = plot(ax, NaN, NaN, 'v', 'Color', [0.8 0.05 0.05], 'MarkerFaceColor', [1 0.25 0.2], ...
                'MarkerSize', 9, 'LineWidth', 1.2);
            ax.XLim = xlim; ax.XTick = xlim(1):30:xlim(2);
            xlabel(ax, xl); ylabel(ax, 'dB');
            legend(ax, [h.tot h.af h.elem h.steer h.gl], {'Total = element × AF (re peak)', ...
                'Array factor |AF|²/(Σ|w|)²', 'Element |E|²', 'commanded', 'grating lobe'}, 'Location', 'southoutside', ...
                'NumColumns', 5, 'FontSize', 9, 'AutoUpdate', 'off');
        end

        function resetViews(app)
            view(app.H.ax3, 135, 20);
            view(app.H.axE, 135, 20);
        end
    end

    methods (Static, Access = private)
        function s = elemLabel(p)
            switch p.element
                case 'Cosine', s = sprintf('cosine [%g %g]', p.cosPowAz, p.cosPowEl);
                case 'Sinc',   s = sprintf('sinc, BW [%g %g] deg', p.sincBwAz_deg, p.sincBwEl_deg);
                otherwise
                    s = 'isotropic';
                    if p.backBaffle, s = 'isotropic, back-baffled'; end
            end
        end

        function s = lobeText(gl)
            if isempty(gl.rel_db), s = '—'; return, end
            [mx, i] = max(gl.rel_db);
            s = sprintf('%+.1f dB at [%.1f, %.1f]', mx, gl.az(i), gl.el(i));
        end

        function s = dbOrDash(v, u)
            if isnan(v), s = '—'; else, s = sprintf('%.2f %s', v, u); end
        end

        function [X, Y] = vlines(x, h)
            X = reshape([x(:) x(:) nan(numel(x),1)].', 1, []);
            Y = reshape(repmat([-h h NaN], numel(x), 1).', 1, []);
        end

        function sset(h, varargin)
            for k = 1:2:numel(varargin)
                if ~isequaln(get(h, varargin{k}), varargin{k+1}), set(h, varargin{k}, varargin{k+1}); end
            end
        end

        function ax = mkAxes(parent)
            ax = uiaxes(parent);
            hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
            ax.FontSize = 10;
            ax.Toolbar.Visible = 'off';
            disableDefaultInteractivity(ax);
        end

        function r = row(L, r, label, comp)
            lb = uilabel(L, 'Text', label, 'FontSize', 11);
            lb.Layout.Row = r; lb.Layout.Column = 1;
            comp.Layout.Row = r; comp.Layout.Column = 2;
            r = r + 1;
        end

        function r = head(L, r, text)
            lb = uilabel(L, 'Text', text, 'FontWeight', 'bold', 'FontSize', 12, 'FontColor', [0.1 0.3 0.6]);
            lb.Layout.Row = r; lb.Layout.Column = [1 2];
            r = r + 1;
        end
    end
end
