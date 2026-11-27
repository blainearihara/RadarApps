classdef FftAppSmokeTest < matlab.unittest.TestCase
    %FFTAPPSMOKETEST Headless UI smoke test for FFTExplorer (no clicking).
    %   Builds the app hidden, drives it through every preset, view, window, frequency
    %   range and axis, the bin explorer and the tone sliders, and times updates.

    properties
        App
    end

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root, 'apps')));
        end
    end

    methods (TestMethodSetup)
        function build(tc)
            tc.App = FFTExplorer('Visible', 'off');
            tc.addTeardown(@() tc.App.close());
        end
    end

    methods (Test)
        function resultMatchesCore(tc)
            o = core.fft.simulate(tc.App.P);
            tc.verifyEqual(tc.App.result().X, o.X, 'AbsTol', 1e-12);
        end

        function everyPresetAndTabRuns(tc)
            app = tc.App;
            tabs = {'spectrum', 'magphase', 'bin', 'window', 'fft', 'tones', 'readout'};
            names = FFTExplorer.presetNames();
            for k = 1:numel(names)
                app.applyPreset(names{k});
                for t = 1:numel(tabs), app.showTab(tabs{t}); end
            end
            fprintf('[FFT UI] %d presets x %d tabs drawn without error\n', numel(names), numel(tabs));
            tc.verifyError(@() app.applyPreset('nope'), 'fft:badPreset');
        end

        function everyOptionRuns(tc)
            app = tc.App;
            S = core.fft.paramSchema();
            app.showTab('spectrum');
            for name = {'window', 'specView', 'ampScale', 'sides', 'freqAxis'}
                ch = S(strcmp({S.name}, name{1})).choices;
                for c = 1:numel(ch)
                    app.setParam(name{1}, ch{c});
                    tc.verifyEqual(app.P.(name{1}), ch{c});
                end
            end
            for flag = {'magDb', 'complexSig', 'noiseOn', 'showDtft', 'showTrue', 'showCont', 'showPeriodic', 'showWindow'}
                app.setParam(flag{1}, ~app.P.(flag{1}));
                app.setParam(flag{1}, ~app.P.(flag{1}));
            end
            for pf = [1 2 4 16]
                app.setParam('padFactor', pf);
                tc.verifyEqual(app.result().der.NFFT, app.P.N * pf);
            end
        end

        function binExplorerFollowsTheSlider(tc)
            app = tc.App;
            app.showTab('bin');
            sl = findall(app.Figure, 'Type', 'uislider', '-and', 'Tooltip', ...
                'Filter m (DFT) or bin k (FFT) shown in the bin explorer (green marker on the spectrum plots)');
            tc.verifyNumElements(sl, 1);
            % DFT bank mode (default): the slider picks filter m
            sl.ValueChangingFcn(sl, struct('Value', 12.4));
            tc.verifyEqual(app.P.mSel, 12);
            app.peakBin();
            tc.verifyEqual(app.P.mSel, 8);                  % default tone at 125 Hz = filter 8
            app.setBin(1e6);                                % clamped to M-1
            tc.verifyEqual(app.P.mSel, app.result().der.M - 1);
            % FFT mode: the slider picks bin k
            app.setParam('method', 'FFT');
            sl.ValueChangingFcn(sl, struct('Value', 5));
            tc.verifyEqual(app.P.kSel, 5);
            app.peakBin();
            tc.verifyEqual(app.P.kSel, 8);
            app.setParam('padFactor', 4);                   % padding: bin 8 becomes index 32
            app.peakBin();
            tc.verifyEqual(app.P.kSel, 32);
        end

        function samplingSlidersAreLinked(tc)
            % T, fs and dt = 1/fs: changing fs or dt moves the other; N = T fs follows
            app = tc.App;
            tip = @(t) findall(app.Figure, 'Type', 'uislider', '-and', 'Tooltip', t);
            fsSl = tip('Samples per second (10 Hz steps); the sample interval dt = 1/fs follows');
            dtSl = tip('Time between samples (0.1 ms steps); the sample rate fs = 1/dt follows');
            TSl = tip('Signal duration T (1 ms steps); the box takes any value. N = T fs samples.');
            tc.verifyNumElements([fsSl dtSl TSl], 3);
            fsSl.ValueChangingFcn(fsSl, struct('Value', 2003));          % snaps to 2000
            tc.verifyEqual(app.P.fs_hz, 2000);
            tc.verifyEqual(dtSl.Value, 0.5, 'AbsTol', 1e-12);              % ms
            tc.verifyEqual(app.P.N, 128);                                  % 64 ms x 2 kHz
            dtSl.ValueChangingFcn(dtSl, struct('Value', 0.23));            % snaps to 0.2 ms = 5 kHz
            tc.verifyEqual(app.P.fs_hz, 5000, 'RelTol', 1e-12);
            tc.verifyEqual(fsSl.Value, 5000, 'RelTol', 1e-12);
            TSl.ValueChangingFcn(TSl, struct('Value', 100));               % 100 ms
            tc.verifyEqual(app.P.N, 500);
            % the default bank (full band, on the FFT grid) follows fs and T
            d = app.result().der;
            tc.verifyEqual(app.P.bankMax_hz, 2500, 'RelTol', 1e-12);
            tc.verifyEqual(app.P.bankStep_hz, d.df, 'RelTol', 1e-12);
            tc.verifyTrue(app.result().bank.onFftGrid);
            % show / hide the continuous signal and the samples
            for f = {'showCont', 'showSamples'}
                app.setParam(f{1}, false);  app.setParam(f{1}, true);
            end
        end

        function bankSpacingAndCountAreLinked(tc)
            app = tc.App;
            tip = @(t) findall(app.Figure, 'Type', 'uislider', '-and', 'Tooltip', t);
            stepSl = tip('Spacing between neighbouring filters; the number of filters follows');
            cntSl = tip('Number of filters M across the range; the spacing follows');
            tc.verifyNumElements([stepSl cntSl], 2);
            stepSl.ValueChangingFcn(stepSl, struct('Value', 50));
            tc.verifyEqual(app.result().der.M, 11);                        % 0:50:500
            tc.verifyEqual(cntSl.Value, 11);
            cntSl.ValueChangingFcn(cntSl, struct('Value', 101));
            tc.verifyEqual(app.P.bankStep_hz, 5, 'AbsTol', 1e-12);
            tc.verifyFalse(app.result().bank.onFftGrid);                     % 5 Hz is not a multiple of 15.625
            app.matchFftGrid();
            r = app.result();
            tc.verifyTrue(r.bank.onFftGrid);
            tc.verifyLessThan(r.bank.fftDiff, 1e-10);
            tc.verifyEqual(r.der.M, 33);
            app.setParam('showBankResp', true);  app.showTab('spectrum');
            app.setParams(struct('complexSig', true));
            app.matchFftGrid();                                            % complex: -fs/2 ... fs/2 - df
            tc.verifyEqual([app.P.bankMin_hz app.P.bankMax_hz], [-500, 500 - 1000/64], 'AbsTol', 1e-9);
            tc.verifyEqual(app.result().der.M, 64);
        end

        function toneSlidersSweepTheTone(tc)
            app = tc.App;
            app.setTone(1, 125);
            sl = findall(app.Figure, 'Type', 'uislider', '-and', 'Tooltip', ...
                'Drag to sweep the tone across the bins (steps of 1/20 bin)');
            tc.verifyNumElements(sl, 1);
            sl.ValueChangingFcn(sl, struct('Value', 132.9));   % snaps to 1/20 bin
            step = 1000/64/20;
            tc.verifyEqual(app.P.tones(1).freq_hz, round(132.9/step)*step, 'AbsTol', 1e-9);
            sl.ValueChangedFcn(sl, []);
            app.setTone(3, 250);                               % adds tones up to 3
            tc.verifyEqual(numel(app.P.tones), 3);
            sl = findall(app.Figure, 'Type', 'uislider', '-and', 'Tooltip', ...
                'Drag to sweep the tone across the bins (steps of 1/20 bin)');
            tc.verifyNumElements(sl, 3);
        end

        function leakageShowsInTheReadout(tc)
            app = tc.App;
            app.applyPreset('Tone between bins: leakage');
            tc.verifyEqual(app.result().tones(1).lossNear_db, -3.73, 'AbsTol', 0.01);
            app.setParam('window', 'Flat top');
            tc.verifyGreaterThan(app.result().tones(1).lossNear_db, -0.1);
        end

        function badValueIsRejectedAndStateKept(tc)
            app = tc.App;
            before = app.P;
            tc.verifyError(@() app.setParam('T_s', 0.002), 'fft:badParam');     % N = 2
            tc.verifyEqual(app.P, before);
        end

        function snapshotWritesPng(tc)
            f = [tempname '.png'];
            tc.App.snapshot(f);
            d = dir(f);
            tc.verifyGreaterThan(d.bytes, 50e3);
            delete(f);
        end

        function updateTiming(tc)
            app = tc.App;
            app.showTab('spectrum');
            drawnow;  t = tic;
            fr = linspace(120, 140, 30);
            for k = 1:numel(fr), app.setTone(1, fr(k)); drawnow limitrate; end
            drawnow;
            ms = 1e3 * toc(t) / numel(fr);
            fprintf('[FFT UI] tone sweep (hidden figure): %.1f ms per update\n', ms);
            tc.verifyLessThan(ms, 300);
        end
    end
end
