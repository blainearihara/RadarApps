classdef DopplerAppSmokeTest < matlab.unittest.TestCase
    %DOPPLERAPPSMOKETEST Builds DopplerFilterExplorer hidden and drives it through its public API.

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
            tc.App = DopplerFilterExplorer('Visible', 'off');
            tc.addTeardown(@() tc.App.close());
        end
    end

    methods (Test)
        function a01_defaultMapShowsTheTarget(tc)
            r = tc.App.result();  c = r.cfg;
            tc.verifySize(r.P, [c.wave.N_PRI, c.sp.nfft]);
            tc.verifySize(r.X, [c.wave.N_PRI, c.wave.N, 20]);
            m = r.meas;
            fprintf('\na01 default: peak %.2f dB (expected %.2f), errors %.3f range bins, %.3f Doppler bins\n', ...
                m.peak_db, m.expected_db, m.errR_bins, m.errD_bins);
            tc.verifyLessThan(abs(m.errR_bins), 0.5);
            tc.verifyLessThan(abs(m.errD_bins), 0.5);
        end

        function a02_stageSwitchesAndChannelView(tc)
            a = tc.App;
            a.setParam('dfOn', false);
            r = a.result();
            tc.verifySize(r.P, [r.cfg.wave.N_PRI, r.cfg.wave.N]);
            tc.verifyEqual(a.Timing.level, 3);
            a.setParam('pcOn', false);
            tc.verifyEqual(a.Timing.level, 2);
            a.setParams(struct('pcOn', true, 'dfOn', true, 'chanView', 'mean'));
            r = a.result();
            rows = r.cfg.wave.range_m > 40e3 & r.cfg.wave.range_m < 160e3;   % clear of the eclipse
            noise = median(r.P(rows, :), 'all');
            fprintf('a02 mean-over-channels median cell %.3f (noise 1 -> median of mean of 20 exponentials ~0.98)\n', noise);
            tc.verifyEqual(noise, 0.98, 'AbsTol', 0.03);
            a.setParam('chanView', 'max');
            tc.verifyEqual(a.Timing.level, 4);
        end

        function a03_sceneTimeMovesTheCpi(tc)
            a = tc.App;
            a.setParam('t0_s', 2);
            r = a.result();  cfg = r.cfg;
            k = core.scene.losKinematics(cfg, cfg.tgt(1), 2);
            tc.verifyEqual(r.sc.t_s(1), 2);
            tc.verifyEqual(r.truth(1).R_m(1), k.R_m, 'AbsTol', 1e-9);
            fprintf('a03 t0 = 2 s: R %.1f m, Rdot %.2f m/s at the first pulse\n', k.R_m, k.Rdot_mps);
        end

        function a04_addMoveAndRemoveTargets(tc)
            a = tc.App;
            a.addTarget();
            r = a.result();
            tc.verifyNumElements(r.truth, 2);
            tc.verifyEqual(a.Sel, 2);
            tc.verifyEqual(r.cfg.tgt(2).range0_m - r.cfg.tgt(1).range0_m, 5e3, 'AbsTol', 1e-9);
            tc.verifyEqual(r.cfg.tgt(2).az0_deg, r.cfg.tgt(1).az0_deg, 'AbsTol', 1e-12);
            a.setTarget(2, 'azOffset_deg', -1.2);
            tc.verifyEqual(a.result().cfg.tgt(2).az0_deg, 20 - 1.2, 'AbsTol', 1e-9);
            a.selectTarget(1);
            tc.verifyEqual(a.Sel, 1);
            a.removeTarget(1);
            tc.verifyNumElements(a.result().truth, 1);
            a.removeTarget();
            tc.verifyEmpty(a.result().truth);
            tc.verifyEqual(a.Sel, 0);
            a.addTarget();
            tc.verifyNumElements(a.result().truth, 1);
        end

        function a05_unitsViewsAndRandomDraws(tc)
            a = tc.App;
            a.setParam('distUnit', 'nmi');
            tc.verifyEqual(a.Spec.t1_range_m.scale, 1852);
            tc.verifyEqual(a.Spec.t1_range_m.ed.Value, 60, 'AbsTol', 1e-9);   % 111.12 km = 60 nmi
            tc.verifyEqual(a.Spec.ownE_m.scale, 1852);
            tc.verifyEqual(a.H.rcLine.XData(end), a.result().cfg.wave.range_m(end) / 1852, 'AbsTol', 1e-9);
            tc.verifySubstring(a.H.map.YLabel.String, 'nmi');
            a.setParam('distUnit', 'km');
            a.showTab('doppler');  a.showTab('range');
            a.setParam('swerling', 1);
            f1 = a.result().truth.swFactor;
            X1 = a.result().X;
            a.randomizeRcs();
            f2 = a.result().truth.swFactor;
            tc.verifyNotEqual(f1, f2);
            a.setParam('targets', core.scene.makeTarget('rcs_dbsm', -40));   % noise dominates
            a.setParam('noiseOn', true);
            tc.verifyGreaterThan(numel(X1), 0);
            fprintf('a05 Swerling 1 factors %.3f -> %.3f after Randomize\n', f1, f2);
        end

        function a06_badValuesAreRejected(tc)
            a = tc.App;
            tc.verifyError(@() a.setParam('subarrayRatio', 11), 'doppler:badParam');
            tc.verifyEqual(a.P.subarrayRatio, 3);                 % unchanged
            tc.verifyError(@() a.setParam('prf_hz', 1e6), 'doppler:badParam');
        end

        function a08_mapOrientation3dAndViews(tc)
            a = tc.App;
            a.setParam('plotDim', '2D');
            r = a.result();  H = a.H;
            tc.verifyEqual(H.img.XData, [r.cfg.sp.rdot_mps(end) r.cfg.sp.rdot_mps(1)], 'AbsTol', 1e-9);  % x = range rate
            tc.verifyEqual(H.img.YData, [0 r.cfg.wave.range_m(end)/1e3], 'AbsTol', 1e-9);              % y = range (km)
            a.setParam('plotDim', '3D');
            tc.verifyEqual(a.Timing.level, 4);
            tc.verifyTrue(strcmp(H.surf.Visible, 'on') && strcmp(H.img.Visible, 'off'));
            tc.verifyLessThanOrEqual(size(H.surf.ZData), [400 256]);
            tc.verifyEqual(max(H.surf.ZData(:)), max(10*log10(r.P(:))), 'AbsTol', 1e-9);   % max pooling keeps the peak
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_map3d.png'));
            a.showFigures('waveform');
            tc.verifyFalse(a.Stale.waveform);
            a.snapshot(fullfile(root, 'out', 'doppler_pulse.png'));
            a.showFigures('antenna');
            tc.verifyFalse(a.Stale.antenna);
            g = 10*log10(60 * 0.2);
            tc.verifyEqual(max(H.aTx.YData), g, 'AbsTol', 1e-6);      % N g_e at the beam centre
            a.snapshot(fullfile(root, 'out', 'doppler_antenna.png'));
            a.setParam('numElem', 40);                                % stale -> redrawn while shown
            tc.verifyEqual(max(H.aTx.YData), 10*log10(40 * 0.2), 'AbsTol', 1e-6);
            for t = {'geometry', 'element', 'uv', 'array'}, a.showTab(t{1}); end
            a.setParams(struct('plotDim', '2D', 'plotScale', 'linear'));          % cuts, linear gains
            tc.verifyEqual(max(H.arAzL.YData), 40 * 0.2, 'RelTol', 1e-6);
            tc.verifyEqual(H.map.CLim(1), 0);
            a.snapshot(fullfile(root, 'out', 'doppler_antenna_2d_linear.png'));
            a.setParams(struct('plotDim', '3D', 'plotScale', 'dB'));
            a.showFigures('scene');
            fprintf('a08 map x = range rate, y = range; 3D surface %dx%d; pulse and antenna views drawn\n', size(H.surf.ZData));
        end

        function a07_updateRatesAndSnapshot(tc)
            a = tc.App;
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_default.png'));
            full = a.timeParamUpdates('t0_s', 0.2:0.2:1.0);
            df   = a.timeParamUpdates('dopFftStep', [2 3 1 0 1]);
            view = a.timeParamUpdates('chanView', {'mean', 'max', 'mean', 'max'});
            fprintf('a07 ms per update (hidden figure): full %.0f, from Doppler filtering %.0f, map only %.0f\n', ...
                full, df, view);
            tc.verifyLessThan(full, 3000);
        end

        function a09_panelsLinksAntennaAndHeldScales(tc)
            a = tc.App;
            % Kinematics sub-panels: Ownship + one per target, spawned by Add, hidden by Remove
            tc.verifyNumElements(a.TgtSub, 1);
            a.addTarget();
            tc.verifyNumElements(a.TgtSub, 2);
            tc.verifyEqual(a.TgtSub(2).btn.Visible, matlab.lang.OnOffSwitchState.on);
            % ENU position <-> range / azimuth offset / elevation
            p0 = a.result().cfg.tgt(2).pos0;
            a.setTarget(2, 'posE_m', p0(1) + 2000);
            p1 = a.result().cfg.tgt(2).pos0;
            tc.verifyEqual(p1, p0 + [2000 0 0], 'AbsTol', 1e-6);
            tc.verifyEqual(a.Spec.t2_posE_m.ed.Value, p1(1) / 1e3, 'AbsTol', 1e-9);
            a.setTarget(2, 'range_m', 120e3);
            tc.verifyEqual(norm(a.result().cfg.tgt(2).pos0 - a.result().cfg.own.pos0), 120e3, 'AbsTol', 1e-6);
            a.removeTarget(2);
            tc.verifyEqual(a.TgtSub(2).btn.Visible, matlab.lang.OnOffSwitchState.off);
            % subarray ratio, failed elements, element pattern
            a.setParams(struct('numElem', 61, 'subarrayRatio', 4));
            c = a.result().cfg.ant;
            tc.verifyEqual(c.numChan, 16);
            tc.verifyEqual(c.Mfull(end), 1);                              % 61 = 15 x 4 + 1
            a.setParam('failPct', 10);
            f1 = a.result().cfg.ant.failed;
            tc.verifyNumElements(f1, 6);
            a.randomizeFailures();
            tc.verifyNotEqual(a.result().cfg.ant.failed, f1);
            a.setParam('elemPattern', 'Cosine');
            a.showFigures('antenna');  a.showTab('element');
            tc.verifyEqual(a.H.elG3.Visible, matlab.lang.OnOffSwitchState.on);
            a.setParam('patternStep_deg', 5);
            tc.verifyEqual(size(a.H.surfEl.Surf.ZData), [37 73]);         % el -90:5:90 x az -180:5:180
            a.showFigures('scene');
            % held scales: a slider move does not shrink the map; Rescale fits again
            a.setParam('t0_s', 0);
            yl = a.H.map.YLim;  cl = a.H.map.CLim;
            a.setParam('t0_s', 4);
            tc.verifyEqual(a.H.map.YLim, yl);
            tc.verifyGreaterThanOrEqual(diff(a.H.map.CLim), diff(cl));
            a.rescalePlots();
            tc.verifyNotEmpty(fieldnames(a.Held));
            fprintf('a09 %d channels (last %d el.), %d failed, map y %.1f-%.1f km held\n', ...
                c.numChan, c.Mfull(end), numel(f1), yl);
        end
    end
end
