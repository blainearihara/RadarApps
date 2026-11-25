classdef EclipseTest < matlab.unittest.TestCase
    %ECLIPSETEST  Spec test 8: fully / partly eclipsed echoes, including wrap into the next PRI.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'ref')));
        end
    end

    methods (Static)
        function [o, f] = runCase(mod, delayFn, trecFrac)
            p = core.defaultParams();
            p.modulation = mod;  p.eclipseOn = true;
            [~, der] = core.validateParams(p);
            p.trec_s = trecFrac * der.T_s;
            p.targets = core.makeTargets(delayFn(der), 0, 0, 0);
            o = core.simulate(p);
            f = o.scene.tgt(1).eclFrac;
        end
    end

    methods (Test)
        function t08a_fullyEclipsedGivesZero(tc)
            for mod = {'Rect', 'LFM'}
                % blank = [0, 1.25T); echo on [0.1T, 1.1T) lies entirely inside it
                [o, f] = EclipseTest.runCase(mod{1}, @(d) 0.1*d.T_s, 0.25);
                fprintf('[T8a] %-4s fully eclipsed: energy lost %.3f, max|y| = %g\n', mod{1}, f, max(abs(o.y)));
                tc.verifyEqual(f, 1);
                tc.verifyEqual(max(abs(o.y)), 0);
            end
        end

        function t08b_partialRectAnalytic(tc)
            % Rect: echo starts at 0.6T, so its first 0.4T is blanked. Peak = (1-f) T exactly.
            [o, f] = EclipseTest.runCase('Rect', @(d) 0.6*d.T_s, 0);
            NT = o.der.N_T;  nk = o.scene.tgt(1).n_k;
            fAnalytic = (NT - nk) / NT;
            pk = max(abs(o.y));
            predPk = (1 - f) * o.der.T_s;
            fprintf(['[T8b] Rect partly eclipsed: energy lost %.4f (analytic %.4f) = %.2f dB; ' ...
                'peak %.5e vs (1-f)T %.5e -> peak loss %.2f dB (pred 20log10(1-f) = %.2f dB)\n'], ...
                f, fAnalytic, o.scene.tgt(1).eclLoss_db, pk, predPk, 20*log10(pk/o.der.T_s), 20*log10(1-f));
            tc.verifyEqual(f, fAnalytic, 'AbsTol', 1e-12);
            tc.verifyEqual(pk, predPk, 'RelTol', 1e-12);
        end

        function t08c_partialLfmAtTargetLag(tc)
            % Chirp: at the target lag the output is the coherent sum of |s|^2 over the
            % unblanked part, i.e. exactly (1-f) T. (Elsewhere a cut chirp spreads.)
            [o, f] = EclipseTest.runCase('LFM', @(d) 0.6*d.T_s, 0);
            v = abs(o.y(o.scene.tgt(1).n_k + 1));
            pk = max(abs(o.y));
            fprintf(['[T8c] LFM partly eclipsed: f = %.4f, |y(t_k)| = %.5e vs (1-f)T = %.5e; ' ...
                'max|y| = %.5e (peak loss %.2f dB, pred %.2f dB)\n'], f, v, (1-f)*o.der.T_s, pk, ...
                20*log10(pk/o.der.T_s), 20*log10(1-f));
            tc.verifyEqual(v, (1-f)*o.der.T_s, 'RelTol', 1e-10);
        end

        function t08d_tailWrapsIntoNextPri(tc)
            % Echo at PRI - 0.7T: its last 0.3T wraps into [0, T) of the next PRI and is blanked.
            [o, f] = EclipseTest.runCase('Rect', @(d) d.PRI_s - 0.7*d.T_s, 0);
            pk = max(abs(o.y));
            fprintf('[T8d] Rect tail wraps into blank: f = %.4f (expect 0.3), peak %.5e vs (1-f)T %.5e, wrapped=%d\n', ...
                f, pk, (1-f)*o.der.T_s, o.scene.tgt(1).wrapped);
            tc.verifyEqual(f, 0.3, 'AbsTol', 1/o.der.N_T);
            tc.verifyEqual(pk, (1-f)*o.der.T_s, 'RelTol', 1e-12);
        end
    end
end
