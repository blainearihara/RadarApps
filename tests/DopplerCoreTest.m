classdef DopplerCoreTest < matlab.unittest.TestCase
    %DOPPLERCORETEST Pulse compression, Doppler filter bank and measurement (+core/+doppler).
    %   Numbers are printed so a run doubles as a report.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function p = onBin(kBin, varargin)
            % Ownship stationary, target straight ahead at a whole range sample, closing so that
            % its Doppler sits exactly on bin kBin of an unpadded FFT (fd = kBin PRF/N). Its range
            % walks < 0.01 sample over the CPI. Noise and eclipse off, Swerling 0.
            p = SceneCoreTest.radial(1000, 0, 0, 'dopFftStep', 0, 'chanView', 'channel');
            for k = 1:2:numel(varargin), p.(varargin{k}) = varargin{k+1}; end
            [~, g] = core.doppler.validateParams(p);
            lam = 299792458 / p.fc_hz;
            p.targets.range_m = 299792458 * 400 * g.dt_s / 2;            % sample 400
            p.targets.vN_mps  = kBin * g.prf_hz / g.N * lam / 2;          % Rdot = -fd lambda/2
        end

        function y = wrapc(x, per)
            % wrap x into [-per/2, per/2)
            y = mod(x + per/2, per) - per/2;
        end

        function b = peakBin(y)
            % sub-bin position (0-based) of the maximum of y, parabolic in dB
            [~, i] = max(y);  y = 10*log10(y(i-1:i+1));
            b = i - 1 + 0.5*(y(1) - y(3)) / (y(1) - 2*y(2) + y(3));
        end
    end

    methods (Test)
        function d01_axisPutsATonePlusQuarterPrfAtPlusQuarter(tc)
            % The ref DopplerFilter axis labelled this tone -0.25 PRF (wiki doppler-filter)
            for N = [8 7]
                f0 = 2 / N;                                           % +2 bins (0.25 PRF for N = 8)
                Y = exp(1j*2*pi*f0*(0:N-1));
                Z = core.doppler.dopplerFilter(Y, ones(N, 1), N);
                fd = core.doppler.dopplerAxis(N, 1);
                [~, i] = max(abs(Z));
                fprintf('d01 N = %d: tone %+.4f PRF -> peak at %+.4f PRF\n', N, f0, fd(i));
                tc.verifyEqual(fd(i), f0, 'AbsTol', 1e-12);
                tc.verifyEqual(numel(fd), N);
            end
        end

        function d02_zeroPaddingStopsAndInterpolation(tc)
            tc.verifyEqual(core.doppler.fftSizes(164), [164 256 512 1024 2048]);
            tc.verifyEqual(core.doppler.fftSizes(128), [128 128 256 512 1024]);
            rng(5);  N = 16;  Y = randn(3, N) + 1j*randn(3, N);  w = hann(N);
            Z1 = core.doppler.dopplerFilter(Y, w, N);
            Z4 = core.doppler.dopplerFilter(Y, w, 4*N);
            tc.verifyEqual(Z4(:, 1:4:end), Z1, 'AbsTol', 1e-12);     % padding adds points between bins
            cfg = core.doppler.config(core.doppler.defaultParams());
            tc.verifyEqual(numel(cfg.sp.fd_hz), cfg.sp.nfft);
            fprintf('d02 default N = %d, Doppler FFT stops %s, default nfft %d\n', cfg.wave.N, ...
                mat2str(cfg.sp.nfftStops), cfg.sp.nfft);
        end

        function d03_noiseStaysAtUnitPowerThroughEveryStage(tc)
            p = core.doppler.defaultParams();  p.targets = [];  p.eclipseOn = false;  p.chanView = 'mean';
            r = core.doppler.simulate(p);
            v = [mean(abs(r.X(:)).^2), mean(abs(r.Y(:)).^2), mean(abs(r.Z(:)).^2), mean(r.P(:))];
            fprintf('d03 noise power: raw %.4f, after PC %.4f, after DF %.4f, mean-channel map %.4f\n', v);
            tc.verifyEqual(v, ones(1, 4), 'AbsTol', 0.02);
        end

        function d04_snrGainsThroughTheChain(tc)
            % On a range sample and a Doppler bin: raw SNR/N_T per sample -> PC: SNR -> DF: SNR N
            % (raw: at the pulse centre; the delayed pulse ripples ~0.02 dB near its edges)
            for taper = {'none', 'chebyshev'}
                p = DopplerCoreTest.onBin(3, 'pcTaper', taper{1}, 'dfTaper', taper{1});
                r = core.doppler.simulate(p);  c = r.cfg;  t = r.truth;  m = r.meas;
                snr = t.snrCh_c_db;
                mid = 400 + (c.wave.N_T - 1)/2 + 1;                  % pulse-centre sample
                raw = 10*log10(mean(abs(r.X(mid, :, 1)).^2));
                pc  = 10*log10(max(abs(r.Y(:)).^2));
                fprintf(['d04 %-9s SNR %.3f dB: raw %.3f (SNR - 10log N_T %.3f), PC %.3f (%+.3f), ', ...
                    'DF %.3f (%+.3f; 10log N = %.3f), measured peak %.3f, expected %.3f\n'], taper{1}, ...
                    snr, raw, snr - 10*log10(c.wave.N_T), pc, 10*log10(c.wave.pcGain), m.peak_db, ...
                    10*log10(c.sp.dfGain), 10*log10(c.wave.N), m.peak_db, m.expected_db);
                tc.verifyEqual(raw, snr - 10*log10(c.wave.N_T), 'AbsTol', 0.01);
                tc.verifyEqual(pc, snr + 10*log10(c.wave.pcGain), 'AbsTol', 0.01);
                tc.verifyEqual(m.peak_db, m.expected_db, 'AbsTol', 0.01);
                tc.verifyEqual(m.errD_bins, 0, 'AbsTol', 1e-3);
                tc.verifyEqual(m.errR_bins, 0, 'AbsTol', 0.01);
            end
        end

        function d05_defaultScenarioNoiseFree(tc)
            % narwal_acc: Doppler +2327 Hz folds 3 times to -132 Hz at PRF 820 Hz
            p = core.doppler.defaultParams();  p.noiseOn = false;
            r = core.doppler.simulate(p);  t = r.truth;  m = r.meas;  c = r.cfg;
            fprintf(['d05 truth at t_c: R %.1f m (fold %.1f), Rdot %.2f m/s, fd %.1f Hz -> fold %.2f Hz ', ...
                '(%d PRFs), Rdot fold %+.2f m/s, Rddot %.2f m/s^2\n'], t.R_c_m, t.R_fold_m, t.Rdot_c_mps, ...
                t.fd_c_hz, t.fd_fold_hz, t.dopAmb, t.Rdot_fold_mps, t.Rddot_c_mps2);
            fprintf(['d05 measured: R %.1f m, Rdot %+.3f m/s; errors %.2f m (%.3f bins), %.3f m/s (%.3f bins); ', ...
                'peak %.2f dB vs expected %.2f\n'], m.R_m, m.Rdot_mps, m.errR_m, m.errR_bins, ...
                m.errRdot_mps, m.errD_bins, m.peak_db, m.expected_db);
            fprintf('d05 resolution: range bin %.1f m, Doppler bin %.3f Hz = %.3f m/s, Rdot interval %.1f m/s\n', ...
                c.wave.rngBin_m, c.wave.prf_hz/c.sp.nfft, c.wave.lambda_m/2*c.wave.prf_hz/c.sp.nfft, c.sp.rdotAmb_mps);
            tc.verifyEqual(t.dopAmb, 3);
            tc.verifyLessThan(abs(m.errR_bins), 0.1);
            tc.verifyLessThan(abs(m.errD_bins), 0.1);
        end

        function d06_accelerationSmearsButCentreIsTruth(tc)
            % Range acceleration 50 m/s^2: f_d sweeps 2 a CPI / lambda = 31 Hz (6 bins) across the
            % CPI; the power centroid sits at f_d(t_c). The ref phase model would put it 15.7 Hz off.
            p = SceneCoreTest.radial(50e3, -200, 50, 'dfTaper', 'none', 'pcTaper', 'none', 'dopFftStep', 3);
            r = core.doppler.simulate(p);  c = r.cfg;  t = r.truth;
            [~, iR] = max(max(r.P, [], 2));
            fd = c.sp.fd_hz;  q = r.P(iR, :).';
            off = DopplerCoreTest.wrapc(fd - t.fd_fold_hz, c.wave.prf_hz);
            sel = abs(off) < 40;
            cen = t.fd_fold_hz + sum(q(sel) .* off(sel)) / sum(q(sel));
            sweep = 2 * 50 * c.wave.cpi_s / c.wave.lambda_m;
            fprintf('d06 sweep %.1f Hz; centroid %.3f Hz vs truth f_d(t_c) %.3f Hz (folded)\n', ...
                sweep, cen, t.fd_fold_hz);
            tc.verifyEqual(cen, t.fd_fold_hz, 'AbsTol', 0.5);
        end

        function d07_stagesCanBeSwitchedOff(tc)
            base = DopplerCoreTest.onBin(3, 'pcTaper', 'none', 'dfTaper', 'none');
            for st = [true false; false true; false false].'
                p = base;  p.pcOn = st(1);  p.dfOn = st(2);
                r = core.doppler.simulate(p);  m = r.meas;
                if p.dfOn, nc = r.cfg.sp.nfft; else, nc = r.cfg.wave.N; end
                tc.verifyEqual(size(r.P), [r.cfg.wave.N_PRI, nc]);
                fprintf('d07 PC %d DF %d: map %dx%d, peak %.2f dB, expected %.2f dB, Doppler error %g bins\n', ...
                    p.pcOn, p.dfOn, size(r.P), m.peak_db, m.expected_db, m.errD_bins);
                tc.verifyEqual(m.peak_db, m.expected_db, 'AbsTol', 0.05);
                tc.verifyEqual(isnan(m.errD_bins), ~p.dfOn);
            end
        end

        function d08_fastTimeDopplerShiftsTheLfmPeak(tc)
            % fc 10 GHz, closing 300 m/s: f_d = 20 kHz; up-chirp LFM peak moves earlier by
            % f_d T / B = 7.3 us = 7.3 samples (concept page range-doppler-coupling)
            p = SceneCoreTest.radial(50e3, -300, 0, 'fc_hz', 10e9, 'modulation', 'LFM', ...
                'pcTaper', 'none', 'dfTaper', 'none', 'chanView', 'channel');
            rOff = core.doppler.simulate(p);
            p.fastTimeDop = true;  rOn = core.doppler.simulate(p);
            pk = @(r) DopplerCoreTest.peakBin(max(r.P, [], 2));
            c = rOn.cfg;  fd = rOn.truth.fd_c_hz;
            pred = -fd * c.wave.T_s / c.wave.bw_hz * c.wave.fs_hz;
            sh = pk(rOn) - pk(rOff);
            fprintf('d08 f_d %.0f Hz: peak shift %.3f samples (predicted %.3f)\n', fd, sh, pred);
            tc.verifyEqual(sh, pred, 'AbsTol', 0.15);
        end

        function d09_defaultTiming(tc)
            p = core.doppler.defaultParams();
            core.doppler.simulate(p);                      % warm-up
            r = core.doppler.simulate(p);
            t = r.time_ms;  tot = t.motion + t.cube + t.pc + t.df + t.map;
            fprintf('d09 default CPI (%d x %d x %d): motion %.1f, cube %.1f, PC %.1f, DF %.1f, map %.1f ms; total %.0f ms\n', ...
                r.cfg.wave.N_PRI, r.cfg.wave.N, r.cfg.ant.numChan, t.motion, t.cube, t.pc, t.df, t.map, tot);
            tc.verifyLessThan(tot, 5000);
        end

        function d10_unfoldedMap(tc)
            % The unfolded map tiles the folded one every R_unamb in range and every lambda PRF/2
            % in range rate, trimmed to the extents of interest; the true (unfolded) target cell
            % holds the folded peak.
            r = core.doppler.simulate(core.doppler.defaultParams());
            c = r.cfg;  u = c.sp.unf;  w = c.wave;
            V = 10*log10(r.P);
            [Z, y, x] = core.doppler.unfoldMap(V, u, Inf, Inf);           % exact tiling
            tc.verifyEqual(Z, V(u.ri, u.ord(u.ci)));
            tc.verifyTrue(y(1) >= c.p.rMin_m && y(end) <= c.p.rMax_m);
            tc.verifyTrue(x(1) >= c.p.rdotMin_mps && x(end) <= c.p.rdotMax_mps);
            tc.verifyEqual(diff(y(1:2)), w.rngBin_m, 'RelTol', 1e-9);
            i = abs(y - (w.range_m(5) + w.Runamb_m)) < 1e-6;          % sample 5, next interval
            tc.verifyEqual(Z(i, :), V(5, u.ord(u.ci)), 'AbsTol', 0);
            t = r.truth;  m = r.meas;
            [~, it] = min(abs(y - t.R_c_m));  [~, jt] = min(abs(x - t.Rdot_c_mps));
            nb = Z(max(it-1, 1):min(it+1, end), max(jt-1, 1):min(jt+1, end));
            tc.verifyEqual(max(nb(:)), V(m.peakRow, m.peakCol), 'AbsTol', 1e-9);   % folded peak at the true cell (+/- 1 bin, noise)
            nR = ceil(c.p.rMax_m / w.Runamb_m);  nD = numel(u.bD_mps) + 1;
            tc.verifyEqual(u.nAmbR, nR);
            tc.verifyEqual(u.nAmbD, nD);
            [Zp, yp, xp] = core.doppler.unfoldMap(V, u, 400, 256);           % pooled, peaks kept
            tc.verifyLessThanOrEqual(size(Zp), [400 256]);
            tc.verifyEqual(max(Zp(:)), max(V(:)), 'AbsTol', 1e-12);
            tc.verifyEqual(size(Zp), [numel(yp) numel(xp)]);
            fprintf(['d10 R_unamb %.1f km, Rdot interval %.2f m/s: %d x %d intervals for %.0f-%.0f km, %+.0f..%+.0f m/s; ' ...
                'map %dx%d -> %dx%d pooled; true cell (%.1f km, %+.1f m/s) = folded peak %.2f dB\n'], ...
                w.Runamb_m/1e3, c.sp.rdotAmb_mps, u.nAmbR, u.nAmbD, c.p.rMin_m/1e3, c.p.rMax_m/1e3, ...
                c.p.rdotMin_mps, c.p.rdotMax_mps, size(Z), size(Zp), t.R_c_m/1e3, t.Rdot_c_mps, max(nb(:)));
        end

        function d11_zeroDbRange(tc)
            % The overlay pattern's radius: post-beamformed single-CPI SNR = 0 dB. Check against the
            % range equation directly, the R^4 law without atmospheric loss, and the sidelobes.
            p = core.doppler.defaultParams();
            cfg = core.doppler.config(p);
            rcs = p.targets(1).rcs_dbsm;
            R0 = core.doppler.zeroDbRange(cfg, 20, 0, rcs);
            Gt = core.scene.arrayGains(cfg, 20, 0);
            snr = core.scene.rangeEquation(cfg, R0, Gt, Gt, rcs) + 10*log10(cfg.wave.pcGain * cfg.sp.dfGain);
            tc.verifyEqual(snr, 0, 'AbsTol', 1e-9);
            % the default target (111.12 km, on the beam) is then above 0 dB by 40 log10(R0 / R) less the extra atmosphere
            st = core.scene.rangeEquation(cfg, 111120, Gt, Gt, rcs) + 10*log10(cfg.wave.pcGain * cfg.sp.dfGain);
            p.atmLoss_dbpkm = 0;  cfg0 = core.doppler.config(p);
            R00 = core.doppler.zeroDbRange(cfg0, 20, 0, rcs);
            s0 = core.scene.rangeEquation(cfg0, 111120, Gt, Gt, rcs) + 10*log10(cfg0.wave.pcGain * cfg0.sp.dfGain);
            tc.verifyEqual(R00, 111120 * 10^(s0 / 40), 'RelTol', 1e-9);         % R^4 law
            Rs = core.doppler.zeroDbRange(cfg, [20 40 -60], [0 0 0], rcs);
            tc.verifyLessThan(Rs(2:3), Rs(1));                                   % off the beam: shorter
            tc.verifyEqual(core.doppler.zeroDbRange(cfg0, 20, 0, rcs + 40), R00 * 10, 'RelTol', 1e-9);  % +40 dB RCS: x10 range
            fprintf('d11 0 dB range on the beam %.1f km (no atmosphere %.1f km); default target at 111.1 km: %.2f dB; at az 40 / -60: %.1f / %.1f km\n', ...
                R0/1e3, R00/1e3, st, Rs(2)/1e3, Rs(3)/1e3);
        end

        function d12_pulseCompressionMatchesRef(tc)
            % Pulse compression as ref/PulseCompression + ref/WaveformGenerator do it (taper on the
            % transmitted pulse, filter = time-reversed conjugate of that pulse, FFT size
            % 2^nextpow2(N_PRI), keep the first N_PRI outputs), written out here because
            % PulseCompression.m is local only. The app's default (tx placement) must give the same
            % output up to the filter delay N_T - 1 and a constant; the receive-only taper ('rx')
            % leaves the far range sidelobes ("humps") ~16 dB higher (Blaine 2026-11-30).
            p = core.doppler.defaultParams();
            tc.verifyEqual(p.pcTaperPlacement, 'tx');
            cfg = core.doppler.config(p);  w = cfg.wave;  NT = w.N_T;  L = w.N_PRI;
            d = 300;  x = zeros(L, 1);  x(d + (1:NT)) = w.wf.s_tx;           % one echo, no noise
            y = abs(core.doppler.pulseCompress(x, w.wf.s_ref));
            p0 = p;  p0.pcTaper = 'none';  c0 = core.doppler.config(p0);
            wfw = c0.wave.wf.s_tx .* core.makeWindow(p.pcTaper, NT);           % ref: window on the pulse
            wfw = wfw / sqrt(sum(abs(wfw).^2));                                % ref: unit energy
            nfft = 2^nextpow2(L);
            yr = ifft(fft(x, nfft) .* (fft(flipud(conj(wfw)), nfft) ./ sqrt(NT)));
            yr = abs(yr(1:L));                                                 % ref: first N_PRI samples
            m = (1:L - NT).';                                                  % no wrap in either
            yr = yr(m + NT - 1);  ys = y(m);
            tc.verifyEqual(ys / max(ys), yr / max(yr), 'AbsTol', 1e-12);
            [~, k] = max(ys);  tc.verifyEqual(k - 1, d);                       % peak at the echo start
            far = @(v) max(20*log10(v(abs((1:numel(v)).' - (d+1)) > 0.3*NT & abs((1:numel(v)).' - (d+1)) < 0.9*NT) / max(v)));
            p.pcTaperPlacement = 'rx';  c2 = core.doppler.config(p);  x2 = zeros(L, 1);  x2(d + (1:NT)) = c2.wave.wf.s_tx;
            y2 = abs(core.doppler.pulseCompress(x2, c2.wave.wf.s_ref));
            fprintf('d12 tx (ref) vs app: max diff %.1e; far sidelobes (0.3-0.9 T): tx %.1f dB, rx %.1f dB; PC gain tx %.2f dB, rx %.2f dB\n', ...
                max(abs(ys / max(ys) - yr / max(yr))), far(ys), far(y2), 10*log10(w.pcGain), 10*log10(c2.wave.pcGain));
            tc.verifyLessThan(far(ys), far(y2) - 10);
        end
    end
end
