classdef WaveformTest < matlab.unittest.TestCase
    %WAVEFORMTEST  Spec tests 4, 5, 6, 13: rect triangle, LFM metrics, NLFM sweep, LFM cross-check.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function p = bt100()
            % Spec reference case: BT = 100 (T = 200 us, B = 0.5 MHz, osf 8).
            p = core.defaultParams();
            p.pw_s = 200e-6;  p.bw_hz = 0.5e6;  p.osf = 8;
        end
    end

    methods (Test)
        function t04_rectTriangle(tc)
            p = core.defaultParams();  p.modulation = 'Rect';
            o = core.simulate(p);
            N = o.der.N_PRI;  NT = o.der.N_T;  nk = o.scene.tgt(1).n_k;  dt = o.der.dt_s;
            l = (-(NT+5):(NT+5)).';
            got = abs(o.y(mod(nk + l, N) + 1));
            expect = max(NT - abs(l), 0) * dt;           % |y| = (T - |tau|), base 2T
            err = max(abs(got - expect)) / o.der.T_s;
            fprintf('[T4] rect |y(tau)| vs triangle (T-|tau|) over |tau| <= T+5dt: max err/T = %.2e\n', err);
            tc.verifyLessThan(err, 1e-12);
        end

        function t05_lfmMetrics(tc)
            p = WaveformTest.bt100();  p.modulation = 'LFM';
            M = core.pulseMetrics(p);
            fprintf(['[T5] LFM BT=%.0f: PSLR %.2f dB, ISLR %.2f dB, -3 dB width %.3f us = %.3f/B, ' ...
                'null-null %.3f us = %.2f/B\n'], M.BT, M.pslr_db, M.islr_db, M.w3_s*1e6, ...
                M.w3_s*p.bw_hz, M.nn_s*1e6, M.nn_s*p.bw_hz);
            tc.verifyGreaterThan(M.pslr_db, -13.8);
            tc.verifyLessThan(M.pslr_db, -12.9);
            tc.verifyEqual(M.w3_s * p.bw_hz, 0.886, 'RelTol', 0.05);   % sinc -3 dB width 0.886/B
            for place = {'rx', 'tx'}
                q = p;  q.mfWindow = 'hamming';  q.windowPlacement = place{1};
                W = core.pulseMetrics(q);
                fprintf(['[T5] LFM + Hamming (%s): PSLR %.2f dB, -3 dB width %.3f us (x%.2f), ' ...
                    'mismatch loss %.2f dB\n'], place{1}, W.pslr_db, W.w3_s*1e6, W.w3_s/M.w3_s, W.mismatchLoss_db);
                tc.verifyLessThan(W.pslr_db, M.pslr_db - 20);
                tc.verifyGreaterThan(W.w3_s / M.w3_s, 1.3);
            end
        end

        function t06_nlfmSweep(tc)
            p = WaveformTest.bt100();  p.modulation = 'LFM';
            L = core.pulseMetrics(p);
            gp = core.getParamsDefaults();
            aList = [0.3 0.5 0.7 0.8 0.9 1.0];
            gList = [0.8 1.0 1.2 1.3 1.4 1.5];
            P = zeros(numel(aList), numel(gList));  W = P;
            p.modulation = 'NLFM';
            for i = 1:numel(aList)
                for j = 1:numel(gList)
                    p.nlfm_a = aList(i);  p.nlfm_g = gList(j);
                    M = core.pulseMetrics(p);
                    P(i,j) = M.pslr_db;  W(i,j) = M.w3_s / L.w3_s;
                end
            end
            fprintf('[T6] NLFM PSLR (dB) at BT=100, no window. LFM PSLR = %.2f dB\n', L.pslr_db);
            fprintf('[T6]  a \\ g'); fprintf('%8.2f', gList); fprintf('\n');
            for i = 1:numel(aList)
                fprintf('[T6] %5.2f ', aList(i)); fprintf('%8.1f', P(i,:)); fprintf('\n');
            end
            fprintf('[T6] -3 dB width relative to LFM:\n');
            for i = 1:numel(aList)
                fprintf('[T6] %5.2f ', aList(i)); fprintf('%8.2f', W(i,:)); fprintf('\n');
            end
            i0 = find(aList == gp.a_tanfm);  j0 = find(gList == gp.g_tanfm);
            fprintf('[T6] GetParams default (a=%.1f, g=%.1f): PSLR %.2f dB\n', gp.a_tanfm, gp.g_tanfm, P(i0,j0));
            tc.verifyLessThan(P(i0,j0), L.pslr_db - 3);
            tc.verifyLessThan(min(P(:)), -30);
        end

        function t13_lfmVsPhased(tc)
            for dirn = {'up', 'down'}
                p = core.defaultParams();  p.modulation = 'LFM';  p.chirpDir = dirn{1};
                wf = core.makeWaveform(p);  der = wf.der;
                B = p.bw_hz;  T = der.T_s;  t = wf.t_s;  fs = der.fs_hz;
                % Analytic chirp: f(t) = -/+ B/2 +/- (B/T) t
                Bs = B * (1 - 2*strcmp(dirn{1}, 'down'));
                sa = exp(1j*2*pi*(-Bs/2*t + Bs/(2*T)*t.^2));
                errA = max(abs(wf.s_tx - sa));
                if exist('phased.LinearFMWaveform', 'class') == 8
                    h = phased.LinearFMWaveform('SampleRate', fs, 'PulseWidth', T, ...
                        'PRF', fs/der.N_PRI, 'SweepBandwidth', B, ...
                        'SweepDirection', [upper(dirn{1}(1)) dirn{1}(2:end)], ...
                        'SweepInterval', 'Symmetric', 'OutputFormat', 'Pulses', 'NumPulses', 1);
                    w = h();  sp = w(1:der.N_T);
                    c = sp(1) / wf.s_tx(1);            % allow a constant phase offset
                    errP = max(abs(sp - c*wf.s_tx));
                    fprintf(['[T13] LFM %-4s vs analytic: max err %.2e | vs phased.LinearFMWaveform: ' ...
                        'max err %.2e (const phase %.2f deg)\n'], dirn{1}, errA, errP, rad2deg(angle(c)));
                    tc.verifyLessThan(errP, 1e-6);
                else
                    fprintf('[T13] phased.LinearFMWaveform unavailable; analytic err %.2e\n', errA);
                end
                tc.verifyLessThan(errA, 1e-6);
            end
        end
    end
end
