classdef SceneCoreTest < matlab.unittest.TestCase
    %SCENECORETEST Motion model, range equation, Swerling draws and IQ datacube (+core/+scene).
    %   Numbers are printed so a run doubles as a report.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function p = radial(R0, v, a, varargin)
            % Ownship stationary at the origin, nose North, beam at 0 deg; one target straight
            % ahead moving along the line of sight: R(t) = R0 + v t + a t^2/2 exactly.
            p = core.doppler.defaultParams();
            p.ownVE_mps = 0;  p.ownHeading_deg = 0;  p.beamAz_deg = 0;
            p.noiseOn = false;  p.eclipseOn = false;
            p.targets = core.scene.makeTarget('range_m', R0, 'az_deg', 0, 'vE_mps', 0, 'vN_mps', v, ...
                'aE_mps2', 0, 'aN_mps2', a);
            for k = 1:2:numel(varargin), p.(varargin{k}) = varargin{k+1}; end
        end
    end

    methods (Test)
        function t01_narwalPlacement(tc)
            % 60 nmi at 20 deg right of a west-flying nose reproduces narwal_acc Target 1
            cfg = core.doppler.config(core.doppler.defaultParams());
            ref = [-104418.644, 38005.278, 10000];
            fprintf('\nt01 target pos0 = %s m (narwal_acc %s), az0 = %.6f deg\n', ...
                mat2str(cfg.tgt(1).pos0, 9), mat2str(ref, 9), cfg.tgt(1).az0_deg);
            tc.verifyEqual(cfg.tgt(1).pos0, ref, 'AbsTol', 0.01);
            k = core.scene.losKinematics(cfg, cfg.tgt(1), 0);
            tc.verifyEqual(k.az_deg, 20, 'AbsTol', 1e-9);
            tc.verifyEqual(k.R_m, 111120, 'AbsTol', 1e-6);
        end

        function t02_defaultKinematicsByHand(tc)
            % Relative velocity (643, -400, 0) m/s, LOS (-0.9397, 0.3420, 0):
            % Rdot = 643(-0.9397) - 400(0.3420) = -741.0 m/s; no acceleration (Blaine 2026-11-29), so
            % Rddot = (|v|^2 - Rdot^2)/R = 0.22 m/s^2 (the line of sight turning)
            cfg = core.doppler.config(core.doppler.defaultParams());
            k = core.scene.losKinematics(cfg, cfg.tgt(1), 0);
            u = [-sind(70), cosd(70), 0];  vrel = [643, -400, 0];
            rdot = dot(vrel, u);
            rdd = (dot(vrel, vrel) - rdot^2 + dot(cfg.tgt(1).acc0, u) * 111120) / 111120;
            fprintf('t02 Rdot %.3f m/s (hand %.3f), Rddot %.3f m/s^2 (hand %.3f), fd %.1f Hz\n', ...
                k.Rdot_mps, rdot, k.Rddot_mps2, rdd, k.fd_hz);
            tc.verifyEqual(k.Rdot_mps, rdot, 'AbsTol', 1e-9);
            tc.verifyEqual(k.Rddot_mps2, rdd, 'AbsTol', 1e-9);
            tc.verifyEqual(k.fd_hz, -2 * rdot / cfg.wave.lambda_m, 'AbsTol', 1e-9);
        end

        function t03_derivativesMatchFiniteDifferences(tc)
            p = core.doppler.defaultParams();  p.ownAE_mps2 = 3;  p.ownAU_mps2 = -1;
            cfg = core.doppler.config(p);
            h = 1e-3;  t = 5 + [-h; 0; h];
            k = core.scene.losKinematics(cfg, cfg.tgt(1), t);
            dR  = (k.R_m(3) - k.R_m(1)) / (2*h);
            ddR = (k.R_m(3) - 2*k.R_m(2) + k.R_m(1)) / h^2;
            fprintf('t03 Rdot %.6f vs FD %.6f; Rddot %.5f vs FD %.5f (ownship accelerating, nose turning)\n', ...
                k.Rdot_mps(2), dR, k.Rddot_mps2(2), ddR);
            tc.verifyEqual(k.Rdot_mps(2), dR, 'AbsTol', 1e-5);
            tc.verifyEqual(k.Rddot_mps2(2), ddR, 'AbsTol', 1e-2);
        end

        function t04_sceneTimeStartsTheCpi(tc)
            % Inputs are the t = 0 state; the slider time t0 propagates them and the CPI starts there
            p = core.doppler.defaultParams();  p.t0_s = 2;  p.ownAN_mps2 = 4;
            cfg = core.doppler.config(p);
            sc = core.scene.trajectory(cfg);
            own2 = cfg.own.pos0 + 2*cfg.own.vel0 + 0.5*4*cfg.own.acc0;
            tg2  = cfg.tgt(1).pos0 + 2*cfg.tgt(1).vel0 + 0.5*4*cfg.tgt(1).acc0;
            tc.verifyEqual(sc.t_s(1), 2);
            tc.verifyEqual(sc.own.pos_m(1,:), own2, 'AbsTol', 1e-9);
            tc.verifyEqual(sc.tgt(1).kin.posTgt_m(1,:), tg2, 'AbsTol', 1e-9);
            tc.verifyEqual(sc.tc_s, 2 + (cfg.wave.N-1)/2 * cfg.wave.pri_s, 'AbsTol', 1e-12);
            p.t0_s = 0;  cfg0 = core.doppler.config(p);
            k0 = core.scene.losKinematics(cfg0, cfg0.tgt(1), 2);
            tc.verifyEqual(sc.tgt(1).kin.R_m(1), k0.R_m, 'AbsTol', 1e-9);
            fprintf('t04 t0 = 2 s: R %.1f m, Rdot %.2f m/s at the first pulse\n', k0.R_m, k0.Rdot_mps);
        end

        function t05_radialMotionIsExact(tc)
            p = SceneCoreTest.radial(50e3, -200, 30);
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);  k = sc.tgt(1).kin;
            t = sc.t_s;
            tc.verifyEqual(k.R_m, 50e3 - 200*t + 15*t.^2, 'AbsTol', 1e-6);
            tc.verifyEqual(k.Rdot_mps, -200 + 30*t, 'AbsTol', 1e-9);
            tc.verifyEqual(k.az_deg, zeros(size(t)), 'AbsTol', 1e-12);
            tc.verifyEqual(k.Rddot_mps2, 30*ones(size(t)), 'AbsTol', 1e-9);
        end

        function t06_targetAnglesFromTheHeading(tc)
            % Target azimuth is measured from the ownship heading, not the beam (Blaine 2026-12-01):
            % moving the beam leaves the targets where they are.
            p = core.doppler.defaultParams();
            p.targets = [core.scene.makeTarget(), core.scene.makeTarget('range_m', 9e4), ...
                core.scene.makeTarget('range_m', 8e4, 'az_deg', 18.8)];
            cfg = core.doppler.config(p);
            az = arrayfun(@(t) core.scene.losKinematics(cfg, t, 0).az_deg, cfg.tgt);
            fprintf('t06 azimuths at t = 0: %s deg (beam %g)\n', mat2str(az.', 8), p.beamAz_deg);
            tc.verifyEqual(az.', [20 20 18.8], 'AbsTol', 1e-9);
            p.beamAz_deg = -30;  cfg2 = core.doppler.config(p);
            tc.verifyEqual(vertcat(cfg2.tgt.pos0), vertcat(cfg.tgt.pos0), 'AbsTol', 1e-9);
        end

        function t07_rangeEquationByHand(tc)
            % Default look on the beam centre at 111.12 km, written out in dB: 60 elements x 200 W,
            % element gain -4 dB with a cosine roll-off (power cos^3, m = 1.5) at the 20 deg beam,
            % fc 520 MHz, 4:1 subarrays (Blaine 2026-11-29 defaults)
            cfg = core.doppler.config(core.doppler.defaultParams());
            sc = core.scene.trajectory(cfg);
            [~, gen] = core.scene.dataCube(cfg, sc);
            lam = 299792458 / 520e6;  T = 183 / 1e6;  M = cfg.ant.M;  ge = 10^(-4/10);  E2 = cosd(20)^3;
            db = @(x) 10*log10(x);
            snr = db(60*200) + db(60*ge*E2) + db(M*ge*E2) + db(lam^2) + cfg.tgt(1).rcs_dbsm + db(T) ...
                - db((4*pi)^3) - db(1.380649e-23*290) - 5 - 5 - 2*0.0015*111.12 - 4*db(111120);
            fprintf('t07 SNR per channel (%d channels, RCS %g dBsm) %.3f dB (hand %.3f); full array %.3f dB\n', ...
                cfg.ant.numChan, cfg.tgt(1).rcs_dbsm, gen.snrCh0_db(1), snr, snr + db(cfg.ant.numChan));
            tc.verifyEqual(gen.snrCh0_db(1), snr, 'AbsTol', 1e-9);
        end

        function t08_swerlingMeansAndOneDrawPerCpi(tc)
            rs = RandStream('mrg32k3a', 'Seed', 7);
            for model = 0:4
                F = arrayfun(@(~) core.scene.swerling(model, rs), 1:1e5);
                fprintf('t08 Swerling %d: mean %.4f, var %.4f\n', model, mean(F), var(F));
                tc.verifyEqual(mean(F), 1, 'AbsTol', 0.015);
                if model == 0, tc.verifyEqual(var(F), 0); else, tc.verifyEqual(var(F), 1, 'AbsTol', 0.05); end
            end
            p = core.doppler.defaultParams();  p.targets(1).swerling = 2;
            cfg = core.doppler.config(p);
            [~, gen] = core.scene.dataCube(cfg, core.scene.trajectory(cfg));
            d = gen.snrCh_db - gen.snrCh0_db;
            tc.verifyEqual(max(d) - min(d), 0, 'AbsTol', 1e-12);    % same factor on every pulse
        end

        function t09_noiseIsUnitPower(tc)
            p = core.doppler.defaultParams();  p.targets = [];  p.eclipseOn = false;
            cfg = core.doppler.config(p);
            X = core.scene.dataCube(cfg, core.scene.trajectory(cfg));
            v = mean(abs(X(:)).^2);
            fprintf('t09 noise power per sample %.4f (%d samples)\n', v, numel(X));
            tc.verifyEqual(v, 1, 'AbsTol', 0.01);
            tc.verifyEqual(mean(X(:)), 0, 'AbsTol', 3e-3);
        end

        function t10_eclipseBlanksTransmitSamples(tc)
            p = core.doppler.defaultParams();
            cfg = core.doppler.config(p);
            X = core.scene.dataCube(cfg, core.scene.trajectory(cfg));
            tc.verifyEqual(nnz(X(1:cfg.wave.N_T, :, :)), 0);
            % Target at 10 km, inside c T/2 = 27.4 km: the echo starts at sample d = 2R/c fs and
            % the first N_T - d of its N_T samples fall in the blank
            p = SceneCoreTest.radial(10e3, 0, 0, 'modulation', 'Rect', 'pcTaperPlacement', 'rx');   % unit-amplitude pulse
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);
            [X0, gen] = core.scene.dataCube(cfg, sc);
            p.eclipseOn = true;  cfg = core.doppler.config(p);
            X = core.scene.dataCube(cfg, sc);
            tr = core.scene.truth(cfg, sc, gen);
            NT = cfg.wave.N_T;  d = round(gen.delay_samp(1));
            kept = sum(abs(X(:)).^2) / sum(abs(X0(:)).^2);
            fprintf('t10 blank c T/2 = %.1f km; target at 10 km (d = %d of N_T = %d): eclFrac %.3f, energy kept %.3f\n', ...
                cfg.wave.blank_m/1e3, d, NT, tr.eclFrac, kept);
            tc.verifyEqual(tr.eclFrac, (NT - d)/NT, 'AbsTol', 1e-12);
            tc.verifyEqual(kept, 1 - tr.eclFrac, 'AbsTol', 0.01);
        end

        function t11_slowTimePhaseIsMinus4PiRoverLambda(tc)
            % Accelerating target: the pulse-to-pulse phase follows -4 pi R_n / lambda exactly.
            % ref GenerateDataCube used 2 pi n f_d(n) / PRF, which sweeps twice as fast.
            p = SceneCoreTest.radial(50e3, -200, 50, 'modulation', 'LFM');
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);
            [X, gen] = core.scene.dataCube(cfg, sc);
            k = sc.tgt(1).kin;  lam = cfg.wave.lambda_m;  NT = cfg.wave.N_T;
            mc = round(gen.delay_samp(1)) + (NT-1)/2 + 1;               % pulse-centre sample (f_inst = 0)
            x = squeeze(X(mc, :, 1)).';
            model = -4*pi*k.R_m / lam;
            dphi = angle(x .* exp(-1j*model));  dphi = angle(exp(1j*(dphi - dphi(1))));
            n = (0:cfg.wave.N-1).';
            refModel = 2*pi * n .* k.fd_hz / cfg.wave.prf_hz;
            dref = unwrap(angle(exp(1j*(refModel - (model - model(1))))));
            fprintf('t11 phase vs -4piR/lambda: max |residual| %.2e rad; ref formula drifts %.1f rad\n', ...
                max(abs(dphi)), max(abs(dref - dref(1))));
            tc.verifyLessThan(max(abs(dphi)), 1e-2);     % residual = the echo's 0.26-sample walk
        end

        function t12_fractionalDelayMatchesTheAnalyticPulse(tc)
            % Frequency-domain delay of an LFM by d = 1000.37 samples vs the LFM evaluated at
            % (m - d) dt (interior of the pulse; osf = 8 keeps the pulse band-limited)
            p = SceneCoreTest.radial(1000, 0, 0, 'modulation', 'LFM', 'osf', 8, 'cpi_s', 0.01, 'pcTaperPlacement', 'rx');
            [~, g] = core.doppler.validateParams(p);
            d = 1000.37;
            p.targets.range_m = 299792458 * d * g.dt_s / 2;
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);
            [X, gen] = core.scene.dataCube(cfg, sc);
            w = cfg.wave;  B = w.bw_hz;  T = w.T_s;
            m = (0:w.N_PRI-1).';  tt = (m - d) * w.dt_s;
            s = exp(1j*2*pi*(-B/2*tt + B/(2*T)*tt.^2));
            in = tt > 0.05*T & tt < 0.95*T;
            x = X(:, 1, 1) / gen.amp(1);
            c0 = sum(x(in) .* conj(s(in)));  x = x * abs(c0) / c0;      % remove the constant phase
            err = max(abs(x(in) - s(in)));
            fprintf('t12 delay %.2f samples: max |error| inside the pulse %.2e (unit amplitude)\n', d, err);
            tc.verifyLessThan(err, 2e-2);
        end

        function t13_channelPhasesFollowTheAngle(tc)
            p = SceneCoreTest.radial(50e3, 0, 0, 'modulation', 'LFM');
            p.targets.az_deg = 2;
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);
            [X, gen] = core.scene.dataCube(cfg, sc);
            mc = round(gen.delay_samp(1)) + 90;
            x = squeeze(X(mc, 1, :));
            u = sind(2);  y = cfg.ant.yChan_m;
            pred = exp(1j*2*pi*(y - y(1)) * u / cfg.wave.lambda_m);
            tc.verifyEqual(x / x(1), pred, 'AbsTol', 1e-9);
            p.targets.az_deg = 0;
            cfg = core.doppler.config(p);
            X = core.scene.dataCube(cfg, core.scene.trajectory(cfg));
            x = squeeze(X(mc, 1, :));
            tc.verifyEqual(x / x(1), ones(size(x)), 'AbsTol', 1e-9);
            fprintf('t13 channel phase step at +2 deg: %.3f rad per %.3f m\n', ...
                2*pi*diff(y(1:2))*u/cfg.wave.lambda_m, diff(y(1:2)));
        end

        function t14_badParametersAreRejected(tc)
            p = core.doppler.defaultParams();
            q = p;  q.subarrayRatio = 11;  tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.t0_s = 31;     tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets = repmat(core.scene.makeTarget(), 9, 1);
            tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets.speed = 3;  tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.cpi_s = 0.005; q.prf_hz = 200;  tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets = [];  cfg = core.doppler.config(q);
            tc.verifyEmpty(cfg.tgt);
        end
        function t15_subarrayRatioAndFailedElements(tc)
            % 61 elements at 3:1 -> 21 channels, the last holds 1 element; channel gain g_e M_c
            p = SceneCoreTest.radial(50e3, 0, 0, 'numElem', 61, 'subarrayRatio', 3);
            cfg = core.doppler.config(p);
            [~, ~, ~, ~, S, E2] = core.scene.arrayGains(cfg, 0, 0);
            Gc = cfg.ant.ge * E2 * abs(S).^2 ./ cfg.ant.Malive.';
            fprintf('t15 %d elements at %d:1 -> %d channels, last has %d; channel gains %.2f ... %.2f\n', ...
                cfg.ant.numElem, cfg.ant.M, cfg.ant.numChan, cfg.ant.Mfull(end), Gc(1), Gc(end));
            tc.verifyEqual(cfg.ant.numChan, 21);
            tc.verifyEqual(cfg.ant.Mfull(end), 1);
            tc.verifyEqual(Gc, cfg.ant.ge * cfg.ant.Mfull.', 'RelTol', 1e-12);
            % 10 % failed (6 of 60): transmit loses Pt Gt ~ N_alive^2 -> 20 log10(54/60) at the beam
            p = core.doppler.defaultParams();  p.noiseOn = false;
            cfg0 = core.doppler.config(p);  [~, g0] = core.scene.dataCube(cfg0, core.scene.trajectory(cfg0));
            p.failPct = 10;
            cfg1 = core.doppler.config(p);  [X1, g1] = core.scene.dataCube(cfg1, core.scene.trajectory(cfg1));
            d = g1.snrCh0_db(1) - g0.snrCh0_db(1);
            fprintf('t15 %d of 60 failed (%s): transmit loss %.3f dB (20log10(54/60) = %.3f)\n', ...
                numel(cfg1.ant.failed), mat2str(cfg1.ant.failed.'), d, 20*log10(54/60));
            tc.verifyEqual(numel(cfg1.ant.failed), 6);
            tc.verifyEqual(d, 20*log10(54/60), 'AbsTol', 1e-9);
            dead = cfg1.ant.Malive == 0;
            tc.verifyEqual(nnz(X1(:, :, dead)), 0);            % a channel with no working element is silent
        end

        function t16_elementPatterns(tc)
            p = core.doppler.defaultParams();
            p.elemPattern = 'Cosine';  cfg = core.doppler.config(p);
            [~, ~, ~, ~, ~, E2] = core.scene.arrayGains(cfg, [0; 60; 0], [0; 0; 45]);
            tc.verifyEqual(E2, [1; cosd(60)^3; cosd(45)^3], 'AbsTol', 1e-12);    % cos^1.5 field
            p.elemPattern = 'Sinc';  cfg = core.doppler.config(p);
            [~, ~, ~, ~, ~, E2] = core.scene.arrayGains(cfg, [0; 30], [0; 0]);
            fprintf('t16 cosine 1.5 at 60 deg: %.4f (cos^3 = %.4f); sinc 60 deg BW at 30 deg: %.3f dB\n', ...
                cosd(60)^3, cosd(60)^3, 10*log10(E2(2)));
            tc.verifyEqual(10*log10(E2(2)), -3.01, 'AbsTol', 0.01);
        end

        function t17_relativeRaeRoundTrip(tc)
            cfg = core.doppler.config(core.doppler.defaultParams());
            [r, az, el] = core.scene.relativeRae(cfg, cfg.tgt(1).pos0);
            tc.verifyEqual([r az el], [111120 20 0], 'AbsTol', 1e-6);
            pos = [-90e3, 60e3, 12e3];                                 % an ENU point off the beam
            [r, az, el] = core.scene.relativeRae(cfg, pos);
            p = core.doppler.defaultParams();
            p.targets = core.scene.makeTarget('range_m', r, 'az_deg', az, 'el_deg', el);
            cfg2 = core.doppler.config(p);
            fprintf('t17 ENU %s -> R %.1f m, az from heading %.3f, el %.3f -> ENU %s\n', mat2str(pos), r, az, el, ...
                mat2str(cfg2.tgt(1).pos0, 9));
            tc.verifyEqual(cfg2.tgt(1).pos0, pos, 'AbsTol', 1e-6);
        end

        function t18_headingAndCrab(tc)
            % Default: heading = velocity direction, the nose follows the velocity. Crabbing:
            % ownship flying West with its nose 10 deg north of West; the beam (20 deg right of the
            % antenna boresight) and the target placement (20 deg right of the heading) follow the nose. The crab angle is kept as the track turns.
            p = core.doppler.defaultParams();
            cfg = core.doppler.config(p);
            [h, pt] = core.scene.attitude(cfg.own, cfg.own.vel0);
            tc.verifyEqual([h pt], [-90 0], 'AbsTol', 1e-12);
            p.ownHeading_deg = -80;                                       % nose 10 deg north of the track
            cfg = core.doppler.config(p);
            [h, pt] = core.scene.attitude(cfg.own, cfg.own.vel0);
            tc.verifyEqual([h pt], [-80 0], 'AbsTol', 1e-9);
            k = core.scene.losKinematics(cfg, cfg.tgt(1), 0);
            tc.verifyEqual(k.az_deg, 20, 'AbsTol', 1e-9);                   % still on the beam centre
            r = cfg.tgt(1).pos0 - cfg.own.pos0;
            tc.verifyEqual(atan2d(r(1), r(2)), -80 + 20, 'AbsTol', 1e-9);   % compass bearing = nose + 20
            % track turned 30 deg (velocity now heading -60): the nose keeps its +10 deg crab
            v = 343 * [sind(-60), cosd(-60), 0];
            h2 = core.scene.attitude(cfg.own, v);
            tc.verifyEqual(h2, -50, 'AbsTol', 1e-9);
            % at rest at t = 0: the nose stays on the heading
            p.ownVE_mps = 0;  cfg = core.doppler.config(p);
            tc.verifyEqual(core.scene.attitude(cfg.own, [100 0 0]), -80, 'AbsTol', 1e-9);
            % pitch: the nose and the targets' elevation follow phi
            p.ownPitch_deg = 5;  cfg = core.doppler.config(p);
            [~, pt] = core.scene.attitude(cfg.own, cfg.own.vel0);
            tc.verifyEqual(pt, 5, 'AbsTol', 1e-9);
            r5 = cfg.tgt(1).pos0 - cfg.own.pos0;
            tc.verifyEqual(asind(r5(3) / norm(r5)), 5, 'AbsTol', 1e-9);
            fprintf('t18 nose -80 deg with track -90 (crab +10): target bearing %.1f deg, after a 30 deg turn nose %.1f deg\n', ...
                atan2d(r(1), r(2)), h2);
        end
    end
end
