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
            p.targets = core.scene.makeTarget('range_m', R0, 'vE_mps', 0, 'vN_mps', v, ...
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
            % Rdot = 643(-0.9397) - 400(0.3420) = -741.0 m/s; range acceleration ~ -10.6 m/s^2
            cfg = core.doppler.config(core.doppler.defaultParams());
            k = core.scene.losKinematics(cfg, cfg.tgt(1), 0);
            u = [-sind(70), cosd(70), 0];  vrel = [643, -400, 0];
            rdot = dot(vrel, u);
            rdd = (dot(vrel, vrel) - rdot^2 + dot([18 18 0], u) * 111120) / 111120;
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

        function t06_targetsDefaultToTheBeamCentre(tc)
            p = core.doppler.defaultParams();
            p.targets = [core.scene.makeTarget(), core.scene.makeTarget('range_m', 9e4), ...
                core.scene.makeTarget('range_m', 8e4, 'azOffset_deg', -1.2)];
            cfg = core.doppler.config(p);
            az = arrayfun(@(t) core.scene.losKinematics(cfg, t, 0).az_deg, cfg.tgt);
            fprintf('t06 azimuths at t = 0: %s deg (beam %g)\n', mat2str(az.', 8), p.beamAz_deg);
            tc.verifyEqual(az.', [20 20 18.8], 'AbsTol', 1e-9);
        end

        function t07_rangeEquationByHand(tc)
            % Default look on the beam centre at 111.12 km, written out in dB
            cfg = core.doppler.config(core.doppler.defaultParams());
            sc = core.scene.trajectory(cfg);
            [~, gen] = core.scene.dataCube(cfg, sc);
            lam = 299792458 / 470e6;  T = 183 / 1e6;  M = 60 / cfg.ant.numChan;
            db = @(x) 10*log10(x);
            snr = db(60*114) + db(60*0.2) + db(M*0.2) + db(lam^2) + cfg.tgt(1).rcs_dbsm + db(T) ...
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
            p = core.doppler.defaultParams();  p.swerling = 2;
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
            p = SceneCoreTest.radial(10e3, 0, 0, 'modulation', 'Rect');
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
            p = SceneCoreTest.radial(1000, 0, 0, 'modulation', 'LFM', 'osf', 8, 'cpi_s', 0.01);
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
            p.targets.azOffset_deg = 2;
            cfg = core.doppler.config(p);  sc = core.scene.trajectory(cfg);
            [X, gen] = core.scene.dataCube(cfg, sc);
            mc = round(gen.delay_samp(1)) + 90;
            x = squeeze(X(mc, 1, :));
            u = sind(2);  y = cfg.ant.yChan_m;
            pred = exp(1j*2*pi*(y - y(1)) * u / cfg.wave.lambda_m);
            tc.verifyEqual(x / x(1), pred, 'AbsTol', 1e-9);
            p.targets.azOffset_deg = 0;
            cfg = core.doppler.config(p);
            X = core.scene.dataCube(cfg, core.scene.trajectory(cfg));
            x = squeeze(X(mc, 1, :));
            tc.verifyEqual(x / x(1), ones(size(x)), 'AbsTol', 1e-9);
            fprintf('t13 channel phase step at +2 deg: %.3f rad per %.3f m\n', ...
                2*pi*diff(y(1:2))*u/cfg.wave.lambda_m, diff(y(1:2)));
        end

        function t14_badParametersAreRejected(tc)
            p = core.doppler.defaultParams();
            q = p;  q.numChan = 7;   tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.t0_s = 31;     tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets = repmat(core.scene.makeTarget(), 9, 1);
            tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets.speed = 3;  tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.cpi_s = 0.005; q.prf_hz = 200;  tc.verifyError(@() core.doppler.config(q), 'doppler:badParam');
            q = p;  q.targets = [];  cfg = core.doppler.config(q);
            tc.verifyEmpty(cfg.tgt);
        end
    end
end
