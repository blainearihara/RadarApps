%FFTDOCNUMBERS  Every number quoted in docs/guides/FFTExplorer_Guide.md, from the app's core.
%   Runs each FFT Explorer preset through core.fft.simulate exactly as the app does
%   (core.fft.defaultParams + FFTExplorer.preset) and logs the figures to out/fftdocnumbers.txt.
root = fullfile(fileparts(mfilename('fullpath')), '..');
run(fullfile(root, 'setupPaths.m'));
logf = fullfile(root, 'out', 'fftdocnumbers.txt');
if ~isfolder(fileparts(logf)), mkdir(fileparts(logf)); end
fid = fopen(logf, 'w');  cleanup = onCleanup(@() fclose(fid));
say = @(varargin) fprintf(fid, [varargin{1} '\n'], varargin{2:end});
db = @(x) 20*log10(max(abs(x), 1e-300));

% ---- defaults
o = run1('Tone on a bin (bin 8)');
d = o.der;
say('== Defaults');
say('fs %g Hz, T %g ms, N %d, df %g Hz, dt %g ms, NFFT %d, M %d filters %g..%g Hz step %g Hz', ...
    o.p.fs_hz, d.T*1e3, d.N, d.df, 1e3/o.p.fs_hz, d.NFFT, d.M, o.bank.f(1), o.bank.f(end), o.p.bankStep_hz);
say('window %s, method %s, tone %g Hz amp %g', o.p.window, o.p.method, o.p.tones(1).freq_hz, o.p.tones(1).amp);
say('S1 %g  S2 %g', o.S1, o.S2);
X = o.X;  amp = 2*abs(X(1:d.N/2+1))/o.S1;
say('tone on bin 8: |X[8]| raw %.6g, amplitude read %.6f, max other bin amp %.2e', abs(X(9)), amp(9), max(amp([1:8 10:end])));
say('bank on grid: onFftGrid %d, max|bank-FFT| %.2e', o.bank.onFftGrid, o.bank.fftDiff);
say('ops: DFT N^2 %d, FFT (N/2)log2N %d, bank M*N %d, ratio DFT/FFT %.1f', o.ops.dft, o.ops.fft, o.ops.bank, o.ops.dft/o.ops.fft);
for Nn = [8 64 1024 4096]
    say('  N=%5d: N^2 %9d  (N/2)log2N %6d  ratio %.0f', Nn, Nn^2, Nn/2*log2(Nn), Nn^2/(Nn/2*log2(Nn)));
end
say('parseval time %.6g freq %.6g', o.parseval.time, o.parseval.freq);

% ---- bank presets
o = run1('DFT bank on the FFT grid');
say('== DFT bank on the FFT grid: M %d, %g..%g Hz, onGrid %d, max|bank-FFT| %.2e', o.der.M, o.bank.f(1), o.bank.f(end), o.bank.onFftGrid, o.bank.fftDiff);
mirr = max(abs(o.bank.Y(2:32) - conj(o.bank.Y(64:-1:34))));
say('  mirror: max|Y(m) - conj(Y(N-m))| %.2e (real signal)', mirr);
o = run1('Finer bank = zero padding');
pad = fft(o.xw, 4*o.der.N);  r = round(o.bank.f / (o.p.fs_hz/(4*o.der.N)));
say('== Finer bank: M %d, step %g Hz; max|bank - 4x padded FFT| %.2e; tone %.4g Hz read %.4f', o.der.M, o.p.bankStep_hz, max(abs(o.bank.Y - pad(r+1))), o.tones(1).freq_hz, o.tones(1).ampBank);
o = run1('Coarse bank: filters miss the tone');
ab = 2*abs(o.bank.Y)/o.S1;
say('== Coarse bank: tone %.4g Hz, step %g Hz, M %d, max filter amp %.2e (%.1f dB); DTFT peak amp %.4f', o.tones(1).freq_hz, o.p.bankStep_hz, o.der.M, max(ab), db(max(ab)), o.tones(1).ampPeak);
o = run1('Zoom: narrow band, fine spacing');
say('== Zoom: M %d filters %g..%g Hz step %g; tone %.4f Hz; nearest filter %.2f Hz reads %.4f (%.2f dB); FFT nearest bin %.4g Hz reads %.4f (%.2f dB)', ...
    o.der.M, o.bank.f(1), o.bank.f(end), o.p.bankStep_hz, o.tones(1).freq_hz, o.tones(1).fBank_hz, o.tones(1).ampBank, o.tones(1).lossBank_db, o.tones(1).fNear_hz, o.tones(1).ampNear, o.tones(1).lossNear_db);
say('  bank cost M*N %d vs FFT %d', o.ops.bank, o.ops.fft);

% ---- leakage and windows
o = run1('Tone between bins: leakage');
a = 2*abs(o.X(1:33))/o.S1;
say('== Leakage (rect): tone %.4g Hz = bin %.2f; bins 8,9 read %.4f %.4f (%.2f dB); bins 7,10 %.2f %.2f dB; bin 0 %.1f dB, bin 32 %.1f dB; lossNear %.2f dB; DTFT peak amp %.4f', ...
    o.tones(1).freq_hz, o.tones(1).binRes, a(9), a(10), db(a(9)), db(a(8)), db(a(11)), db(a(1)), db(a(33)), o.tones(1).lossNear_db, o.tones(1).ampPeak);
nAbove40 = nnz(db(a) > -40);  say('  bins within 40 dB of 1 V: %d of 33', nAbove40);
o = run1('Leakage tamed by a Hann window');
a = 2*abs(o.X(1:33))/o.S1;
say('== Hann: bins 8,9 %.2f dB; bins 7,10 %.2f %.2f dB; bin 4 %.1f dB, bin 0 %.1f dB, bin 32 %.1f dB; lossNear %.2f dB; bins within 40 dB: %d', ...
    db(a(9)), db(a(8)), db(a(11)), db(a(5)), db(a(1)), db(a(33)), o.tones(1).lossNear_db, nnz(db(a) > -40));
say('== Window metrics (N = 64)');
wins = {'Rectangular','Hann','Hamming','Blackman','Blackman-Harris','Flat top','Kaiser','Chebyshev'};
p0 = core.fft.defaultParams();
for k = 1:numel(wins)
    m = core.fft.windowMetrics(core.fft.window(wins{k}, 64, p0));
    say('  %-16s CG %.3f (%.2f dB)  ENBW %.3f bins (%.2f dB)  scallop %.2f dB  worst %.2f dB  PSLL %.1f dB  -3dB %.2f  -6dB %.2f  null %.2f bins', ...
        wins{k}, m.cg, m.cg_db, m.enbw, m.enbw_db, m.scallop_db, m.worstLoss_db, m.psll_db, m.w3_bins, m.w6_bins, m.null_bins);
end
say('  (Kaiser beta %g, Chebyshev %g dB)', p0.kaiserBeta, p0.chebSll_db);

% ---- resolution
for wn = {'Rectangular','Hann'}
    o = run1('Two close tones: resolution', struct('window', wn{1}));
    f = o.fd;  Ad = 2*abs(o.Xd)/o.S1;
    pk = @(fc) max(Ad(abs(f - fc) < 0.3*o.der.df));
    f1 = o.tones(1).freq_hz;  f2 = o.tones(2).freq_hz;
    sel = f > f1 & f < f2;  dip = min(Ad(sel));
    say('== Two tones %.4g & %.4g Hz (%.2f bins apart), %s: DTFT peaks %.3f %.3f, dip %.3f -> %.1f dB below the lower peak', ...
        f1, f2, (f2-f1)/o.der.df, wn{1}, pk(f1), pk(f2), dip, db(dip/min(pk(f1),pk(f2))));
end
for wn = {'Rectangular','Hann','Blackman-Harris'}
    o = run1('Strong + weak tone: dynamic range', struct('window', wn{1}));
    ow = run1('Strong + weak tone: dynamic range', struct('window', wn{1}, 'tones', core.fft.makeTones(o.tones(1).freq_hz, 1, 0)));
    a1 = 2*abs(ow.X(1:33))/ow.S1;  a2 = 2*abs(o.X(1:33))/o.S1;
    say('== Strong+weak %s: weak %.4g Hz (bin %.1f) at %.0f dB; strong alone in bins 20,21: %.1f %.1f dB; with the weak tone: %.1f %.1f dB', ...
        wn{1}, o.tones(2).freq_hz, o.tones(2).binRes, db(o.p.tones(2).amp), db(a1(21)), db(a1(22)), db(a2(21)), db(a2(22)));
end
o = run1('FFT zero padding: finer grid, same resolution');
say('== FFT zero pad x%d: NFFT %d, point spacing %.4g Hz, resolution 1/T = %.4g Hz; nearest point %.4g Hz reads %.4f (%.2f dB)', ...
    o.p.padFactor, o.der.NFFT, o.der.dfDisp, o.der.df, o.tones(1).fNear_hz, o.tones(1).ampNear, o.tones(1).lossNear_db);

% ---- aliasing, real vs complex
o = run1('Aliasing: 700 Hz sampled at 1 kHz');
x300 = cos(2*pi*300*o.t);
say('== Aliasing: N %d, df %g Hz; 700 Hz -> alias %g Hz (bin %g); max|x700 - x300| %.2e; Nyquist %g Hz', ...
    o.der.N, o.der.df, o.tones(1).alias_hz, o.tones(1).binRes, max(abs(o.xClean - x300)), o.p.fs_hz/2);
o = run1('Square wave: odd harmonics');
say('== Square wave: f0 %.4g Hz; harmonics read:', o.tones(1).freq_hz);
for k = 1:numel(o.tones)
    say('  n=%2d  %.4g Hz  amp %.4f (4/(pi n) = %.4f)  read %.4f', 2*k-1, o.tones(k).freq_hz, o.p.tones(k).amp, 4/(pi*(2*k-1)), o.tones(k).ampNear);
end
o = run1('Complex exponentials: no mirror image');
X = o.X;  N = o.der.N;  k = @(fq) mod(round(fq/o.der.df), N) + 1;
say('== Complex: |X| at +125 %.4g, -125 %.2e, -250 %.4g, +250 %.2e (S1 = %g)', abs(X(k(125))), abs(X(k(-125))), abs(X(k(-250))), abs(X(k(250))), o.S1);
o = run1('Real tone: mirror image at -f');
X = o.X;
say('== Real: |X| at +125 %.4g, -125 %.4g; phases %.1f %.1f deg', abs(X(k(125))), abs(X(k(-125))), angle(X(k(125)))*180/pi, angle(X(k(-125)))*180/pi);

% ---- noise, phase, DC
o = run1('Weak tone in noise: processing gain');
kt = round(125/o.der.df) + 1;  Pn = 2*abs(o.X([2:kt-9, kt+11:o.der.N/2])).^2/o.S1^2;
say('== Processing gain: N %d, T %g s, %s, tone amp %g, sigma^2 %.4g; per-sample SNR of the tone %.1f dB', ...
    o.der.N, o.der.T, o.p.window, o.p.tones(1).amp, o.sigma2, 10*log10(o.p.tones(1).amp^2/2/o.sigma2));
say('  readout gain 10log10(N/ENBW) %.2f dB; real one-sided tone-over-floor gain 10log10(N/(2 ENBW)) %.2f dB', o.noiseFloor.procGain_db, 10*log10(o.der.N/(2*o.win.enbw)));
say('  one-sided power: tone A^2/2 = %.2f dB, tone bin this realization %.2f dB; floor expected %.2f dB, measured mean %.2f dB (std %.1f dB); PSD floor %.1f dB/Hz', ...
    10*log10(o.p.tones(1).amp^2/2), 10*log10(2*abs(o.X(kt))^2/o.S1^2), o.noiseFloor.power_db, 10*log10(mean(Pn)), std(10*log10(Pn)), o.noiseFloor.psd_dbHz);
o = run1('Phase of a tone (60 deg)');
say('== Phase: bin 8 phase %.2f deg, amp %.4f', o.tones(1).phaseNear_deg, o.tones(1).ampNear);
o2 = run1('Phase of a tone (60 deg)', struct('tones', core.fft.makeTones(8.5*1000/64, 1, 60)));
say('  same tone at 8.5 bins (rect): bin 8 phase %.2f deg', angle(o2.X(9))*180/pi);
o = run1('DC offset: bin 0');
say('== DC: X[0] %.4g, S1 %g -> reads %.4f (bin 0 not doubled); tone bin 8 %.4f', real(o.X(1)), o.S1, abs(o.X(1))/o.S1, o.tones(1).ampNear);
say('done');

function o = run1(name, extra)
% Simulate a preset exactly as FFTExplorer.applyPreset does, plus optional overrides.
[s, ok] = FFTExplorer.preset(name);
assert(ok, 'unknown preset %s', name);
p = core.fft.defaultParams();
f = fieldnames(s);
for k = 1:numel(f), p.(f{k}) = s.(f{k}); end
if nargin > 1
    f = fieldnames(extra);
    for k = 1:numel(f), p.(f{k}) = extra.(f{k}); end
end
o = core.fft.simulate(p);
end
