classdef SnrDopplerCodeTest < matlab.unittest.TestCase
    %SNRDOPPLERCODETEST  Spec tests 7, 9, 10, 12 and the passband envelope check.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function [nPk, dipDb] = peaksBetween(y, n1, n2)
            % Local maxima of |y| on [n1, n2] (with 3-sample margin) and the dip between the two
            % largest relative to the smaller of them (dB). One peak -> dip = 0.
            seg = abs(y(n1-3+1 : n2+3+1));
            loc = find(seg(2:end-1) > seg(1:end-2) & seg(2:end-1) >= seg(3:end)) + 1;
            loc = loc(seg(loc) > 0.5 * max(seg));     % ignore sidelobes
            nPk = numel(loc);
            if nPk < 2, dipDb = 0; return; end
            [~, o] = sort(seg(loc), 'descend');  a = sort(loc(o(1:2)));
            dipDb = 20*log10(min(seg(a(1):a(2))) / min(seg(a)));
        end
    end

    methods (Test)
        function t07_resolutionPresets(tc)
            fprintf('[T7] %-6s %-26s %-8s %-10s\n', 'mod', 'preset', '#peaks', 'dip (dB)');
            for mod = {'LFM', 'NLFM', 'Rect'}
                for pr = {'Two targets, resolvable', 'Two targets, unresolved'}
                    p = core.defaultParams();  p.modulation = mod{1};
                    p = core.targetPreset(pr{1}, p);
                    o = core.simulate(p);
                    tg = o.scene.tgt;
                    [nPk, dip] = SnrDopplerCodeTest.peaksBetween(o.y, tg(1).n_k, tg(2).n_k);
                    fprintf('[T7] %-6s %-26s %-8d %-10.1f\n', mod{1}, pr{1}, nPk, dip);
                    if strcmp(mod{1}, 'LFM') && contains(pr{1}, 'resolvable')
                        tc.verifyEqual(nPk, 2);  tc.verifyLessThanOrEqual(dip, -3);
                    elseif contains(pr{1}, 'unresolved') || strcmp(mod{1}, 'Rect')
                        tc.verifyTrue(nPk < 2 || dip > -3, 'expected merged peaks');
                    end
                end
            end
        end

        function t09_monteCarloSnr(tc)
            % >= 200 seeded noise realizations. Measured output SNR =
            % (mean|y(t_k)|^2 - Pn) / Pn, Pn = mean noise-only output power; 95% bootstrap CI.
            cfgs = {1, 'none'; 8, 'none'; 8, 'hamming'};
            nMC = 200;
            fprintf(['[T9] %-4s %-8s %-9s %-10s %-10s %-10s %-22s %-8s\n'], 'osf', 'window', 'in (dB)', ...
                '10lgBT', '10lg fs/B', 'pred (dB)', 'measured [95% CI] (dB)', 'err');
            for c = 1:size(cfgs, 1)
                p = core.defaultParams();
                p.osf = cfgs{c,1};  p.mfWindow = cfgs{c,2};  p.noiseOn = true;  p.snr_db = -10;
                S = zeros(nMC, 1);  Pn = zeros(nMC, 1);
                for i = 1:nMC
                    p.seed = i;
                    o = core.simulate(p);
                    S(i)  = abs(o.y(o.scene.tgt(1).n_k + 1))^2;
                    Pn(i) = mean(abs(o.yNoise).^2);
                end
                est = @(s, n) 10*log10((mean(s) - mean(n)) / mean(n));
                m = est(S, Pn);
                rs = RandStream('mt19937ar', 'Seed', 99);
                bs = zeros(1000, 1);
                for b = 1:1000
                    j = randi(rs, nMC, nMC, 1);
                    bs(b) = est(S(j), Pn(j));
                end
                ci = prctile(bs, [2.5 97.5]);
                T = o.snr(1);
                fprintf('[T9] %-4d %-8s %-9.1f %-10.2f %-10.2f %-10.2f %6.2f [%5.2f, %5.2f]   %+.2f\n', ...
                    p.osf, p.mfWindow, T.inSNR_db, T.bt_db, T.osf_db, T.predOut_db, m, ci, m - T.predOut_db);
                tc.verifyLessThan(abs(m - T.predOut_db), 0.5);
                if p.osf == 1 && strcmp(p.mfWindow, 'none')   % spec form: in + 10log10(BT)
                    tc.verifyLessThan(abs(m - (T.inSNR_db + 10*log10(o.der.BT))), 0.5);
                end
            end
        end

        function t10_lfmDopplerCoupling(tc)
            fd = 20e3;
            fprintf('[T10] %-5s %-8s %-14s %-14s %-12s %-12s\n', 'dir', 'fd (Hz)', 'shift meas(us)', ...
                'pred (us)', 'loss (dB)', 'pred (dB)');
            for dirn = {'up', 'down'}
                for f = [fd, -fd]
                    p = core.defaultParams();  p.chirpDir = dirn{1};  p.fd_hz = f;
                    o = core.simulate(p);
                    d = o.der;  nk = o.scene.tgt(1).n_k;
                    win = nk + (-round(d.N_T/4):round(d.N_T/4));
                    a = abs(o.yClean(win + 1));
                    [pk, j] = max(a);
                    dl = 0.5*(a(j-1) - a(j+1)) / (a(j-1) - 2*a(j) + a(j+1));   % parabolic
                    shift = (win(j) + dl - nk) * d.dt_s;
                    sgn = 1 - 2*strcmp(dirn{1}, 'down');
                    pred = -sgn * f * d.T_s / p.bw_hz;      % up-chirp: +fd -> peak earlier
                    loss = 20*log10(pk / d.T_s);
                    lossPred = 20*log10(1 - abs(f)/p.bw_hz);
                    fprintf('[T10] %-5s %-8.0f %-14.3f %-14.3f %-12.3f %-12.3f\n', dirn{1}, f, ...
                        shift*1e6, pred*1e6, loss, lossPred);
                    tc.verifyLessThan(abs(shift - pred), 0.5 * d.dt_s);
                    tc.verifyLessThan(abs(loss - lossPred), 0.05);
                end
            end
        end

        function t15_measuredPeakShift(tc)
            % scene.tgt.peakShift_s (where the echo's output peaks, minus the true delay) must
            % match the peak found in the full output y, for every waveform; zero without
            % Doppler; and equal -fd T/B for LFM.
            fprintf('[T15] %-6s %-8s %-16s %-16s %-12s\n', 'mod', 'fd (Hz)', 'peakShift (us)', ...
                'from y (us)', 'LFM theory');
            for mdl = {'LFM', 'NLFM', 'Rect'}
                for f = [0, 20e3, -35e3]
                    p = core.defaultParams();  p.modulation = mdl{1};  p.fd_hz = f;
                    o = core.simulate(p);
                    d = o.der;  t = o.scene.tgt(1);  nk = t.n_k;
                    win = nk + (-round(d.N_T/2):round(d.N_T/2));
                    a = abs(o.yClean(mod(win, d.N_PRI) + 1));
                    [~, j] = max(a);
                    dl = 0.5*(a(j-1) - a(j+1)) / (a(j-1) - 2*a(j) + a(j+1));
                    fromY = (win(j) + dl - nk) * d.dt_s;
                    th = -f * d.T_s / p.bw_hz;
                    fprintf('[T15] %-6s %-8.0f %-16.4f %-16.4f %-12.4f\n', mdl{1}, f, ...
                        t.peakShift_s*1e6, fromY*1e6, th*1e6);
                    tc.verifyEqual(t.peakShift_s, fromY, 'AbsTol', 1e-3 * d.dt_s);
                    tc.verifyEqual(t.peakDelay_s, t.delayWrapped_s + t.peakShift_s, 'AbsTol', 1e-15);
                    if f == 0, tc.verifyLessThan(abs(t.peakShift_s), 1e-3 * d.dt_s); end
                    if strcmp(mdl{1}, 'LFM'), tc.verifyLessThan(abs(t.peakShift_s - th), 0.5 * d.dt_s); end
                end
            end
        end

        function t12_phaseCodes(tc)
            for N = [2 3 4 5 7 11 13]
                p = core.defaultParams();  p.modulation = 'PhaseCode';  p.code = 'Barker';  p.codeLen = N;
                M = core.pulseMetrics(p);
                fprintf('[T12] Barker-%-2d PSLR %7.3f dB (1/N: %7.3f)  BT = %d\n', N, M.pslr_db, ...
                    20*log10(1/N), M.BT);
                tc.verifyEqual(M.pslr_db, 20*log10(1/N), 'AbsTol', 0.01);
                tc.verifyEqual(M.BT, N, 'AbsTol', 1e-9);
            end
            for Mf = 2:8
                c = core.phaseCode('Frank', Mf^2);
                r = ifft(abs(fft(c)).^2);                       % periodic autocorrelation
                side = max(abs(r(2:end))) / abs(r(1));
                p = core.defaultParams();  p.modulation = 'PhaseCode';  p.code = 'Frank';  p.codeLen = Mf^2;
                Mt = core.pulseMetrics(p);
                fprintf(['[T12] Frank-%-2d (M=%d): |chips| = 1, periodic ACF sidelobes %.1e, ' ...
                    'aperiodic PSLR %6.2f dB, gain 10log10(N) = %.1f dB\n'], Mf^2, Mf, side, Mt.pslr_db, Mt.cg_db);
                tc.verifyLessThan(side, 1e-12);
                tc.verifyEqual(abs(c), ones(Mf^2, 1), 'AbsTol', 1e-12);
                tc.verifyEqual(Mt.cg_db, 10*log10(Mf^2), 'AbsTol', 1e-9);
            end
        end

        function t14_passbandEnvelope(tc)
            for mod = {'LFM', 'PhaseCode'}
                p = core.defaultParams();  p.modulation = mod{1};
                o = core.simulate(p);
                pb = core.passband(o, 2);
                env = abs(hilbert(pb.yP));
                pk  = max(pb.yEnv);
                errPk  = abs(max(env) - pk) / pk;
                errRms = sqrt(mean((env - pb.yEnv).^2)) / pk;
                errMax = max(abs(env - pb.yEnv)) / pk;
                % Phase-code chips have a wide (sinc) spectrum: with a display carrier of only a
                % few B, part of it folds past 0 Hz, so the narrowband envelope identity is only
                % approximate at the sharp corners (max error), while peak and RMS agree.
                fprintf(['[T14] %-9s passband fc = %.1f MHz (U=%d): envelope of 2y_p vs |y|: ' ...
                    'peak err %.1e, rms err %.1e, max err %.1e (re peak)\n'], mod{1}, pb.fc/1e6, pb.U, ...
                    errPk, errRms, errMax);
                tc.verifyLessThan(errPk, 0.01);
                tc.verifyLessThan(errRms, 0.02);
            end
        end
    end
end
