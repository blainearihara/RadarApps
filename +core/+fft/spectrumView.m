function v = spectrumView(sim, view)
%SPECTRUMVIEW What a spectrum plot shows, for the DFT filter bank or the FFT.
%   v = core.fft.spectrumView(sim, view)
%   view: 'Magnitude' | 'Power spectrum' | 'PSD' | 'Phase' | 'Real & imaginary'
%   (default sim.p.specView). Uses sim.p.method, sides (FFT), freqAxis, ampScale,
%   magDb, phaseMask_db and floor_db.
%
%   Points plotted ("bins"):
%     DFT (filter bank)   one per bank filter f_m, value Y(f_m) = sum x[n]w[n] e^{-j2 pi f_m n/fs}
%     FFT                 one per FFT output k, f = k fs/NFFT, ordered by p.sides
%   Behind them the DTFT (the same sum on a very fine frequency grid), and, in DFT
%   mode, the FFT bins that fall inside the bank's range (for comparison).
%
%   Scalings (S1 = sum w, S2 = sum w^2; for a real signal every frequency strictly
%   between 0 and fs/2 (mod fs) is doubled, because the power is split between +f
%   and -f, except in the two-sided FFT views):
%     Magnitude, Tone amplitude   fac |X| / S1          a tone of amplitude A on a bin reads A
%     Magnitude, Raw              |X|                   as fft() returns it (A N/2 for a real tone)
%     Power spectrum              fac |X|^2 / S1^2      a tone reads A^2/2 (dB re 1)
%     PSD                         fac |X|^2 / (fs S2)   dB/Hz
%     Phase                       angle X (deg), hidden phaseMask_db below the peak
%     Real & imaginary            Re and Im of the scaled X
%   Fields: mode ('bank' | 'fft'), fb/fd/ff (Hz), xb, yb, yb2, xd, yd, yd2, xf, yf
%   (FFT overlay, bank mode), xlim, xlab, ylab, ylim, title, isDb, view.
p = sim.p;  der = sim.der;  fs = p.fs_hz;
if nargin < 2, view = p.specView; end
bankMode = strcmp(p.method, 'DFT (filter bank)');
Nd = numel(sim.Xd);
if bankMode
    fb = sim.bank.f;  Xb = sim.bank.Y;
    % DTFT on a fine grid over the bank's range (the DTFT is periodic in fs)
    nf = min(20000, max(2000, ceil((p.bankMax_hz - p.bankMin_hz) / (fs/Nd))));
    fd = linspace(p.bankMin_hz, p.bankMax_hz, nf).';
    Xd = sim.Xd(mod(round(fd / fs * Nd), Nd) + 1);
    oneS = ~p.complexSig;
    facb = facOf(fb, fs, oneS);  facd = facOf(fd, fs, oneS);
    % FFT points inside the bank range, incl. their periodic copies
    q = floor(p.bankMin_hz / fs) - 1 : ceil(p.bankMax_hz / fs) + 1;
    ff = reshape(sim.fAll + fs * q, [], 1);
    kf = reshape(repmat((1:der.NFFT).', 1, numel(q)), [], 1);
    in = ff >= p.bankMin_hz - 1e-9*fs & ff <= p.bankMax_hz + 1e-9*fs;
    ff = ff(in);  Xf = sim.X(kf(in));  facf = facOf(ff, fs, oneS);
    xl = [p.bankMin_hz, p.bankMax_hz];
else
    NFFT = der.NFFT;
    [kb, ib] = order(NFFT, p.sides);
    [kd, id] = order(Nd, p.sides);
    fb = fs * kb / NFFT;  fd = fs * kd / Nd;
    Xb = sim.X(ib);  Xd = sim.Xd(id);
    facb = sideFactor(kb, NFFT, p.sides);
    facd = sideFactor(kd, Nd, p.sides);
    ff = zeros(0, 1);  Xf = zeros(0, 1);  facf = zeros(0, 1);
    switch p.sides
        case 'One-sided',           xl = [0, fs/2];
        case 'Two-sided (centred)', xl = [-fs/2, fs/2];
        otherwise,                  xl = [0, fs];
    end
end
f2x = @(f) axisMap(f, p.freqAxis, fs, der, bankMode);
if bankMode, mode = 'bank'; else, mode = 'fft'; end
v = struct('mode', mode, 'fb', fb(:), 'fd', fd(:), 'ff', ff(:), ...
    'xb', f2x(fb(:)), 'xd', f2x(fd(:)), 'xf', f2x(ff(:)), 'yb2', [], 'yd2', [], 'yf', zeros(0, 1));
v.xlim = f2x(xl(:)).';
raw = strcmp(p.ampScale, 'Raw |X[k]|');
if raw, sb = ones(size(facb)); sd = ones(size(facd)); sf = ones(size(facf));
else, sb = facb / sim.S1; sd = facd / sim.S1; sf = facf / sim.S1; end
switch view
    case 'Magnitude'
        yb = sb .* abs(Xb);  yd = sd .* abs(Xd);  yf = sf .* abs(Xf);
        if raw, ylab = '|X|'; else, ylab = 'Amplitude (a tone of A reads A)'; end
        if p.magDb
            yb = db20(yb);  yd = db20(yd);  yf = db20(yf);
            if raw, ylab = '20 log_{10}|X| (dB)'; else, ylab = 'Amplitude (dB re 1)'; end
            ylim = dbLim(max([yb; yd]), p.floor_db);
        else
            ylim = [0, 1.1 * max([yb; yd; eps])];
        end
        tl = 'Magnitude';
    case 'Power spectrum'
        if raw, c = {1, 1, 1}; ylab = '|X|^2 (dB)';
        else, c = {facb / sim.S1^2, facd / sim.S1^2, facf / sim.S1^2}; ylab = 'Power (dB re 1; a tone reads A^2/2)'; end
        yb = db10(c{1} .* abs(Xb).^2);  yd = db10(c{2} .* abs(Xd).^2);  yf = db10(c{3} .* abs(Xf).^2);
        ylim = dbLim(max([yb; yd]), p.floor_db);
        tl = 'Power spectrum';
    case 'PSD'
        yb = db10(facb .* abs(Xb).^2 / (fs * sim.S2));
        yd = db10(facd .* abs(Xd).^2 / (fs * sim.S2));
        yf = db10(facf .* abs(Xf).^2 / (fs * sim.S2));
        ylab = 'Power spectral density (dB/Hz)';
        ylim = dbLim(max([yb; yd]), p.floor_db);
        tl = 'Power spectral density';
    case 'Phase'
        thr = max([abs(sim.X); abs(Xb)]) * 10^(-p.phaseMask_db/20);
        yb = angle(Xb) * 180/pi;  yb(abs(Xb) < thr) = NaN;
        yd = angle(Xd) * 180/pi;  yd(abs(Xd) < thr) = NaN;
        yf = angle(Xf) * 180/pi;  yf(abs(Xf) < thr) = NaN;
        ylab = 'Phase (deg)';
        ylim = [-200 200];
        tl = sprintf('Phase (points more than %g dB below the peak hidden)', p.phaseMask_db);
    case 'Real & imaginary'
        yb = sb .* real(Xb);  v.yb2 = sb .* imag(Xb);
        yd = sd .* real(Xd);  v.yd2 = sd .* imag(Xd);
        yf = sf .* real(Xf);
        if raw, ylab = 'Re / Im of X'; else, ylab = 'Re / Im (tone-amplitude scale)'; end
        m = 1.1 * max([abs(yb); abs(v.yb2); abs(yd); abs(v.yd2); eps]);
        ylim = [-m m];
        tl = 'Real and imaginary parts';
    otherwise
        error('fft:badParam', 'Unknown view "%s"', view);
end
v.yb = yb(:);  v.yd = yd(:);  v.yf = yf(:);
switch p.freqAxis
    case 'Hz'
        v.xlab = 'Frequency f (Hz)';
    case 'Bin k'
        if bankMode
            v.xlab = sprintf('f / \\Deltaf  (DFT bin units, \\Deltaf = f_s/N = %.4g Hz)', der.df);
        else
            v.xlab = sprintf('Bin k   (f = k f_s / N_{FFT} = k \\times %.4g Hz)', der.dfDisp);
        end
    case 'Cycles/sample'
        v.xlab = 'Normalized frequency f / f_s (cycles per sample)';
end
v.ylab = ylab;  v.ylim = ylim;  v.title = tl;  v.view = view;
v.isDb = any(strcmp(view, {'Power spectrum', 'PSD'})) || (strcmp(view, 'Magnitude') && p.magDb);
end

function y = db20(y), y = 20*log10(max(y, realmin)); end
function y = db10(y), y = 10*log10(max(y, realmin)); end

function fac = facOf(f, fs, oneSided)
% x2 for a real signal at frequencies strictly between 0 and fs/2 (mod fs, either sign)
fac = ones(size(f));
if ~oneSided, return, end
g = abs(mod(f + fs/2, fs) - fs/2);          % folded to [0, fs/2]
fac(g > 1e-9*fs & abs(g - fs/2) > 1e-9*fs) = 2;
end

function [k, idx] = order(M, sides)
% FFT indices shown, in plotting order (signed index k).
switch sides
    case 'One-sided',           k = (0:floor(M/2)).';
    case 'Two-sided (centred)', k = ((0:M-1) - floor(M/2)).';
    otherwise,                  k = (0:M-1).';
end
idx = mod(k, M) + 1;
end

function fac = sideFactor(k, M, sides)
fac = ones(size(k));
if strcmp(sides, 'One-sided')
    fac(k > 0 & ~(mod(M, 2) == 0 & k == M/2)) = 2;
end
end

function x = axisMap(f, ax, fs, der, bankMode)
switch ax
    case 'Hz',            x = f;
    case 'Bin k'
        if bankMode, x = f / der.df; else, x = f / der.dfDisp; end
    case 'Cycles/sample', x = f / fs;
end
end

function yl = dbLim(top, range)
top = 10 * ceil((top + 3) / 10);
yl = [top - range, top];
end
