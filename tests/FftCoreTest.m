classdef FftCoreTest < matlab.unittest.TestCase
    %FFTCORETEST Checks the FFT Explorer core against textbook results.

    methods (TestClassSetup)
        function addPaths(tc)
            root = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(root));
        end
    end

    methods (Static)
        function p = tone(f, varargin)
            p = core.fft.defaultParams();
            p.tones = core.fft.makeTones(f, 1, 0);
            for k = 1:2:numel(varargin), p.(varargin{k}) = varargin{k+1}; end
        end
    end

    methods (Test)
        function radix2MatchesFft(tc)
            rng(3);
            for N = [2 4 8 16 64 256]
                x = randn(N, 1) + 1j*randn(N, 1);
                st = core.fft.radix2(x);
                tc.verifyEqual(st.X, fft(x), 'AbsTol', 1e-10 * N);
            end
            st = core.fft.radix2((0:7).');
            tc.verifyEqual(st.order.', [0 4 2 6 1 5 3 7]);           % bit-reversed order
            tc.verifyEqual(cellfun(@(c) size(c, 1), st.pairs), [4 4 4]);   % N/2 butterflies per stage
        end

        function dftBinMatchesFft(tc)
            rng(4);
            x = randn(20, 1);
            X = fft(x, 32);
            for k = [0 1 5 16 31]
                b = core.fft.dftBin(x, k/32, 32);
                tc.verifyEqual(b.X, X(k+1), 'AbsTol', 1e-12);
                tc.verifyEqual(b.csum(end), b.X, 'AbsTol', 1e-12);
            end
        end

        function toneOnABinReadsItsAmplitude(tc)
            % 125 Hz = bin 8 of N = 64 at 1 kHz: one-sided amplitude A, every other bin 0
            p = FftCoreTest.tone(125);  p.tones.amp = 2.5;
            s = core.fft.simulate(p);
            v = core.fft.spectrumView(s, 'Magnitude');
            tc.verifyEqual(v.yb(9), 2.5, 'AbsTol', 1e-12);
            tc.verifyLessThan(max(abs(v.yb([1:8 10:end]))), 1e-12);
            tc.verifyEqual(s.tones.lossNear_db, 0, 'AbsTol', 1e-9);
            % raw |X| of a real tone is A N / 2
            p.ampScale = 'Raw |X[k]|';
            v = core.fft.spectrumView(core.fft.simulate(p), 'Magnitude');
            tc.verifyEqual(v.yb(9), 2.5 * 64 / 2, 'AbsTol', 1e-9);
        end

        function scallopingLossTextbookValues(tc)
            % Half-bin tone: rectangular -3.92 dB, Hann -1.42 dB, flat top ~0 dB
            ref = {'Rectangular', -3.92; 'Hann', -1.42; 'Hamming', -1.75; 'Blackman', -1.10; 'Flat top', -0.01};
            for k = 1:size(ref, 1)
                w = ref{k, 1};
                % complex tone: no mirror image at -f, so this is pure scalloping
                p = FftCoreTest.tone(8.5 * 1000/64, 'window', w, 'complexSig', true);
                s = core.fft.simulate(p);
                fprintf('[FFT] %-12s half-bin loss %6.2f dB (window metric %6.2f), ENBW %.3f bins\n', ...
                    w, s.tones.lossNear_db, s.win.scallop_db, s.win.enbw);
                tc.verifyEqual(s.tones.lossNear_db, ref{k, 2}, 'AbsTol', 0.02, w);
                tc.verifyEqual(s.win.scallop_db, ref{k, 2}, 'AbsTol', 0.02, w);
            end
        end

        function realToneImageLeaks(tc)
            % A real tone is two complex tones, at +f and -f. With a rectangular window
            % the -f image's sidelobes add into the +f bins: at N = 64 a half-bin tone
            % reads -3.73 dB, not the -3.92 dB of pure scalloping. A window with fast
            % sidelobe decay (Hann) removes the interaction.
            s = core.fft.simulate(FftCoreTest.tone(8.5 * 1000/64));
            tc.verifyEqual(s.tones.lossNear_db, -3.73, 'AbsTol', 0.01);
            s = core.fft.simulate(FftCoreTest.tone(8.5 * 1000/64, 'window', 'Hann'));
            tc.verifyEqual(s.tones.lossNear_db, -1.42, 'AbsTol', 0.01);
        end

        function windowFiguresOfMerit(tc)
            % ENBW (bins) and peak sidelobe (dB) for DFT-even windows (Harris 1978)
            ref = {'Rectangular', 1.000, -13.26
                   'Hann',        1.500, -31.47
                   'Hamming',     1.363, -42.7
                   'Blackman',    1.727, -58.1
                   'Blackman-Harris', 2.004, -92.0};
            for k = 1:size(ref, 1)
                m = core.fft.windowMetrics(core.fft.window(ref{k,1}, 256));
                tc.verifyEqual(m.enbw, ref{k,2}, 'AbsTol', 0.01, ref{k,1});
                tc.verifyEqual(m.psll_db, ref{k,3}, 'AbsTol', 0.5, ref{k,1});
            end
            m = core.fft.windowMetrics(core.fft.window('Rectangular', 64));
            tc.verifyEqual(m.null_bins, 1, 'AbsTol', 1e-3);          % first null one bin out
            m = core.fft.windowMetrics(core.fft.window('Hann', 64));
            tc.verifyEqual(m.null_bins, 2, 'AbsTol', 1e-3);
        end

        function parsevalHolds(tc)
            p = FftCoreTest.tone(100, 'noiseOn', true, 'snr_db', 0, 'window', 'Hann', 'padFactor', 4);
            s = core.fft.simulate(p);
            tc.verifyEqual(s.parseval.freq, s.parseval.time, 'RelTol', 1e-12);
        end

        function zeroPaddingInterpolatesOnly(tc)
            % Padding samples the same DTFT more finely: the padded bins at even k equal
            % the unpadded bins, and two tones 0.6 bin apart stay unresolved.
            p = FftCoreTest.tone(8.5 * 1000/64);
            s1 = core.fft.simulate(p);
            p.padFactor = 4;
            s4 = core.fft.simulate(p);
            tc.verifyEqual(s4.X(1:4:end), s1.X, 'AbsTol', 1e-10);
            tc.verifyEqual(s4.der.df, s1.der.df);                        % resolution unchanged
            tc.verifyEqual(s4.der.dfDisp, s1.der.df / 4);
            % with padding the nearest point to a half-bin tone recovers the amplitude
            tc.verifyGreaterThan(s4.tones.lossNear_db, -0.25);
            tc.verifyLessThan(s1.tones.lossNear_db, -3.7);
        end

        function aliasingFolds(tc)
            p = FftCoreTest.tone(700);                 % fs = 1000: real tone folds to 300 Hz
            s = core.fft.simulate(p);
            tc.verifyEqual(s.tones.alias_hz, 300, 'AbsTol', 1e-9);
            tc.verifyTrue(s.tones.aliased);
            p.complexSig = true;                       % complex: folds to -300 Hz
            s = core.fft.simulate(p);
            tc.verifyEqual(s.tones.alias_hz, -300, 'AbsTol', 1e-9);
            tc.verifyEqual(s.p.sides, 'Two-sided (centred)');           % forced two-sided
            tc.verifyTrue(s.der.sidesForced);
            % the samples of 700 Hz and 300 Hz (real) are identical
            p = FftCoreTest.tone(300);  sA = core.fft.simulate(p);
            p = FftCoreTest.tone(700);  sB = core.fft.simulate(p);
            tc.verifyEqual(sB.x, sA.x, 'AbsTol', 1e-9);
        end

        function complexToneHasOneLine(tc)
            p = FftCoreTest.tone(-250, 'complexSig', true, 'method', 'FFT');
            s = core.fft.simulate(p);
            v = core.fft.spectrumView(s, 'Magnitude');
            [m, i] = max(v.yb);
            tc.verifyEqual(m, 1, 'AbsTol', 1e-12);
            tc.verifyEqual(v.xb(i), -250, 'AbsTol', 1e-9);
            tc.verifyEqual(nnz(v.yb > 1e-9), 1);
        end

        function phaseReadsTonePhase(tc)
            p = FftCoreTest.tone(125);  p.tones.phase_deg = 60;
            s = core.fft.simulate(p);
            tc.verifyEqual(s.tones.phaseNear_deg, 60, 'AbsTol', 1e-9);
            v = core.fft.spectrumView(s, 'Phase');
            tc.verifyEqual(nnz(~isnan(v.yb)), 1);                        % noise bins masked
        end

        function powerAndPsdScaling(tc)
            % Tone of amplitude A: power view reads A^2/2. White noise: PSD view averages
            % 10log10(2 sigma^2/fs) one-sided, for any window.
            p = FftCoreTest.tone(125);  p.tones.amp = 2;
            v = core.fft.spectrumView(core.fft.simulate(p), 'Power spectrum');
            tc.verifyEqual(v.yb(9), 10*log10(2), 'AbsTol', 1e-9);
            for w = {'Rectangular', 'Blackman-Harris'}
                p = FftCoreTest.tone(125, 'T_s', 4.096, 'noiseOn', true, 'snr_db', 10, 'window', w{1}, 'method', 'FFT');
                p.tones.on = false;
                s = core.fft.simulate(p);
                v = core.fft.spectrumView(s, 'PSD');
                meanPsd = 10*log10(mean(10.^(v.yb(2:end-1)/10)));
                tc.verifyEqual(meanPsd, s.noiseFloor.psd_dbHz, 'AbsTol', 0.3, w{1});
            end
        end

        function samplingFollowsTandFs(tc)
            % N = round(T fs); record length and bin spacing follow
            p = core.fft.defaultParams();  p.T_s = 0.1;  p.fs_hz = 2000;
            [p, d] = core.fft.validateParams(p);
            tc.verifyEqual(p.N, 200);
            tc.verifyEqual(d.T, 0.1, 'AbsTol', 1e-15);
            tc.verifyEqual(d.df, 10, 'AbsTol', 1e-12);              % 1/T
        end

        function bankOnTheFftGridEqualsTheFft(tc)
            % A bank with spacing fs/N over 0 ... fs - fs/N is exactly the DFT the FFT computes
            p = FftCoreTest.tone(8.5 * 1000/64, 'noiseOn', true, 'window', 'Hann');
            p.bankMin_hz = 0;  p.bankMax_hz = 1000 - 1000/64;  p.bankStep_hz = 1000/64;
            s = core.fft.simulate(p);
            tc.verifyEqual(s.der.M, 64);
            tc.verifyTrue(s.bank.onFftGrid);
            tc.verifyEqual(s.bank.Y, s.X, 'AbsTol', 1e-10);
            tc.verifyLessThan(s.bank.fftDiff, 1e-10);
        end

        function finerBankEqualsZeroPadding(tc)
            % spacing fs/(4N) gives the same numbers as a 4x zero-padded FFT
            p = FftCoreTest.tone(8.5 * 1000/64);
            p.bankStep_hz = 1000/256;  p.padFactor = 4;
            s = core.fft.simulate(p);
            tc.verifyEqual(s.der.M, 129);
            tc.verifyTrue(s.bank.onFftGrid);
            tc.verifyEqual(s.bank.Y, s.X(1:129), 'AbsTol', 1e-10);
            % and its nearest filter lands on the half-bin tone: no scalloping loss
            tc.verifyGreaterThan(s.tones.lossBank_db, -0.25);
        end

        function coarseBankMissesTheTone(tc)
            % spacing 2 bins with the tone half-way between two filters
            p = FftCoreTest.tone(9 * 1000/64);
            p.bankStep_hz = 2 * 1000/64;
            s = core.fft.simulate(p);
            tc.verifyTrue(s.bank.onFftGrid);                              % every other FFT point
            tc.verifyLessThan(max(abs(s.bank.Y)) / (64/2), 1e-9);       % rectangular: lands on nulls
            v = core.fft.spectrumView(s, 'Magnitude');
            tc.verifyEqual(v.mode, 'bank');
            tc.verifyEqual(numel(v.yb), s.der.M);
        end

        function bankPeaksAtAnyToneFrequency(tc)
            % a bank filter placed exactly on an arbitrary tone reads its amplitude
            f0 = 137.3;
            p = FftCoreTest.tone(f0);  p.tones.amp = 0.7;
            p.bankMin_hz = f0 - 20;  p.bankMax_hz = f0 + 20;  p.bankStep_hz = 0.5;
            p.T_s = 1.024;                                           % long record: image leakage negligible
            s = core.fft.simulate(p);
            [~, m] = min(abs(s.bank.f - f0));
            tc.verifyEqual(2 * abs(s.bank.Y(m)) / s.S1, 0.7, 'RelTol', 1e-3);
            tc.verifyEqual(s.ops.bank, s.der.M * s.der.N);
        end

        function badValuesRejected(tc)
            p = core.fft.defaultParams();
            q = p;  q.T_s = 0.002;  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');   % N = 2
            q = p;  q.window = 'Bogus';  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');
            q = p;  q.tones.amp = -1;  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');
            q = p;  q.T_s = 8.192;  q.padFactor = 256;  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');
            q = p;  q.bankMax_hz = -1;  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');
            q = p;  q.bankStep_hz = 0.001;  tc.verifyError(@() core.fft.validateParams(q), 'fft:badParam');   % > 8192 filters
        end
    end
end
