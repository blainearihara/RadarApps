classdef RadarAppSmokeTest < matlab.unittest.TestCase
    %RADARAPPSMOKETEST Builds RadarAppExplorer hidden and drives it through its public API.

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
            tc.App = RadarAppExplorer('Visible', 'off');
            tc.addTeardown(@() tc.App.close());
            % a01-a17 are App 4's tests: no clutter, no beamforming (the channel-combined map);
            % r01 on test the beamforming and clutter of this app
            tc.App.setParams(struct('distUnit', 'km', 'clutterOn', false, 'bfOn', false));   % km: a16 checks nmi
        end
    end

    methods (Test)
        function a01_defaultMapShowsTheTarget(tc)
            r = tc.App.result();  c = r.cfg;
            tc.verifySize(r.P, [c.wave.N_PRI, c.sp.nfft]);
            tc.verifySize(r.X, [c.wave.N_PRI, c.wave.N, 15]);           % 60 elements at 4:1
            m = r.meas;
            fprintf('\na01 default: peak %.2f dB (expected %.2f), errors %.3f range bins, %.3f Doppler bins\n', ...
                m.peak_db, m.expected_db, m.errR_bins, m.errD_bins);
            tc.verifyLessThan(abs(m.errR_bins), 2);                     % noisy, max over channels (~9 dB per channel)
            tc.verifyLessThan(abs(m.errD_bins), 2);
            tc.App.setParam('noiseOn', false);                           % noise-free: on the bin
            m = tc.App.result().meas;
            tc.verifyLessThan(abs([m.errR_bins, m.errD_bins]), 0.05);
            tc.App.setParam('noiseOn', true);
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
            nc = r.cfg.ant.numChan;
            fprintf('a02 mean-over-channels median cell %.3f (noise 1 -> median of mean of %d exponentials ~%.3f)\n', ...
                noise, nc, gammaincinv(0.5, nc) / nc);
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
            a.setTarget(2, 'az_deg', 18.8);                              % from the ownship heading
            tc.verifyEqual(a.result().cfg.tgt(2).az0_deg, 18.8, 'AbsTol', 1e-9);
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
            a.setTarget(1, 'swerling', 1);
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
            tc.verifyEqual(a.P.subarrayRatio, 4);                 % unchanged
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
            tc.verifyEqual(max(H.surf.ZData(:)), max(10*log10(r.P(:) / a.noiseFloor())), 'AbsTol', 1e-9);   % max pooling keeps the peak
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_map3d.png'));
            a.showFigures('waveform');
            tc.verifyFalse(a.Stale.waveform);
            a.snapshot(fullfile(root, 'out', 'doppler_pulse.png'));
            a.setParam('elemPattern', 'Isotropic');                    % N g_e checks below
            a.showFigures('antenna');
            tc.verifyFalse(a.Stale.antenna);
            ge = 10^(-4/10);                                          % default element gain -4 dB
            g = 10*log10(60 * ge);
            tc.verifyEqual(max(H.aTx.YData), g, 'AbsTol', 1e-6);      % N g_e at the beam centre
            a.snapshot(fullfile(root, 'out', 'doppler_antenna.png'));
            a.setParam('numElem', 40);                                % stale -> redrawn while shown
            tc.verifyEqual(max(H.aTx.YData), 10*log10(40 * ge), 'AbsTol', 1e-6);
            for t = {'geometry', 'element', 'uv', 'array'}, a.showTab(t{1}); end
            a.setParams(struct('plotDim', '2D', 'plotScale', 'linear'));          % cuts, linear gains
            tc.verifyEqual(max(H.arAzL.YData), 40 * ge, 'RelTol', 1e-6);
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

        function a10_sliderCallbacksAndUnfoldedMap(tc)
            a = tc.App;
            % drive the scene-time slider through its own callbacks (key t0_s is not a target key)
            s = a.Spec.t0_s;
            s.sl.ValueChangingFcn(s.sl, struct('Value', 2.0));
            tc.verifyEqual(a.P.t0_s, 2.0, 'AbsTol', 1e-12);
            s.sl.Value = 3.0;  s.sl.ValueChangedFcn(s.sl, []);
            tc.verifyEqual(a.P.t0_s, 3.0, 'AbsTol', 1e-12);
            s = a.Spec.t1_rcs_dbsm;
            s.sl.ValueChangingFcn(s.sl, struct('Value', 25));
            tc.verifyEqual(a.P.targets(1).rcs_dbsm, 25, 'AbsTol', 1e-12);
            % folded 3-D map: a faint plane at R_unamb
            a.setParam('plotDim', '3D');
            H = a.H;  w = a.result().cfg.wave;
            tc.verifyEqual(H.planes.Visible, matlab.lang.OnOffSwitchState.on);
            tc.verifyEqual(unique(H.planes.Vertices(:, 2)), w.Runamb_m / 1e3, 'AbsTol', 1e-9);
            tc.verifyLessThan(H.planes.FaceAlpha, 0.15);
            % unfolded map: tiled over the extents of interest, truth at the true range / rate
            s = a.Spec.rMax_m;
            s.ed.Value = 400;  s.ed.ValueChangedFcn(s.ed, []);
            tc.verifyEqual(a.P.mapFold, 'folded');                      % no automatic switch (2026-12-05)
            a.setParam('mapFold', 'unfolded');
            tc.verifyEqual(a.P.rMax_m, 400e3);
            u = a.result().cfg.sp.unf;
            tc.verifyEqual(u.nAmbR, ceil(400e3 / w.Runamb_m));
            tc.verifyEqual(H.map.YLim, [20*1.852 400], 'AbsTol', 1e-9);            % exactly the extents
            tc.verifyEqual(H.map.XLim, [-1029 343], 'AbsTol', 1e-9);
            t = a.result().truth;
            tc.verifyEqual(H.truMk(1).YData, t.R_c_m / 1e3, 'AbsTol', 1e-9);
            tc.verifyEqual(H.truMk(1).XData, t.Rdot_c_mps, 'AbsTol', 1e-9);
            tc.verifyEqual(H.measMk(1).Visible, matlab.lang.OnOffSwitchState.off);
            tc.verifyLessThanOrEqual(size(H.surf.ZData), [700 500]);
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_unfolded3d.png'));
            a.setParam('plotDim', '2D');
            tc.verifyEqual(H.planes.Visible, matlab.lang.OnOffSwitchState.off);
            a.snapshot(fullfile(root, 'out', 'doppler_unfolded2d.png'));
            ms = a.timeParamUpdates('t0_s', 0.2:0.2:1.0);
            fprintf('a10 unfolded %d x %d intervals, image %dx%d, %.0f ms per t0 step\n', u.nAmbR, u.nAmbD, size(H.img.CData), ms);
            a.setParam('mapFold', 'folded');
            tc.verifyEqual(H.map.YLim, [0 w.Runamb_m / 1e3], 'AbsTol', 1e-6);          % one unambiguous interval
        end

        function a11_topBarAndNoiseToggle(tc)
            a = tc.App;
            C = a.C;
            tc.verifyEqual(C.viewGroup.Title, 'Combine-over-channel');
            tc.verifyEqual({C.viewGroup.Children.Text}, {'Mean', 'Max'});
            tc.verifyEqual(flip({C.figGroup.Children.Text}), {'Scene', 'Array', 'Pulse', 'RDM', 'Math'});     % left to right
            tc.verifyLessThan(C.figGroup.Layout.Column, C.viewGroup.Layout.Column);
            tc.verifyEqual(C.noiseGroup.Title, 'White Gaussian');
            tc.verifyEqual(C.noiseGroup.SelectedObject.Text, 'Noise');
            tc.verifyTrue(isfield(a.Spec, 'pcOn') && isfield(a.Spec, 'dfOn'));   % now in Simulation
            pk = a.result().meas.peak_db;
            % No noise: every stage runs on the echoes alone
            b = findobj(C.noiseGroup.Children, 'Text', 'No noise');
            C.noiseGroup.SelectedObject = b;
            C.noiseGroup.SelectionChangedFcn(C.noiseGroup, struct('NewValue', b));
            tc.verifyFalse(a.P.noiseOn);
            r = a.result();
            tc.verifyLessThan(median(abs(r.X(:))), 1e-2);               % raw cube: echoes only (noise rms would be 1)
            tc.verifyGreaterThan(r.meas.peak_db, pk - 3);               % the target is still there
            tc.verifyGreaterThanOrEqual(a.H.map.CLim(1), r.meas.peak_db - 70);   % floor near the peak, not -300 dB
            tc.verifyEqual(a.H.map.YLim, [0 r.cfg.wave.Runamb_m / 1e3], 'AbsTol', 1e-6);
            tc.verifyEqual(C.newNoiseBtn.Enable, matlab.lang.OnOffSwitchState.off);
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_no_noise.png'));
            fprintf('a11 no noise: peak %.2f dB (with noise %.2f), map colour range %.0f..%.0f dB\n', ...
                r.meas.peak_db, pk, a.H.map.CLim);
            a.setParam('noiseOn', true);
            tc.verifyEqual(C.noiseGroup.SelectedObject.Text, 'Noise');
        end

        function a12_headingAndPatternOverlay(tc)
            a = tc.App;  H = a.H;
            % heading controls (ownship and each target), default = velocity direction
            tc.verifyTrue(all(isfield(a.Spec, {'ownHeading_deg', 'ownPitch_deg', 't1_heading_deg', 't1_pitch_deg'})));
            c = a.result().cfg;
            tc.verifyEqual(c.own.hdg0, c.own.vel0 / norm(c.own.vel0), 'AbsTol', 1e-12);
            tc.verifyEqual(c.tgt(1).hdg0, c.tgt(1).vel0 / norm(c.tgt(1).vel0), 'AbsTol', 1e-12);
            % crab the ownship 10 deg: the dashed (heading) arrow turns, the solid (velocity) does not
            a.setParam('ownHeading_deg', -80);
            hv = [H.hdg(1).UData, H.hdg(1).VData];  vv = [H.vel(1).UData, H.vel(1).VData];
            tc.verifyEqual(atan2d(hv(1), hv(2)), -80, 'AbsTol', 1e-9);
            tc.verifyEqual(atan2d(vv(1), vv(2)), -90, 'AbsTol', 1e-9);
            tc.verifyEqual(H.hdg(1).LineStyle, '--');
            a.alignVelocity(0);                                           % heading has priority
            c = a.result().cfg;
            tc.verifyEqual(c.own.vel0 / norm(c.own.vel0), c.own.hdg0, 'AbsTol', 1e-12);
            tc.verifyEqual(norm(c.own.vel0), 343, 'AbsTol', 1e-9);        % speed kept
            a.setTarget(1, 'heading_deg', 90);  a.alignVelocity(1);       % target heading East
            tc.verifyEqual([a.P.targets(1).vE_mps, a.P.targets(1).vN_mps], [500 0], 'AbsTol', 1e-9);
            % pattern overlay: on by default, very translucent; tip on the beam = 0 dB range
            a.setParam('targets', core.scene.makeTarget());  a.setParams(struct('ownHeading_deg', -90, 'ownVE_mps', -343, 'ownVN_mps', 0));
            c = a.result().cfg;
            tc.verifyEqual(H.pat.Visible, matlab.lang.OnOffSwitchState.on);
            tc.verifyLessThanOrEqual(H.pat.FaceAlpha, 0.1);
            Rt = a.result().sc.tgt(1).kin.R_m(1);
            Mb = core.doppler.cpiSnr(c, Rt, 20, 0, a.P.targets(1).rcs_dbsm);   % margin on the beam (dB)
            R0 = core.doppler.zeroDbRange(c, 20, 0, a.P.targets(1).rcs_dbsm);  % tip: 0 dB SNR range
            po = core.scene.propagate(c.own, c.sim.t0_s);
            d = sqrt((H.pat.XData*1e3 - po(1)).^2 + (H.pat.YData*1e3 - po(2)).^2 + (H.pat.ZData*1e3 - po(3)).^2);
            tc.verifyEqual(max(d(:)), R0, 'RelTol', 1e-6);                % the mainlobe tip
            tc.verifyGreaterThan(size(H.pat.ZData, 1), 2);                % a 3-D shell, not a cut
            tc.verifyEqual(H.pat.EdgeColor, 'none');
            tc.verifyGreaterThanOrEqual(diff(H.scene.XLim), 0.6 * R0 / 1e3);   % the scene box holds the shell
            a.setTarget(1, 'rcs_dbsm', a.P.targets(1).rcs_dbsm - Mb);   % exactly 0 dB margin: tip on the target
            d = sqrt((H.pat.XData*1e3 - po(1)).^2 + (H.pat.YData*1e3 - po(2)).^2 + (H.pat.ZData*1e3 - po(3)).^2);
            tc.verifyEqual(max(d(:)), Rt, 'RelTol', 1e-6);
            a.setTarget(1, 'rcs_dbsm', 22);
            a.setParam('patAlpha', 0.2);
            tc.verifyEqual(H.pat.FaceAlpha, 0.2);
            tc.verifyEqual(a.C.patAlpha.Value, 0.2);
            root = fileparts(fileparts(mfilename('fullpath')));
            a.snapshot(fullfile(root, 'out', 'doppler_pattern_overlay.png'));
            a.setParam('patAlpha', 0.06);
            a.setParam('patOverlay', 'off');
            tc.verifyEqual(H.pat.Visible, matlab.lang.OnOffSwitchState.off);
            fprintf('a12 crab 10 deg drawn; beam margin %+.1f dB -> tip at the 0 dB range %.1f km (target at %.1f km)\n', ...
                Mb, R0/1e3, Rt/1e3);
            a.setParam('patOverlay', 'on');
        end

        function a13_nmiDragAndTargetButtons(tc)
            a = tc.App;
            a.setParam('distUnit', 'nmi');
            s = a.Spec.t1_range_m;
            tc.verifyEqual(s.step, 0.05);                                % round step in nmi (not 0.0539957)
            tc.verifyEqual(s.lim, [0.1 215.95], 'AbsTol', 1e-9);
            tc.verifyEqual(a.Spec.t1_posE_m.step, 0.05);  tc.verifyEqual(a.Spec.ownE_m.step, 0.05);
            s.sl.Value = 65;                                             % the thumb, as the UI holds it
            s.sl.ValueChangingFcn(s.sl, struct('Value', 70));            % drag event
            tc.verifyEqual(a.P.targets(1).range_m / 1852, 70, 'AbsTol', 0.06);
            tc.verifyEqual(s.sl.Value, 65);                              % not moved by the app mid-drag
            s.sl.Value = 70;  s.sl.ValueChangedFcn(s.sl, []);            % release
            tc.verifyEqual(s.sl.Value, 70, 'AbsTol', 0.06);
            tc.verifyEqual(s.ed.Value, a.P.targets(1).range_m / 1852, 'AbsTol', 1e-9);
            a.setParam('distUnit', 'km');
            % Align (left) and Remove (right) at the top of the target panel, above the range slider
            g = a.TgtSub(1).grid;
            b = findobj(g, 'Type', 'uibutton');
            al = b(strcmp({b.Text}, 'Align velocity to heading'));  rm = b(strcmp({b.Text}, 'Remove target 1'));
            tc.verifyEqual(al.Parent, rm.Parent);
            tc.verifyEqual([al.Layout.Column, rm.Layout.Column], [1 2]);
            tc.verifyLessThan(al.Parent.Layout.Row, a.Spec.t1_range_m.lbl.Layout.Row);
        end

        function a14_unfoldedCutsAndCpiView(tc)
            a = tc.App;  H = a.H;
            c = a.result().cfg;  w = c.wave;  u = c.sp.unf;  t = a.result().truth(1);
            % folded cuts: exactly one unambiguous interval
            tc.verifyEqual(H.rc.XLim, [0 w.Runamb_m/1e3], 'AbsTol', 1e-9);
            tc.verifyEqual(H.dc.XLim, [-1 1] * c.sp.rdotAmb_mps / 2, 'AbsTol', 1e-9);
            % unfolded: the response repeated over the extents, edges dashed, folds labelled
            a.setParam('cutFold', 'unfolded');
            tc.verifyEqual(a.C.rcFold.SelectedObject.Text, 'Unfolded');
            tc.verifyEqual(a.C.dcFold.SelectedObject.Text, 'Unfolded');
            tc.verifyEqual(H.rc.XLim, [a.P.rMin_m a.P.rMax_m]/1e3, 'AbsTol', 1e-9);
            tc.verifyEqual(H.dc.XLim, [a.P.rdotMin_mps a.P.rdotMax_mps], 'AbsTol', 1e-9);
            tc.verifyEqual(numel(H.rcLine.XData), numel(u.range_m));
            e = H.rcB.XData(~isnan(H.rcB.XData));
            tc.verifyEqual(unique(e), u.bR_m/1e3, 'AbsTol', 1e-9);
            tc.verifyEqual(nnz(strcmp({H.rcK.Visible}, 'on')), u.nAmbR);
            tc.verifyEqual(nnz(strcmp({H.dcK.Visible}, 'on')), u.nAmbD);
            tc.verifyEqual(H.rcTru.XData(1), t.R_c_m/1e3, 'AbsTol', 1e-9);       % true, not folded
            tc.verifyEqual(H.dcTru.XData(1), t.Rdot_c_mps, 'AbsTol', 1e-9);
            % a higher PRF: more range folds and fewer Doppler folds, same extents
            nR = u.nAmbR;  nD = u.nAmbD;
            a.setParam('prf_hz', 2000);
            u2 = a.result().cfg.sp.unf;
            tc.verifyGreaterThan(u2.nAmbR, nR);  tc.verifyLessThan(u2.nAmbD, nD);
            tc.verifyEqual(H.rc.XLim, [a.P.rMin_m a.P.rMax_m]/1e3, 'AbsTol', 1e-9);
            root = fileparts(fileparts(mfilename('fullpath')));
            a.showTab('range');  a.snapshot(fullfile(root, 'out', 'doppler_cut_range_unfolded.png'));
            a.showTab('doppler');  a.snapshot(fullfile(root, 'out', 'doppler_cut_doppler_unfolded.png'));
            fprintf('a14 PRF %.0f -> 2000 Hz: range folds %d -> %d, Doppler folds %d -> %d over the extents\n', ...
                w.prf_hz, nR, u2.nAmbR, nD, u2.nAmbD);
            a.setParams(struct('prf_hz', w.prf_hz, 'cutFold', 'folded'));
            % single-CPI view: pulse train and slow time
            a.showFigures('waveform');  H.pulseTabs.SelectedTab = H.tabCpi;
            c = a.result().cfg;  w = c.wave;  t = a.result().truth(1);
            tc.verifyEqual(numel(H.cRe.XData), w.N * w.N_PRI);
            tc.verifyEqual(H.cAx(1).XLim(2), w.N * w.pri_s * 1e3, 'RelTol', 1e-9);
            tc.verifyEqual(H.sMk.YData(:), cos(-4*pi * t.R_m(:) / w.lambda_m), 'AbsTol', 1e-12);
            f = interp1(H.sFold.XData, H.sFold.YData, H.sMk.XData);   % the folded sinusoid runs through the samples
            tc.verifyLessThan(max(abs(f - H.sMk.YData)), 0.2);
            a.snapshot(fullfile(root, 'out', 'doppler_cpi_view.png'));
            H.pulseTabs.SelectedTab = H.pulseTabs.Children(1);
            a.showFigures('scene');
        end

        function a15_perTargetSwerlingAndFixedFigures(tc)
            a = tc.App;
            % Swerling model and RCS draw per target
            tc.verifyFalse(isfield(a.Spec, 'swerling'));
            tc.verifyTrue(isfield(a.Spec, 't1_swerling'));
            a.addTarget();
            a.setTarget(2, 'swerling', 1);
            tr = a.result().truth;
            tc.verifyEqual(tr(1).swFactor, 1);                         % target 1 stays Swerling 0
            tc.verifyNotEqual(tr(2).swFactor, 1);
            tc.verifyEqual(a.Spec.t2_swerling.sl.Value, 1);
            f2 = tr(2).swFactor;
            a.randomizeRcs(2);
            tr = a.result().truth;
            tc.verifyNotEqual(tr(2).swFactor, f2);
            tc.verifyEqual(tr(1).swFactor, 1);
            a.setTarget(1, 'swerling', 3);  a.randomizeRcs(1);
            tc.verifyEqual(a.result().truth(2).swFactor, tr(2).swFactor);   % target 2's draw unchanged
            % New noise at the bottom of Simulation
            b = a.C.newNoiseBtn;
            tc.verifyGreaterThan(b.Parent.Layout.Row, a.Spec.fastTimeDop.sl.Layout.Row);
            % opening a section no longer switches the main figures
            a.showFigures('scene');
            s = a.Sec(strcmp({a.Sec.title}, 'Antenna'));
            s.btn.ButtonPushedFcn(s.btn, []);
            tc.verifyEqual(a.ActiveView, 'scene');
            s = a.Sec(strcmp({a.Sec.title}, 'Waveform'));
            s.btn.ButtonPushedFcn(s.btn, []);
            tc.verifyEqual(a.ActiveView, 'scene');
            a.setParam('rMax_m', 250e3);                                 % extents: no view or map switch
            tc.verifyEqual(a.ActiveView, 'scene');
            tc.verifyEqual(a.P.mapFold, 'folded');
            fprintf('a15 Swerling factors: target 1 (model 3) %.3f, target 2 (model 1) %.3f\n', ...
                a.result().truth(1).swFactor, a.result().truth(2).swFactor);
        end

        function a16_defaultsTipsLabelsAndNoiseFloor(tc)
            b = RadarAppExplorer('Visible', 'off');
            tc.addTeardown(@() b.close());
            tc.verifyEqual(b.P.distUnit, 'nmi');                         % default unit
            tc.verifyEqual(b.P.chanView, 'mean');                        % default: mean over channels
            tc.verifyEmpty(findall(b.Figure, 'Type', 'uibutton', 'Text', 'Reset all'));
            tc.verifyEmpty(findall(b.Figure, 'Type', 'uibutton', 'Text', 'Rescale plots'));
            b.showFigures('rdm');                                        % the map has its own view
            tc.verifyEqual(b.L.views.rdm.Visible, matlab.lang.OnOffSwitchState.on);
            tc.verifyEqual(b.L.views.scene.Visible, matlab.lang.OnOffSwitchState.off);
            b.showFigures('scene');
            b.setParams(struct('chanView', 'max', 'clutterOn', false, 'bfOn', false));   % App 4's check: max over channels
            tc.verifyEqual(b.C.distGroup.SelectedObject.Text, 'nmi');
            tc.verifyEqual(b.Spec.duty.lbl.Text, 'Duty cycle (%): pulse width T = duty × PRI');
            tc.verifyEqual(b.Spec.failPct.lbl.Text, 'Failed elements (%)');
            % data tips on the scenario markers
            rows = b.H.mk(2).DataTipTemplate.DataTipRows;
            lab = {rows.Label};
            tc.verifyTrue(any(strcmp(lab, 'Range (nmi)')));
            tc.verifyTrue(any(strcmp(lab, 'Range rate (m/s, + opening)')));
            tc.verifyTrue(any(contains(lab, 'SNR')));
            k = b.result().sc.tgt(1).kin;
            tc.verifyEqual(rows(strcmp(lab, 'Range (nmi)')).Value, k.R_m(1) / 1852, 'AbsTol', 1e-9);
            tc.verifyTrue(any(strcmp({b.H.mk(1).DataTipTemplate.DataTipRows.Label}, 'Speed (m/s)')));
            % noise floor at 0 dB in the map and the cuts (max over channels: raw median ~ +4.9 dB)
            r = b.result();  w = r.cfg.wave;
            rows = (1:w.N_PRI).' > w.N_T;
            raw = 10*log10(median(r.P(rows, :), 'all'));
            nf = 10*log10(median(10.^(b.H.rcLine.YData(rows) / 10)));
            tc.verifyEqual(nf, 0, 'AbsTol', 1.5);                        % one range cut: median near 0 dB
            Z = b.H.surf.ZData;
            tc.verifyLessThan(abs(median(Z(:))), 3);                      % map (3-D, max-pooled) near 0 dB too
            b.setParam('noiseOn', false);                                % no noise: the median it would have
            tc.verifyEqual(b.noiseFloor(), -log(1 - 0.5^(1/r.cfg.ant.numChan)), 'RelTol', 1e-12);
            fprintf('a16 raw noise median %+.2f dB (max over %d channels; theory %+.2f dB) -> range-cut median %+.2f dB\n', ...
                raw, r.cfg.ant.numChan, 10*log10(-log(1 - 0.5^(1/r.cfg.ant.numChan))), nf);
        end

        function a17_beamTabAndMathView(tc)
            a = tc.App;  H = a.H;
            tc.verifyEqual({H.antTabs.Children.Title}, {'1. Array geometry', '2. Element pattern', ...
                '3. Sine space (u-v)', '4. Array pattern', '5. Beam response'});
            a.showFigures('antenna');  a.showTab('beam');
            tc.verifyEqual(H.antTabs.SelectedTab, H.tabBeam);
            tc.verifyGreaterThan(numel(H.aTx.XData), 100);               % gains along azimuth drawn
            a.showFigures('math');
            tc.verifyEqual(a.ActiveView, 'math');
            t1 = {H.math{1}.Text};  t2 = {H.math{2}.Text};
            w = a.result().cfg.wave;
            tc.verifyTrue(any(contains(t1, sprintf('%.1f', w.Runamb_m/1e3))));   % R_unamb with its value
            tc.verifyTrue(any(contains(t2, sprintf('%.2f', a.result().meas.expected_db))));   % SNR budget
            tc.verifyEqual(H.math{1}(2).Interpreter, 'latex');
            a.setParam('prf_hz', 1000);                                  % live: the math follows the PRF
            tc.verifyTrue(any(contains({H.math{1}.Text}, sprintf('%.1f', a.result().cfg.wave.Runamb_m/1e3))));
            root = fileparts(fileparts(mfilename('fullpath')));
            a.setParams(struct('prf_hz', w.prf_hz, 'distUnit', 'nmi'));
            a.snapshot(fullfile(root, 'out', 'doppler_math.png'));
            a.showFigures('scene');
        end
            % ---------------- Radar App Explorer: clutter and beamforming (M3, 2026-12-07)
        function r01_defaultJdlMapAndAngleCut(tc)
            a = tc.App;  a.setParams(struct('clutterOn', true, 'bfOn', true, 'bfMethod', 'jdl'));
            r = a.result();  m = r.meas;  bf = r.cfg.bf;
            [~, b0] = min(abs(bf.beamAz_deg - r.truth.az_c_deg));
            a.showTab('angle');  g = a.angleCut();
            [~, i] = max(g.scan);
            fprintf('\nr01 JDL beam %d (%.2f deg): peak %.2f dB (exp %.2f); angle-cut max at %.2f deg (truth %.2f), map cell %.2f dB = cut %.2f dB\n', ...
                r.beam, bf.beamAz_deg(r.beam), m.peak_db, m.expected_db, g.az(i), r.truth.az_c_deg, ...
                10*log10(r.P(g.row, g.col)), 10*log10(g.atBeams(g.beam)));
            tc.verifyEqual(r.beam, b0);
            tc.verifyEqual(m.peak_db, m.expected_db, 'AbsTol', 2);
            tc.verifyEqual(g.az(i), r.truth.az_c_deg, 'AbsTol', 0.5);
            tc.verifyEqual(g.atBeams(g.beam), r.P(g.row, g.col), 'RelTol', 1e-9);
            tc.verifyEqual(numel(g.az), 600);
            a.setParam('angSpan', 'full');  g = a.angleCut();
            tc.verifyEqual(numel(g.az), numel(-89:0.1:89));
        end

        function r02_methodsShareTheInputAndAreCached(tc)
            a = tc.App;  a.setParams(struct('clutterOn', true, 'bfOn', true, 'bfMethod', 'conventional'));
            Z = a.result().Z;  ms = zeros(1, 4);  pk = ms;
            names = {'mvdr', 'multibin', 'jdl', 'conventional'};
            for k = 1:4
                a.setParam('bfMethod', names{k});
                tc.verifyEqual(a.result().Z, Z);                    % same Doppler-filtered cube
                pk(k) = a.result().meas.peak_db;
            end
            for k = 1:4                                             % second pass: all cached
                a.setParam('bfMethod', names{k});  ms(k) = a.Timing.bf;
            end
            o = core.beam.process(a.result().cfg.bf, Z);            % the map is the core's output
            fprintf('\nr02 peaks MVDR %.2f, multi-bin %.2f, JDL %.2f, conventional %.2f dB; BF ms when cached %s\n', pk, mat2str(round(ms)));
            tc.verifyEqual(a.result().P, o.P(:, :, a.result().beam), 'RelTol', 1e-12);
            tc.verifyLessThan(ms, 1);
        end

        function r03_clutterIsCachedByItsInputs(tc)
            a = tc.App;  a.setParams(struct('clutterOn', true, 'bfOn', true, 'bfMethod', 'conventional'));
            C = a.result().C;
            a.setParam('t0_s', 3);  t1 = a.Timing.clutter;
            a.setTarget(1, 'range_m', 130e3);  t2 = a.Timing.clutter;
            a.setParam('ownVE_mps', -300);  t3 = a.Timing.clutter;
            fprintf('\nr03 clutter ms: t0 change %.0f, target edit %.0f, ownship speed %.0f\n', t1, t2, t3);
            tc.verifyEqual([t1 t2], [0 0]);
            tc.verifyGreaterThan(t3, 100);
            tc.verifyNotEqual(a.result().C, C);
            a.setParam('clutterOn', false);
            tc.verifyEqual(nnz(a.result().C), 0);
        end

        function r04_heavyDragsWaitForRelease(tc)
            a = tc.App;  a.setParams(struct('bfOn', true, 'bfMethod', 'jdl'));
            s = a.Spec.t0_s;
            s.sl.ValueChangingFcn(s.sl, struct('Value', 3));        % dragging: STAP waits
            tc.verifyEqual(a.P.t0_s, 0);
            tc.verifySubstring(a.C.status.Text, 'Release');
            s.sl.Value = 3;  s.sl.ValueChangedFcn(s.sl, []);        % release
            tc.verifyEqual(a.P.t0_s, 3);
            a.setParam('bfMethod', 'conventional');                 % cheap: follows the drag
            s.sl.ValueChangingFcn(s.sl, struct('Value', 4));
            tc.verifyEqual(a.P.t0_s, 4);
        end

        function r05_switchesAndFallbacks(tc)
            a = tc.App;  a.setParams(struct('bfOn', true, 'bfMethod', 'multibin'));
            tc.verifyEqual(a.BfSub.mb.btn.Visible, matlab.lang.OnOffSwitchState('on'));
            tc.verifyEqual(a.BfSub.jdl.btn.Visible, matlab.lang.OnOffSwitchState('off'));
            tc.verifyEqual(a.BfSub.fixed.btn.Visible, matlab.lang.OnOffSwitchState('off'));
            a.setParam('bfStat', 'ACE');  P = a.result().P;
            tc.verifyLessThanOrEqual(max(P(:)), 1 + 1e-12);
            a.setParam('dfOn', false);                              % STAP needs Doppler bins
            c = a.result().cfg;
            tc.verifyEqual(c.bf.method, 'conventional');
            tc.verifySubstring(a.H.map.Title.String{2}, 'STAP needs Doppler filtering');
            a.setParams(struct('dfOn', true, 'bfOn', false));
            tc.verifySize(a.result().P, size(a.result().Z, [1 2]));
            tc.verifyTrue(all([a.C.viewGroup.Children.Enable] == 'on'));
            a.showTab('angle');
            tc.verifySubstring(a.H.acTxt.Text, 'Beamforming is off');
        end

        function r06_updateTimesAndSnapshot(tc)
            a = tc.App;  a.setParams(struct('clutterOn', true, 'bfOn', true, 'bfMethod', 'conventional'));
            a.showFigures('rdm');  a.showTab('angle');
            ms = a.timeParamUpdates('t0_s', [1 2 3]);
            a.setParam('bfMethod', 'jdl');
            msJ = a.timeParamUpdates('t0_s', [4 5]);
            fprintf('\nr06 ms per t0 update with clutter (cached): conventional %.0f, JDL %.0f\n', ms, msJ);
            f = fullfile(tempdir, 'r06.png');  a.snapshot(f);
            tc.verifyTrue(isfile(f));
        end
    end
end
