classdef BeamCoreTest < matlab.unittest.TestCase
    %BEAMCORETEST Beamforming core (+core/+beam), ground clutter and core.radar.simulate.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function [cfg, bf, Xdf] = refCase(method)
            % Small synthetic CPI in the reference code's conventions: 8 subarrays on the y axis,
            % 64 pulses (no padding), clutter = plane waves with angle-Doppler coupling, a target.
            lambda = 0.6;  Nc = 8;  N = 64;  L = 300;  y = ((0:Nc-1) - (Nc-1)/2).' * 1.1 * lambda;
            k = 2*pi / lambda;  steer = 10;
            rs = RandStream('threefry', 'Seed', 5);
            X = complex(randn(rs, L, N, Nc), randn(rs, L, N, Nc)) / sqrt(2);
            for q = 1:40                                     % clutter patches
                u = 2*rand(rs) - 1;  fd = 0.45 * u;           % cycles per pulse, coupled to angle
                a = exp(-1j * k * y * u);
                X = X + 10 * (randn(rs, L, 1) + 1j*randn(rs, L, 1)) .* reshape(exp(2i*pi*fd*(0:N-1)), 1, N) .* reshape(a, 1, 1, Nc);
            end
            X(150, :, :) = X(150, :, :) + 3 * reshape(exp(2i*pi*0.2*(0:N-1)), 1, N) .* reshape(exp(-1j*k*y*sind(steer)), 1, 1, Nc);
            w = chebwin(N, 60);
            Xdf = fftshift(fft(X .* w.', N, 2), 2);
            du = lambda / ((max(y) - min(y)) * Nc / (Nc - 1));
            ub = sind(steer) + du * ((1:5) - 3);
            cfg.waveform = struct('lambda_m', lambda, 'prf_hz', 1000, 'center_freq_hz', 3e8/lambda);
            cfg.sigproc = struct('num_dop_bins', N, 'df_taper', 'chebyshev', 'bf_taper', 'none', ...
                'beam_angles_deg', asind(ub(:)), 'num_dop_filt_banks', 3, 'stap_cut_cells', 50, ...
                'stap_guard_cells', 2, 'stap_train_cells', 120, 'stap_diag_load', 1, ...
                'jdl_num_angle_bins', 3, 'jdl_num_dop_bins', 5, 'jdl_train_cells', 40, ...
                'jdl_guard_cells', 2, 'jdl_diag_load', 0.3);
            cfg.antenna = struct('rx_subarray_loc_m', [zeros(Nc, 1), y, zeros(Nc, 1)]);
            cfg.platform = struct('tBody2Sensor', [0 1 0; 1 0 0; 0 0 1]);   % body right -> sensor y (the array axis)
            cfg.command = struct('steering_angle_deg', steer);
            st = @(az) exp(-1j * k * y * sind(az(:)).');
            uL = sind(steer) + du * ((1:3) - 2);
            bf = struct('method', method, 'steer', st, 'A', st(asind(ub)), 'taper', ones(Nc, 1), ...
                'w', w, 'N', N, 'nfft', N, 's', 1, 'mvdrLoad', 1e-3, ...
                'mb', struct('bank', 3, 'cut', 50, 'guard', 2, 'train', 120, 'load', 1, 'chunkBytes', 64e6), ...
                'jdl', struct('nAng', 3, 'nDop', 5, 'train', 40, 'guard', 2, 'load', 0.3, ...
                'uOff', du * ((1:3).' - 2), 'lprAz_deg', repmat(asind(uL(:)), 1, 5)));   % ref: one LPR for every beam
        end

        function e = relErr(a, b)
            % largest difference relative to the largest value (nulls make cell-by-cell ratios meaningless)
            ok = isfinite(a) & isfinite(b);
            e = max(abs(a(ok) - b(ok))) / max(abs(b(ok)));
        end
    end

    methods (Test)
        function b01_matchesTheReferenceClasses(tc)
            % Each method against Blaine's class in ref/ on the same cube (nfft = N, s = 1)
            [cfg, bf, Xdf] = BeamCoreTest.refCase('conventional');
            o = core.beam.process(bf, Xdf);
            e1 = BeamCoreTest.relErr(o.P, ConventionalBeamformer(cfg, 1).beamform(Xdf));
            bf.method = 'mvdr';  o = core.beam.process(bf, Xdf);
            e2 = BeamCoreTest.relErr(o.P .* reshape(sum(abs(o.info.W).^2, 1), 1, 1, []), ...
                MinimumVarianceDistortionlessResponse(cfg, 1).beamform(Xdf));
            bf.method = 'multibin';  o = core.beam.process(bf, Xdf);
            [ra, rc] = MultiBinPostDopSTAP(cfg, 1).beamform(Xdf);
            e3 = max(BeamCoreTest.relErr(o.P, ra), BeamCoreTest.relErr(o.ace, rc));
            bf.method = 'jdl';  o = core.beam.process(bf, Xdf);
            [ra, rc] = JdlStap(cfg, 1).beamform(Xdf);
            in = 2:4;                       % output beams inside the 3-beam LPR; beams 1 and 5 are
            e4 = max(BeamCoreTest.relErr(o.P(:, :, in), ra(:, :, in)), BeamCoreTest.relErr(o.ace(:, :, in), rc(:, :, in)));
            nT = cellfun(@norm, o.info.T);  nT = nT / max(nT);                % orthogonal to it: t ~ 0
            fprintf('\nb01 max relative difference from ref/: conventional %.1e, MVDR %.1e, multi-bin %.1e, JDL %.1e (beams 2-4)\n', e1, e2, e3, e4);
            fprintf('    JDL steering norm per output beam (re max): %s  <- beams outside the LPR: AMF = 0/0\n', mat2str(nT, 2));
            tc.verifyLessThan(nT([1 5]), 1e-12);
            tc.verifyLessThan([e1 e2 e3 e4], 1e-8);
        end

        function b02_cellResponseMatchesTheMap(tc)
            % Direct per-cell covariance (cellResponse) = fast map code, default scene with clutter,
            % zero-padded Doppler (164 pulses -> 256 bins, banks 2 bins apart). JDL: the target's
            % beam (each beam has its own LPR and noise power; the scan uses beam ib's).
            p = core.radar.defaultParams();
            for m = {'conventional', 'mvdr', 'multibin', 'jdl'}
                p.bfMethod = m{1};
                r = core.radar.simulate(p);
                bf = r.cfg.bf;  mm = r.meas;
                cells = [mm.peakRow, mm.peakCol; 400, 30; 900, 200; 1200, 129];
                e = 0;
                for c = 1:size(cells, 1)
                    q = core.beam.cellResponse(bf, r.Z, r.bfOut, cells(c, 1), cells(c, 2), bf.beamAz_deg, r.beam);
                    e = max(e, BeamCoreTest.relErr(q.atBeams, squeeze(r.bfOut.P(cells(c, 1), cells(c, 2), :))));
                    if strcmp(m{1}, 'jdl'), b = r.beam; else, b = 1:numel(q.scan); end
                    e = max(e, BeamCoreTest.relErr(q.scan(b), q.atBeams(b)));
                end
                fprintf('\nb02 %-12s s = %d: cell response vs map, max relative difference %.1e\n', m{1}, bf.s, e);
                tc.verifyEqual(bf.s, 2);
                tc.verifyLessThan(e, 1e-8);
            end
        end

        function b03_noiseLevels(tc)
            % Noise alone (no target, no clutter, no eclipse): mean output per method.
            % Conventional and MVDR are unit noise by construction. The STAP AMF means sit above 1
            % because the training cells are not independent: after pulse compression the noise is
            % correlated over the compressed pulse (~7 samples here), so the 450 (multi-bin) or
            % 120 (JDL) training cells act like far fewer; the loading keeps the AMF near 1.
            p = core.radar.defaultParams();
            p.clutterOn = false;  p.eclipseOn = false;  p.targets = p.targets([]);
            fprintf('\nb03 noise only, mean (median) of the map:');
            lv = zeros(1, 4);  k = 0;
            for m = {'conventional', 'mvdr', 'multibin', 'jdl'}
                p.bfMethod = m{1};  r = core.radar.simulate(p);  k = k + 1;
                P = r.bfOut.P;  lv(k) = mean(P(:), 'omitnan');
                fprintf('  %s %.3f (%.3f)', m{1}, lv(k), median(P(:), 'omitnan'));
                if ~isempty(r.bfOut.ace)
                    a = r.bfOut.ace(isfinite(r.bfOut.ace));
                    tc.verifyGreaterThanOrEqual(min(a), 0);  tc.verifyLessThanOrEqual(max(a), 1 + 1e-12);
                end
            end
            fprintf('\n');
            tc.verifyEqual(lv(1:2), [1 1], 'RelTol', 0.02);          % unit-norm / white-noise-normalized
            tc.verifyGreaterThan(lv(3:4), 0.7);
            tc.verifyLessThan(lv(3:4), 2);                           % JDL with 6 guard cells: ~1.7
        end

        function b04_dopplerResponseOfPaddedBins(tc)
            % A tone on a padded bin centre: the filtered bins equal D(:, k) (core.beam.dopplerResponse)
            N = 164;  nfft = 256;  k = 140;  w = chebwin(N, 60);
            f = (k - (floor(nfft/2) + 1)) / nfft;
            Z = core.doppler.dopplerFilter(exp(2i*pi*f*(0:N-1)), w, nfft);
            D = core.beam.dopplerResponse(w, nfft) / sqrt(sum(w.^2));
            fprintf('\nb04 padded-bin response: max |Z - D(:,k)| = %.1e\n', max(abs(Z(:) - D(:, k))));
            tc.verifyLessThan(max(abs(Z(:) - D(:, k))), 1e-9);
        end

        function b05_beamsHalfA3dBBeamwidthApart(tc)
            % Blaine 2026-12-07: output beams half a 3-dB beamwidth apart, so each beam's
            % neighbours sit on its 3-dB points. JDL LPRs centred on each output beam.
            cfg = core.radar.config(core.radar.defaultParams());
            bf = cfg.bf;  w = bf.A(:, 3) ./ norm(bf.A(:, 3));
            g = abs(w' * (bf.A ./ vecnorm(bf.A))).^2;
            fprintf('\nb05 beams (deg): %s; 3-dB beamwidth %.3f deg; centre beam at its neighbours %.2f / %.2f dB; LPR of beam 1: %s deg\n', ...
                mat2str(round(bf.beamAz_deg.', 2)), bf.bw3_deg, 10*log10(g(2)), 10*log10(g(4)), mat2str(round(bf.jdl.lprAz_deg(:, 1).', 2)));
            tc.verifyEqual(bf.beamAz_deg(3), cfg.ant.beamAz_deg, 'AbsTol', 1e-9);
            tc.verifyEqual(10*log10(g([2 4])), [-3.01 -3.01], 'AbsTol', 0.05);
            tc.verifyEqual(bf.jdl.lprAz_deg(2, :), bf.beamAz_deg.', 'AbsTol', 1e-9);
        end

        function b06_clutterPowerAndRidge(tc)
            % Clutter power: mean |C|^2 = sum of ring CNRs x mean|s_tx|^2 / L (rings land one per sample)
            p = core.radar.defaultParams();
            cfg = core.radar.config(p);  sc = core.scene.trajectory(cfg);
            t = tic;  [C, ct] = core.scene.clutterCube(cfg, sc);  ms = 1e3 * toc(t);
            pe = sum(10.^(ct.cnr_db / 10)) * mean(abs(cfg.wave.wf.s_tx).^2) / cfg.wave.N_PRI;
            d = 10*log10(mean(abs(C).^2, 'all') / pe);
            % Mainlobe clutter Doppler of a ring: 2 |v| cos(angle between velocity and LOS) / lambda
            [~, i] = min(abs(ct.R_m - 50e3));
            v = sc.own.vel_mps(1, :);  h = sc.own.heading_deg(1);
            el = -asind(sc.own.pos_m(1, 3) / ct.R_m(i));            % flat-earth approximation
            b = h + ct.mlcAz_deg(i);
            u = [sind(b)*cosd(el), cosd(b)*cosd(el), sind(el)];
            fd = 2 * (u * v.') / cfg.wave.lambda_m;
            fprintf('\nb06 clutter: %d rings to the %.0f km horizon in %.0f ms; power vs ring CNRs %+.2f dB; ', ...
                numel(ct.R_m), ct.horizon_m/1e3, ms, d);
            fprintf('MLC at %.1f km: az %.2f deg, %.1f Hz (formula %.1f Hz)\n', ct.R_m(i)/1e3, ct.mlcAz_deg(i), ct.mlcFd_hz(i), fd);
            tc.verifyEqual(d, 0, 'AbsTol', 0.5);
            tc.verifyEqual(ct.mlcFd_hz(i), fd, 'AbsTol', 2);
            tc.verifyEqual(ct.mlcAz_deg(i), cfg.ant.beamAz_deg, 'AbsTol', 1.5);
        end

        function b07_methodsOnTheDefaultScene(tc)
            % Target 1 and clutter: peak vs expected, clutter residue, run time per method.
            % Multi-bin trains on 450 cells (67 km), across which the near-range clutter ridge
            % moves, so it leaves strong residue inside ~50 km; JDL trains on +/- 9 km.
            p = core.radar.defaultParams();
            fprintf('\nb07 default scene with clutter (map of the beam on target 1):\n');
            fprintf('  %-12s %8s %8s %8s %10s %12s %12s %8s\n', 'method', 'peak dB', 'exp dB', 'loss dB', 'p99.9 dB', 'max <50 km', 'max >72 km', 'BF ms');
            q = zeros(1, 4);  far = q;  k = 0;
            for m = {'conventional', 'mvdr', 'multibin', 'jdl'}
                p.bfMethod = m{1};  r = core.radar.simulate(p);  k = k + 1;
                w = r.cfg.wave;  rng = w.range_m;
                P = r.P(w.N_T+1:end, :);
                q(k) = 10*log10(prctile(P(:), 99.9));
                near = 10*log10(max(r.P(rng > w.blank_m & rng < 50e3, :), [], 'all'));
                far(k) = 10*log10(max(r.P(rng > 72e3 & abs(rng - r.truth.R_fold_m) > 5e3, :), [], 'all'));
                fprintf('  %-12s %8.2f %8.2f %8.2f %10.2f %12.2f %12.2f %8.0f\n', m{1}, r.meas.peak_db, r.meas.expected_db, ...
                    r.meas.expected_db - r.meas.peak_db, q(k), near, far(k), r.time_ms.bf);
                if k == 1, tc.verifyEqual(r.meas.peak_db, r.meas.expected_db, 'AbsTol', 1); end
            end
            tc.verifyLessThan(q(4), q(1) - 30);                      % JDL removes the clutter
            tc.verifyLessThan(far(3:4), far(1) - 20);                % both STAPs beyond 72 km
        end

        function b08_targetInAnOuterBeam(tc)
            % A target one beam off centre is detected in its own beam by every method (JDL's LPR
            % follows the beam); clutter off so the peaks compare with the expected value. The
            % transmit beam is the full array's (3-dB width = 2 x the beam spacing), so beam 4 sees
            % the target 3 dB down on transmit. (A +20 dBsm target, 38 dB, loses 13.5 dB in JDL:
            % its range sidelobes beyond the 6 guard cells reach the training cells.)
            p = core.radar.defaultParams();  p.clutterOn = false;
            cfg = core.radar.config(p);
            p.targets.az_deg = cfg.bf.beamAz_deg(4);
            fprintf('\nb08 target at %.2f deg (beam 4):', p.targets.az_deg);
            for m = {'conventional', 'mvdr', 'multibin', 'jdl'}
                p.bfMethod = m{1};  r = core.radar.simulate(p);
                fprintf('  %s beam %d peak %.2f (exp %.2f)', m{1}, r.meas.beam, r.meas.peak_db, r.meas.expected_db);
                tc.verifyEqual(r.meas.beam, 4);
                tc.verifyGreaterThan(r.meas.peak_db, r.meas.expected_db - 2.5);
                tc.verifyLessThan(r.meas.peak_db, r.meas.expected_db + 4);   % multi-bin gathers 3 bins
            end
            fprintf('\n');
        end
    end
end
