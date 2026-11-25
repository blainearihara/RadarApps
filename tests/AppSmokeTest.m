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
end
