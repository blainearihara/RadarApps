classdef ArrayAppSmokeTest < matlab.unittest.TestCase
    %ARRAYAPPSMOKETEST Headless checks of apps/ArrayPatternExplorer.

    properties
        App
    end

    methods (TestClassSetup)
        function paths(~)
            here = fileparts(mfilename('fullpath'));
            run(fullfile(here, '..', 'setupPaths.m'));
        end
    end

    methods (TestMethodSetup)
        function build(tc)
            tc.App = ArrayPatternExplorer('Visible', 'off');
            tc.addTeardown(@() tc.App.close());
        end
    end

    methods (Test)
        function resultMatchesCore(tc)
            tc.App.steer(-25, 12);
            p = tc.App.P;
            r = core.array.simulate(p);
            tc.verifyEqual(tc.App.result().D_dbi, r.D_dbi, 'AbsTol', 1e-9);
            tc.verifyEqual(tc.App.result().peak.D_dbi, r.peak.D_dbi, 'AbsTol', 1e-9);
        end

        function everyPresetRuns(tc)
            names = ArrayPatternExplorer.presetNames();
            for k = 1:numel(names)
                tc.App.applyPreset(names{k});
                r = tc.App.result();
                tc.verifyTrue(isfinite(r.peak.D_dbi), names{k});
                tc.verifyEqual(tc.App.C.preset.Value, names{k});
            end
        end

        function everyOptionRuns(tc)
            S = core.array.paramSchema();
            for k = find(~cellfun(@isempty, {S.choices}))
                for c = S(k).choices
                    tc.App.setParam(S(k).name, c{1});
                    tc.verifyEqual(tc.App.P.(S(k).name), c{1});
                end
                tc.App.setParam(S(k).name, S(k).default);
            end
        end

        function failedElements(tc)
            tc.App.toggleElement(5);
            tc.App.toggleElement(9);
            tc.verifyEqual(tc.App.P.failed, [5 9]);
            tc.verifyEqual(tc.App.result().m.nOn, 62);
            tc.App.toggleElement(5);
            tc.verifyEqual(tc.App.P.failed, 9);
            tc.App.failRandom(0.25);
            tc.verifyEqual(numel(tc.App.P.failed), 16);
            tc.App.setParam('nCols', 10);                    % geometry change clears failures
            tc.verifyEmpty(tc.App.P.failed);
        end

        function badValueRejectedStateKept(tc)
            tc.App.setParam('nRows', 6);
            tc.verifyError(@() tc.App.setParam('dy_lam', -1), 'arr:badParam');
            tc.verifyEqual(tc.App.P.nRows, 6);
            tc.verifyEqual(tc.App.P.dy_lam, 0.5);
        end

        function frequencyControls(tc)
            tc.App.setParam('f_hz', 1.1 * tc.App.P.fc_hz);
            tc.verifyEqual(tc.App.C.fRatio.Value, 1.1, 'AbsTol', 1e-12);
            tc.App.setParams(struct('fc_hz', 1e9, 'f_hz', 1.1e9));
            tc.verifyEqual(tc.App.result().der.lambda_m, physconst('LightSpeed')/1e9, 'RelTol', 1e-12);
        end

        function scanAnimationSteps(tc)
            % The scan timer's step, driven directly: bounces at the limit,
            % leaves a u-v trail, and grating lobes appear for 1-lambda spacing.
            tc.App.applyPreset('Grating lobes (1 lambda)');
            tc.App.C.scanLim.Value = 40; tc.App.C.scanSpeed.Value = 20;
            tc.App.steer(30, 0);
            for k = 1:10, tc.App.scanStep(0.5); end          % 100 deg of travel
            tc.verifyLessThanOrEqual(abs(tc.App.P.steerAz_deg), 40);
            tc.verifyEqual(size(tc.App.Trail.beam, 1), 10);
            tc.verifyNotEmpty(tc.App.Trail.lobe);
            tc.App.steer(30, 0);
            gl = tc.App.result().gl;
            tc.verifyEqual(numel(gl.az), 1);
            tc.verifyEqual(gl.az, asind(sind(30) - 1), 'AbsTol', 0.01);
            tc.verifyGreaterThan(gl.rel_db, -6);              % nearly as strong as the main beam
            tc.verifyNotEmpty(tc.App.H.ax3.Subtitle.String);
        end

        function snapshotWritesPng(tc)
            f = [tempname '.png'];
            tc.App.snapshot(f);
            tc.verifyTrue(isfile(f));
            delete(f);
        end

        function steeringComputeIsFast(tc)
            % Compute + graphics-object updates, without waiting for the
            % renderer (render time depends on the display; see
            % scripts/timeVisible.m for the on-screen rate).
            t = tic;
            for a = -60:5:60, tc.App.setParam('steerAz_deg', a); end
            ms = 1e3 * toc(t) / numel(-60:5:60);
            tc.log(1, sprintf('steering update (no render): %.1f ms', ms));
            tc.verifyLessThan(ms, 150);
        end
    end
end
