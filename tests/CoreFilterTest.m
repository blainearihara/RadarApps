classdef CoreFilterTest < matlab.unittest.TestCase
    %COREFILTERTEST  Spec tests 1, 2, 3, 11: sliding sum, view equivalence, peaks, scaling.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function [o, lags] = noisyScene()
            % Three targets incl. one past the PRI, Doppler, noise on.
            p = core.defaultParams();
            p.noiseOn = true;  p.snr_db = 5;
            [~, der] = core.validateParams(p);
            p.targets = core.makeTargets([0.13 0.41 1.27]*der.PRI_s, [0 -6 -15], ...
                                         [10 75 -120], [0 2e3 -5e3]);
            o = core.simulate(p);
            rs = RandStream('mt19937ar', 'Seed', 7);
            lags = randi(rs, der.N_PRI, 50, 1) - 1;
        end
    end

    methods (Test)
        function t01_slidingSumEqualsFFT(tc)
            [o, lags] = CoreFilterTest.noisyScene();
            err = zeros(size(lags));
            for i = 1:numel(lags)
                F = core.slidingFrame(o.scene.x, o.wf, lags(i), 'fixedFilter');
                err(i) = abs(F.y - o.y(lags(i)+1));
            end
            rel = max(err) / max(abs(o.y));
            fprintf('[T1] explicit sliding sum vs FFT output, %d random lags: max rel err = %.2e\n', ...
                numel(lags), rel);
            tc.verifyLessThan(rel, 1e-10);
        end

        function t02_viewsAgree(tc)
            [o, lags] = CoreFilterTest.noisyScene();
            d = zeros(size(lags));
            for i = 1:numel(lags)
                Ff = core.slidingFrame(o.scene.x, o.wf, lags(i), 'fixedFilter');
                Fc = core.slidingFrame(o.scene.x, o.wf, lags(i), 'correlation');
                d(i) = abs(Ff.y - Fc.y);
            end
            rel = max(d) / max(abs(o.y));
            fprintf(['[T2] fixed-filter vs correlation view, %d lags: max rel diff = %.2e ' ...
                '(delay offset corrected: (N_T-1)*dt = %.3f us)\n'], numel(lags), rel, o.mf.offset_s*1e6);
            tc.verifyLessThan(rel, 1e-12);
        end

        function t03_peakLocationsAndAmplitudes(tc)
            p = core.defaultParams();
            [~, der] = core.validateParams(p);
            T = der.T_s;  PRI = der.PRI_s;
            % 1T, 3T, PRI+5T (range-ambiguous: wraps to 5T), PRI-0.5T (echo crosses PRI end).
            % Spacing >= N_T samples so responses do not overlap at the other peaks.
            dly = [1*T, 3*T, PRI + 5*T, PRI - 0.5*T];
            amp = [0 -6 -12 -3];
            p.targets = core.makeTargets(dly, amp, [0 40 -90 170], 0);
            o = core.simulate(p);
            N = der.N_PRI;  NT = der.N_T;
            fprintf('[T3] %-10s %-12s %-12s %-10s %-12s\n', 'delay(us)', 'expect n_k', 'peak n', 'wrapped', '|y|/(a T)');
            for k = 1:numel(dly)
                g = o.scene.tgt(k);
                win = mod(g.n_k + (-floor(NT/2):floor(NT/2)), N) + 1;
                [~, j] = max(abs(o.y(win)));
                nPk = win(j) - 1;
                ratio = abs(o.y(g.n_k+1)) / (g.a * T);
                fprintf('[T3] %-10.2f %-12d %-12d %-10d %-12.10f\n', dly(k)*1e6, g.n_k, nPk, g.wrapped, ratio);
                tc.verifyLessThanOrEqual(abs(nPk - g.n_k), 1);
                tc.verifyEqual(ratio, 1, 'AbsTol', 1e-9);
            end
        end

        function t11_energyAndScaling(tc)
            mods = {'Rect', 'LFM', 'NLFM'};
            cfg  = {'none','rx'; 'hamming','rx'; 'hamming','tx'};
            a_db = -7;
            fprintf('[T11] %-6s %-14s %-12s %-12s %-10s\n', 'mod', 'window', 'peak meas', 'a*E pred', 'rel err');
            for i = 1:numel(mods)
                for j = 1:size(cfg, 1)
                    p = core.defaultParams();
                    p.modulation = mods{i};  p.mfWindow = cfg{j,1};  p.windowPlacement = cfg{j,2};
                    [~, der] = core.validateParams(p);
                    p.targets = core.makeTargets(0.3*der.PRI_s, a_db, 0, 0);
                    o = core.simulate(p);
                    a = 10^(a_db/20);
                    meas = o.y(o.scene.tgt(1).n_k + 1);
                    pred = a * o.wf.peak0;     % a * sum(s_tx r*) dt; = a*E for a matched filter
                    rel  = abs(meas - pred) / abs(pred);
                    fprintf('[T11] %-6s %-14s %-12.5e %-12.5e %-10.1e\n', mods{i}, ...
                        [cfg{j,1} '/' cfg{j,2}], abs(meas), abs(pred), rel);
                    tc.verifyLessThan(rel, 1e-10);
                    if strcmp(cfg{j,1}, 'none')   % unit amplitude: E = T exactly
                        tc.verifyEqual(abs(meas), a * der.T_s, 'RelTol', 1e-10);
                    end
                    if strcmp(cfg{j,2}, 'tx')     % matched: peak = a * transmitted energy
                        tc.verifyEqual(abs(meas), a * o.wf.E_tx_Js, 'RelTol', 1e-10);
                    end
                end
            end
        end
    end
end
