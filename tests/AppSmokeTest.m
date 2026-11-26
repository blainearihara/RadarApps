classdef AppSmokeTest < matlab.unittest.TestCase
    %APPSMOKETEST  Headless UI smoke test for MatchedFilterExplorer (no clicking).
    %   Builds the app hidden, drives it through the public API over every modulation, view,
    %   component, axis unit and target preset, checks the cache against +core, and times
    %   slider updates.

    properties
        App
    end

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'apps')));
        end
    end

    methods (TestMethodSetup)
        function build(tc)
            tc.App = MatchedFilterExplorer('Visible', 'off');
            tc.addTeardown(@() tc.App.close());
        end
    end

    methods (Test)
        function cacheMatchesCore(tc)
            o = core.simulate(tc.App.P);
            c = tc.App.getCache();
            tc.verifyEqual(c.sim.y, o.y, 'AbsTol', 1e-15);
        end

        function everyModeRuns(tc)
            app = tc.App;
            mods = {'Rect', 'LFM', 'NLFM', 'PhaseCode'};  views = {'fixedFilter', 'correlation'};
            comps = {'abs', 'Re', 'Im'};  units = {'time', 'range'};
            n = 0;
            for i = 1:numel(mods)
                app.setParam('modulation', mods{i});
                for j = 1:numel(views)
                    for k = 1:numel(comps)
                        for u = 1:numel(units)
                            app.setParams(struct('view', views{j}, 'outComp', comps{k}, ...
                                'axisUnit', units{u}, 'sigComp', 'Im'));
                            d = app.getCache().der;
                            for lag = [-d.margin_s, 0, 0.4*d.PRI_s, d.PRI_s]
                                app.setLag(lag);
                                n = n + 1;
                            end
                        end
                    end
                end
            end
            fprintf('[UI] %d mode/lag combinations drawn without error\n', n);
            tc.verifyEqual(app.Lag_s, d.PRI_s - d.dt_s, 'AbsTol', 1e-12);   % clamped to the PRI end
        end

        function presetsAndToggles(tc)
            app = tc.App;
            names = core.targetPresetNames();
            for k = 1:numel(names)
                app.setParam('eclipseOn', false);
                app.applyTargetPreset(names{k});
                tc.verifyNotEmpty(app.P.targets);
            end
            tc.verifyTrue(app.P.eclipseOn || ~strcmp(names{end}, 'Eclipsed target'));
            app.setParams(struct('noiseOn', true, 'snr_db', 10, 'mfWindow', 'chebyshev', ...
                'windowPlacement', 'tx', 'eclipseOn', true, 'trec_s', 10e-6, 'zoom', 1, 'osf', 2));
            app.setParam('seed', app.P.seed + 1);
            app.setParams(struct('passband', true, 'fcRatio', 3));
            for v = {'fixedFilter', 'correlation'}
                app.setParam('view', v{1});
                app.setLag(app.getCache().sim.scene.tgt(1).delayWrapped_s);
            end
            app.setParams(struct('passband', false, 'modulation', 'PhaseCode', 'code', 'Frank', 'codeLen', 25));
            tc.verifyEqual(app.getCache().der.N_T, 25 * app.P.osf);
            pr = core.nlfmPresets();
            app.setParam('modulation', 'NLFM');
            for k = 1:numel(pr), app.applyNlfmPreset(k); end
            tc.verifyEqual(app.P.nlfm_a, pr(end).a);
        end

        function badValueIsRejectedAndStateKept(tc)
            app = tc.App;
            before = app.P;
            tc.verifyError(@() app.setParam('duty', 2), 'core:badParam');
            tc.verifyEqual(app.P, before);
        end

        function snapshotWritesPng(tc)
            f = [tempname '.png'];
            tc.App.snapshot(f);
            d = dir(f);
            fprintf('[UI] snapshot %d bytes\n', d.bytes);
            tc.verifyGreaterThan(d.bytes, 50e3);
            delete(f);
        end

        function playAdvancesTime(tc)
            app = tc.App;
            app.setLag(-Inf);  t0 = app.time();
            app.play();
            pause(0.8);
            tc.verifyTrue(app.isPlaying());
            app.pausePlay();
            dtSim = app.time() - t0;
            fprintf('[UI] Play: %.1f us of simulated time in 0.8 s (speed %.1f us/s)\n', dtSim*1e6, ...
                app.P.playRate * app.getCache().der.PRI_s * 1e6);
            tc.verifyGreaterThan(dtSim, 0);
            tc.verifyFalse(app.isPlaying());
        end

        function nauticalMiles(tc)
            % distUnit = 'nmi': target range entry, table and axis all in nautical miles.
            app = tc.App;
            c = 299792458;
            app.setParams(struct('distUnit', 'nmi', 'axisUnit', 'range'));
            app.moveTarget(1, 40, false);                       % 40 nmi
            tc.verifyEqual(app.P.targets(1).delay_s, 2*40*1852/c, 'RelTol', 1e-12);
            app.setTime(app.P.targets(1).delay_s);
            tc.verifyEqual(app.time(), 2*40*1852/c, 'AbsTol', app.getCache().der.dt_s);
            app.setParam('distUnit', 'km');                     % switching back keeps the target
            tc.verifyEqual(app.P.targets(1).delay_s, 2*40*1852/c, 'RelTol', 1e-12);
        end

        function targetSlidersAndZoom(tc)
            app = tc.App;
            app.applyTargetPreset('Two targets, resolvable');
            c = 299792458;
            app.moveTarget(2, 47, true);              % mid-drag
            app.moveTarget(2, 47.5, false);           % release
            tc.verifyEqual(app.P.targets(2).delay_s, 2*47.5e3/c, 'RelTol', 1e-12);
            tc.verifyEqual(numel(app.P.targets), 2);
            app.setParam('targets', [app.P.targets, core.makeTargets(1e-4, -6, 0, 0)]);   % add one
            tc.verifyEqual(numel(app.P.targets), 3);
        end

        function waveformSliders(tc)
            % Duty factor, pulse width and Doppler are slider + box pairs (like the PRF):
            % dragging updates the model live, and model changes move the slider back.
            app = tc.App;
            fig = app.Figure;
            dSl  = findall(fig, 'Tag', 'dutySlider');
            pwSl = findall(fig, 'Tag', 'pwSlider');
            fdSl = findall(fig, 'Tag', 'fdSlider');
            tc.verifyNumElements([dSl pwSl fdSl], 3);
            drag = @(sl, v) sl.ValueChangingFcn(sl, struct('Value', v));
            release = @(sl, v) AppSmokeTest.release(sl, v);

            % duty: keeps the PRF, so T = d/PRF
            prf0 = app.P.duty / app.P.pw_s;
            for d = [0.05 0.1 0.2]                     % a drag through several values
                drag(dSl, d);
                tc.verifyEqual(app.P.duty, d, 'AbsTol', 1e-12);
                tc.verifyEqual(app.P.pw_s, d / prf0, 'RelTol', 1e-9);
            end
            release(dSl, 0.25);
            tc.verifyEqual(app.P.duty, 0.25, 'AbsTol', 1e-12);

            % pulse width: keeps the duty factor, the PRF follows
            d0 = app.P.duty;
            drag(pwSl, 120);  release(pwSl, 150);
            tc.verifyEqual(app.P.pw_s, 150e-6, 'RelTol', 1e-12);
            tc.verifyEqual(app.P.duty, d0, 'AbsTol', 1e-12);
            prfSl = findall(fig, 'Tag', 'prfSlider');
            tc.verifyEqual(prfSl.Value, d0 / 150e-6, 'RelTol', 1e-9);   % PRF slider follows

            % Doppler (kHz): slider spans +-B/2 and tracks a bandwidth change
            B = app.P.bw_hz;
            tc.verifyEqual(fdSl.Limits, [-B/2 B/2] / 1e3);
            tc.verifyEqual(fdSl.MajorTickLabels{end}, sprintf('%g', B/2/1e3));
            drag(fdSl, 1);  release(fdSl, -2);
            tc.verifyEqual(app.P.fd_hz, -2000);
            app.setParam('bw_hz', 2*B);
            tc.verifyEqual(fdSl.Limits, [-B B] / 1e3);
            tc.verifyEqual(fdSl.Value, -2);

            % bandwidth (MHz): live drag; narrowing B pulls the Doppler inside +-B/2
            bwSl = findall(fig, 'Tag', 'bwSlider');
            drag(bwSl, 1.0);  release(bwSl, 1.5);
            tc.verifyEqual(app.P.bw_hz, 1.5e6, 'RelTol', 1e-12);
            app.setParam('fd_hz', 300e3);
            release(bwSl, 0.4);                        % B/2 = 200 kHz < 300 kHz
            tc.verifyEqual(app.P.bw_hz, 0.4e6, 'RelTol', 1e-12);
            tc.verifyEqual(app.P.fd_hz, 200e3, 'RelTol', 1e-12);
            tc.verifyEqual(fdSl.Value, 200, 'RelTol', 1e-12);
            app.setParams(struct('fd_hz', 0, 'bw_hz', B));

            % input SNR (dB)
            snrSl = findall(fig, 'Tag', 'snrSlider');
            drag(snrSl, -5);  release(snrSl, 12);
            tc.verifyEqual(app.P.snr_db, 12);
            app.setParam('snr_db', -20);
            tc.verifyEqual(snrSl.Value, -20);

            % the box path still works and moves the slider
            app.setParam('duty', 0.3);
            tc.verifyEqual(dSl.Value, 0.3, 'AbsTol', 1e-12);

            % phase codes fix T = N/B: pulse-width slider disabled, duty slider still drives d
            app.setParam('modulation', 'PhaseCode');
            tc.verifyEqual(char(pwSl.Enable), 'off');
            release(dSl, 0.1);
            tc.verifyEqual(app.P.duty, 0.1, 'AbsTol', 1e-12);
            app.setParam('modulation', 'LFM');
            tc.verifyEqual(char(pwSl.Enable), 'on');
        end

        function slidersMoveInSteps(tc)
            % Each waveform/noise slider snaps to its step; the box accepts any value; a linked
            % parameter that follows shows its exact (off-grid) value.
            app = tc.App;
            fig = app.Figure;
            app.setParams(struct('modulation', 'LFM', 'fd_hz', 0));
            sl = @(tag) findall(fig, 'Tag', tag);
            drag = @(s, v) s.ValueChangingFcn(s, struct('Value', v));
            steps = {'dutySlider', 0.01; 'pwSlider', 10; 'prfSlider', 10; 'bwSlider', 0.01; ...
                'fdSlider', 0.5; 'snrSlider', 1};
            for k = 1:size(steps, 1)
                tc.verifyEqual(sl(steps{k, 1}).Step, steps{k, 2}, steps{k, 1});
            end
            % drags land on the grid
            drag(sl('prfSlider'), 717.3);
            tc.verifyEqual(app.P.duty / app.P.pw_s, 720, 'RelTol', 1e-9);
            drag(sl('pwSlider'), 123.4);
            tc.verifyEqual(app.P.pw_s, 120e-6, 'RelTol', 1e-12);
            tc.verifyEqual(sl('prfSlider').Value, app.P.duty / 120e-6, 'RelTol', 1e-9);  % PRF follows, off-grid ok
            drag(sl('dutySlider'), 0.2337);
            tc.verifyEqual(app.P.duty, 0.23, 'AbsTol', 1e-12);
            drag(sl('bwSlider'), 1.2345);
            tc.verifyEqual(app.P.bw_hz, 1.23e6, 'RelTol', 1e-12);
            drag(sl('fdSlider'), 1.3);
            tc.verifyEqual(app.P.fd_hz, 1500, 'AbsTol', 1e-9);
            drag(sl('snrSlider'), 7.6);
            tc.verifyEqual(app.P.snr_db, 8);
            % release snaps the thumb too
            s = sl('pwSlider');  s.Value = 147;  s.ValueChangedFcn(s, []);
            tc.verifyEqual(s.Value, 150);  tc.verifyEqual(app.P.pw_s, 150e-6, 'RelTol', 1e-12);
            % the box takes exact values
            app.setParam('pw_s', 123.4e-6);
            tc.verifyEqual(s.Value, 123.4, 'AbsTol', 1e-9);
            % Doppler limits stay on the 0.5 kHz grid for an odd bandwidth
            app.setParams(struct('fd_hz', 0, 'bw_hz', 0.333e6));
            tc.verifyEqual(sl('fdSlider').Limits, [-166.5 166.5]);
            % the combined f(t) / spectrum tab: f(t) on the left third, spectrum the right two
            a4 = findall(fig, 'Tag', 'finstAxes');  a5 = findall(fig, 'Tag', 'specAxes');
            tc.verifyEqual(a4.Parent, a5.Parent);
            tc.verifyEqual(a4.Layout.Tile, 1);  tc.verifyEqual(a5.Layout.TileSpan, [1 2]);
        end

        function frequencyPlotsZoom(tc)
            % Instantaneous-frequency and spectrum plots zoom/pan like the output plot; the
            % user's zoom survives a redraw that keeps the natural window; Reset zoom restores it.
            app = tc.App;
            fig = app.Figure;
            app.setParam('modulation', 'LFM');
            % a change that moves each plot's natural window: T for f(t), B for the spectrum
            changes = {'finstAxes', 'pw_s'; 'specAxes', 'bw_hz'};
            for k = 1:2
                tag = changes(k, 1);  pname = changes{k, 2};
                ax = findall(fig, 'Tag', tag{1});
                tc.verifyNumElements(ax, 1);
                cls = arrayfun(@class, ax.Interactions, 'UniformOutput', false);
                tc.verifyTrue(any(contains(cls, 'Zoom')), [tag{1} ': no zoom interaction']);
                tc.verifyTrue(any(contains(cls, 'Pan')), [tag{1} ': no pan interaction']);
                natX = ax.XLim;  natY = ax.YLim;
                zx = natX(1) + [0.25 0.5] * diff(natX);  zy = natY(1) + [0.4 0.9] * diff(natY);
                ax.XLim = zx;  ax.YLim = zy;          % what a wheel zoom does
                app.setParam('snr_db', app.P.snr_db + 1);   % redraw, same waveform
                tc.verifyEqual(ax.XLim, zx, 'AbsTol', 1e-12);
                tc.verifyEqual(ax.YLim, zy, 'AbsTol', 1e-12);
                btn = findall(fig, 'Type', 'uibutton', 'Text', 'Reset zoom');
                btn.ButtonPushedFcn(btn, []);
                tc.verifyEqual(ax.XLim, natX, 'AbsTol', 1e-12);
                tc.verifyEqual(ax.YLim, natY, 'AbsTol', 1e-12);
                ax.XLim = zx;                          % zoomed, then the waveform changes:
                v0 = app.P.(pname);
                app.setParam(pname, v0 * 1.5);         % the new natural window is shown
                tc.verifyNotEqual(ax.XLim, zx);
                app.setParam(pname, v0);
            end
        end

        function dopplerTrueAndMeasuredLines(tc)
            % Output plot: red dashed line at the true delay, orange line at the output peak.
            % They coincide without Doppler and split with it (LFM shift -fd T/B).
            app = tc.App;
            fig = app.Figure;
            app.setParams(struct('modulation', 'LFM', 'chirpDir', 'up', 'fd_hz', 0, 'axisUnit', 'time'));
            trueL = findall(fig, 'Tag', 'trueDelayLine');
            measL = findall(fig, 'Tag', 'measPeakLine');
            tg = app.getCache().sim.scene.tgt;
            tc.verifyEqual(trueL.XData(1), tg(1).delayWrapped_s * 1e6, 'AbsTol', 1e-9);
            tc.verifyEqual(measL.XData(1), trueL.XData(1), 'AbsTol', 1e-3);
            fd = 20e3;
            app.setParam('fd_hz', fd);
            d = app.getCache().der;
            th = -fd * d.T_s / app.P.bw_hz;            % up-chirp: +fd -> peak earlier
            tc.verifyEqual(trueL.XData(1), tg(1).delayWrapped_s * 1e6, 'AbsTol', 1e-9);   % true stays
            tc.verifyEqual(measL.XData(1) - trueL.XData(1), th * 1e6, 'AbsTol', 0.5 * d.dt_s * 1e6);
            tc.verifyEqual(measL.LineWidth, trueL.LineWidth);   % same thin line
            % labels: red = true range only, orange = measured range, on opposite sides; with
            % the peak earlier (shift < 0) orange is left of its line, red right of its line
            tL = findall(fig, 'Tag', 'trueLabel1');  mL = findall(fig, 'Tag', 'measLabel1');
            c = 299792458;
            tc.verifyEqual(strtrim(tL.String), sprintf('T1 (%.2f km)', c*tg(1).delayWrapped_s/2e3));
            tg = app.getCache().sim.scene.tgt;
            tc.verifyEqual(strtrim(mL.String), sprintf('T1 (%.2f km)', c*tg(1).peakDelay_s/2e3));
            tc.verifyEqual({mL.HorizontalAlignment, tL.HorizontalAlignment}, {'right', 'left'});
            tc.verifyEqual(mL.Position(1), measL.XData(1), 'AbsTol', 1e-9);
            app.setParam('fd_hz', -fd);                % lines cross: labels swap sides
            tc.verifyGreaterThan(measL.XData(1), trueL.XData(1));
            tc.verifyEqual({mL.HorizontalAlignment, tL.HorizontalAlignment}, {'left', 'right'});
            app.setParam('fd_hz', fd);
            rd = findall(fig, 'Type', 'uitable');
            rd = rd(arrayfun(@(t) isequal(t.ColumnName, {'Quantity'; 'Value'}) || ...
                isequal(t.ColumnName, {'Quantity', 'Value'}), rd));
            tc.verifyTrue(any(strcmp(rd.Data(:, 1), 'Doppler peak shift, T1 (measured)')));
            app.setParam('modulation', 'NLFM');        % NLFM: measured line still follows the peak
            y = abs(app.getCache().sim.yClean);  tg = app.getCache().sim.scene.tgt;
            [~, i] = max(y);  dt2 = app.getCache().der.dt_s;
            tc.verifyEqual(measL.XData(1), (i - 1) * dt2 * 1e6, 'AbsTol', dt2 * 1e6);
            tc.verifyEqual(measL.XData(1), tg(1).peakDelay_s * 1e6, 'AbsTol', 1e-9);
        end

        function sliderUpdateTiming(tc)
            app = tc.App;
            d = app.getCache().der;
            lags = linspace(-d.margin_s, d.PRI_s, 120);
            app.setLag(lags(1));
            ms = app.timeLagUpdates(lags);
            fprintf('[UI] slider update (hidden figure): %.1f ms per update (%.0f updates/s)\n', ms, 1e3/ms);
            tc.verifyLessThan(ms, 1000/30 * 3);   % loose here; milestone 3 benchmarks visible
        end
    end

    methods (Static, Access = private)
        function release(sl, v)
            sl.Value = v;
            sl.ValueChangedFcn(sl, []);
        end
    end
end
