function sim = simulate(p)
%SIMULATE Build the sampled signal, window it and take its FFT (FFT Explorer core).
%   sim = core.fft.simulate(p)
%
%   Signal (n = 0..N-1, t = n/fs):
%     real:    x[n] = dc + sum_i A_i cos(2 pi f_i t + phi_i) + noise
%     complex: x[n] = dc + sum_i A_i exp(j(2 pi f_i t + phi_i)) + noise
%   Noise: white Gaussian, variance sigma^2 = P1 / 10^(snr_db/10), where P1 is the
%   power of a unit-amplitude tone (1/2 real, 1 complex). Complex noise is circular.
%
%   Spectrum: X[k] = sum_n w[n] x[n] e^{-j 2 pi k n / NFFT}, k = 0..NFFT-1, i.e.
%   fft(x.*w, NFFT): the N windowed samples followed by NFFT-N zeros. The DTFT
%   (what the FFT samples) is the same sum on a much finer frequency grid.
%
%   Fields: p, der, t, x, xClean, noise, sigma2, w, xw, X, fAll, Xd, fd, S1, S2,
%   win (core.fft.windowMetrics), bank (DFT filter bank: f, Y, onFftGrid, fftDiff),
%   cont (continuous signal for display), tones (per-tone measurements, FFT and
%   bank), parseval, ops, noiseFloor.
[p, der] = core.fft.validateParams(p);
fs = p.fs_hz;  N = der.N;  NFFT = der.NFFT;
n = (0:N-1).';
t = n / fs;

sim = struct('p', p, 'der', der, 't', t);
sim.xClean = signalAt(p, t);
if p.complexSig, P1 = 1; else, P1 = 0.5; end
sim.sigma2 = P1 / 10^(p.snr_db / 10);
if p.noiseOn
    rs = RandStream('mt19937ar', 'Seed', p.seed);
    if p.complexSig
        sim.noise = sqrt(sim.sigma2/2) * (randn(rs, N, 1) + 1j*randn(rs, N, 1));
    else
        sim.noise = sqrt(sim.sigma2) * randn(rs, N, 1);
    end
else
    sim.noise = zeros(N, 1);
end
sim.x = sim.xClean + sim.noise;

% ---- window and FFT
sim.w = core.fft.window(p.window, N, p);
sim.xw = sim.x .* sim.w;
sim.S1 = sum(sim.w);                     % coherent sum: a tone on a bin gives |X| = A S1 (complex)
sim.S2 = sum(sim.w.^2);                  % noise: E|X|^2 = sigma^2 S2
sim.X = fft(sim.xw, NFFT);
sim.fAll = (0:NFFT-1).' * fs / NFFT;
Nd = min(2^19, max(NFFT, 2^nextpow2(32*N)));
sim.Xd = fft(sim.xw, Nd);                % DTFT on a fine grid
sim.fd = (0:Nd-1).' * fs / Nd;
sim.win = core.fft.windowMetrics(sim.w);

% ---- DFT filter bank, and how it compares with the FFT grid
sim.bank = struct('f', der.bankF, 'Y', core.fft.filterBank(sim.xw, fs, der.bankF));
r = der.bankF / der.dfDisp;                       % filter positions in FFT-point units
sim.bank.onFftGrid = all(abs(r - round(r)) < 1e-6);
if sim.bank.onFftGrid
    sim.bank.fftDiff = max(abs(sim.bank.Y - sim.X(mod(round(r), NFFT) + 1)));
else
    sim.bank.fftDiff = NaN;
end

% ---- continuous-time signal for display: three record lengths, [-T, 2T)
fmax = max([0, abs([p.tones([p.tones.on]).freq_hz])]);
pps = max(8, ceil(16 * fmax / fs));      % display points per sample
M = min(200000, 3 * N * pps);
if N <= 4096
    tc = linspace(-der.T, 2*der.T, M + 1).';  tc(end) = [];
    sim.cont = struct('t', tc, 'x', signalAt(p, tc));
else
    sim.cont = struct('t', zeros(0, 1), 'x', zeros(0, 1));
end

% ---- per-tone measurements
oneSided = ~p.complexSig;
tn = p.tones;  K = numel(tn);
T = struct('freq_hz', cell(1, K), 'alias_hz', [], 'aliased', [], 'binRes', [], 'kNear', [], ...
    'fNear_hz', [], 'ampNear', [], 'lossNear_db', [], 'phaseNear_deg', [], 'fPeak_hz', [], 'ampPeak', [], ...
    'mNear', [], 'fBank_hz', [], 'ampBank', [], 'lossBank_db', [], 'phaseBank_deg', []);
for k = 1:K
    f = tn(k).freq_hz;
    if p.complexSig
        fa = mod(f + fs/2, fs) - fs/2;   % folds into [-fs/2, fs/2)
    else
        fa = mod(f, fs);
        if fa > fs/2, fa = fs - fa; end  % folds into [0, fs/2]
    end
    T(k).freq_hz = f;
    T(k).alias_hz = fa;
    T(k).aliased = abs(fa - f) > 1e-9 * fs;
    T(k).binRes = fa / der.df;
    kk = mod(round(fa / der.dfDisp), NFFT);
    fac = 1 + (oneSided && kk ~= 0 && ~(mod(NFFT, 2) == 0 && kk == NFFT/2));
    T(k).kNear = kk;
    T(k).fNear_hz = kk * der.dfDisp;
    T(k).ampNear = fac * abs(sim.X(kk + 1)) / sim.S1;
    T(k).lossNear_db = 20*log10(max(T(k).ampNear, 1e-300) / max(tn(k).amp, 1e-300));
    T(k).phaseNear_deg = angle(sim.X(kk + 1)) * 180/pi;
    % DTFT peak within half a resolution bin of the true (aliased) frequency
    fdS = sim.fd;  if p.complexSig, fdS(fdS >= fs/2) = fdS(fdS >= fs/2) - fs; end
    sel = abs(fdS - fa) <= 0.5 * der.df;
    if any(sel)
        idx = find(sel);
        [a, j] = max(abs(sim.Xd(idx)));
        T(k).fPeak_hz = fdS(idx(j));
        T(k).ampPeak = fac * a / sim.S1;
    else
        T(k).fPeak_hz = NaN;  T(k).ampPeak = NaN;
    end
    % nearest DFT-bank filter to the tone (or to one of its aliases / its image)
    if p.complexSig, cand = fa + fs*(-2:2); else, cand = [fa + fs*(-2:2), -fa + fs*(-2:2)]; end
    [dmin, im] = min(abs(der.bankF(:) - cand), [], 1);
    [~, j] = min(dmin);
    m = im(j);
    fm = der.bankF(m);  fw = mod(fm, fs);
    facb = 1 + (oneSided && fw > 1e-9*fs && abs(fw - fs/2) > 1e-9*fs);
    T(k).mNear = m - 1;
    T(k).fBank_hz = fm;
    T(k).ampBank = facb * abs(sim.bank.Y(m)) / sim.S1;
    T(k).lossBank_db = 20*log10(max(T(k).ampBank, 1e-300) / max(tn(k).amp, 1e-300));
    T(k).phaseBank_deg = angle(sim.bank.Y(m)) * 180/pi;
    if ~tn(k).on
        [T(k).ampNear, T(k).lossNear_db, T(k).ampPeak, T(k).ampBank, T(k).lossBank_db] = deal(NaN);
    end
end
sim.tones = T;

% ---- bookkeeping a student can check
sim.parseval = struct('time', sum(abs(sim.xw).^2), 'freq', sum(abs(sim.X).^2) / NFFT);
sim.ops = struct('dft', N^2, 'fft', NaN, 'pow2', mod(log2(NFFT), 1) == 0, 'bank', der.M * N);
if sim.ops.pow2, sim.ops.fft = NFFT/2 * log2(NFFT); end
% noise floor (expected) in the Power-spectrum and PSD views, one-sided for real signals
fac = 1 + oneSided;
sim.noiseFloor = struct('power_db', 10*log10(fac * sim.sigma2 * sim.S2 / sim.S1^2), ...
    'psd_dbHz', 10*log10(fac * sim.sigma2 / fs), ...
    'procGain_db', 10*log10(N / sim.win.enbw));
end

function x = signalAt(p, t)
% Noise-free signal at times t (column).
x = p.dc * ones(size(t));
if p.complexSig, x = complex(x); end
for k = 1:numel(p.tones)
    tk = p.tones(k);
    if ~tk.on, continue, end
    arg = 2*pi*tk.freq_hz*t + tk.phase_deg*pi/180;
    if p.complexSig
        x = x + tk.amp * exp(1j*arg);
    else
        x = x + tk.amp * cos(arg);
    end
end
end
