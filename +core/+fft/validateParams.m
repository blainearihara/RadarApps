function [p, der] = validateParams(p)
%VALIDATEPARAMS Check FFT Explorer parameters and compute derived values.
%   [p, der] = core.fft.validateParams(p) errors (identifier 'fft:badParam') on any
%   out-of-range value; integers are rounded. der holds N, NFFT, dt, T, df (bin
%   spacing of the record, fs/N), dfDisp (spacing of the FFT points, fs/NFFT), nyq,
%   sidesForced (true when a complex signal forced a two-sided view), M and bankF
%   (number and frequencies of the DFT bank filters). p.N = round(T fs) is derived.
s = core.fft.paramSchema();
d = core.fft.defaultParams();
for k = 1:numel(s)
    n = s(k).name;
    if ~isfield(p, n), p.(n) = d.(n); end
    v = p.(n);
    if ~isempty(s(k).choices)
        if ~(ischar(v) || isstring(v)) || ~any(strcmp(char(v), s(k).choices))
            error('fft:badParam', '%s must be one of: %s', n, strjoin(s(k).choices, ', '));
        end
        p.(n) = char(v);
    elseif islogical(s(k).default)
        if ~(isscalar(v) && (islogical(v) || isnumeric(v)))
            error('fft:badParam', '%s must be true/false', n);
        end
        p.(n) = logical(v);
    else
        if ~(isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v))
            error('fft:badParam', '%s must be a finite real scalar', n);
        end
        if v < s(k).min || v > s(k).max
            error('fft:badParam', '%s = %g is outside [%g, %g] %s', n, v, s(k).min, s(k).max, s(k).unit);
        end
    end
end
for n = {'padFactor', 'kSel', 'mSel', 'fftStage', 'seed'}
    p.(n{1}) = round(p.(n{1}));
end
% the record: N = T fs samples (T is rounded to whole samples)
p.N = round(p.T_s * p.fs_hz);
if p.N < 4 || p.N > 8192
    error('fft:badParam', 'N = T f_s = %d samples is outside [4, 8192]: change T or f_s', p.N);
end
if p.N * p.padFactor > 2^20
    error('fft:badParam', 'NFFT = N x padding = %d is larger than 2^20', p.N * p.padFactor);
end

% ---- tones
if ~isfield(p, 'tones'), p.tones = d.tones; end
tn = p.tones;
if isempty(tn), tn = core.fft.makeTones([], [], []); end
if numel(tn) > 8, error('fft:badParam', 'At most 8 tones'); end
for k = 1:numel(tn)
    t = tn(k);
    if ~all(isfinite([t.freq_hz t.amp t.phase_deg])) || ~isreal(t.freq_hz)
        error('fft:badParam', 'Tone %d: frequency, amplitude and phase must be finite', k);
    end
    if t.amp < 0, error('fft:badParam', 'Tone %d: amplitude must be >= 0', k); end
    if abs(t.freq_hz) > 1e3 * p.fs_hz, error('fft:badParam', 'Tone %d: |f| must be <= 1000 fs', k); end
    tn(k).on = logical(t.on);
end
p.tones = tn;

% ---- derived
der = struct();
der.N = p.N;
der.NFFT = p.N * p.padFactor;
der.dt = 1 / p.fs_hz;
der.T = p.N / p.fs_hz;               % record length actually used (T rounded to whole samples)
der.df = p.fs_hz / p.N;              % bin spacing of the record = 1/T
der.dfDisp = p.fs_hz / der.NFFT;     % spacing of the FFT output points (finer when padded)
der.nyq = p.fs_hz / 2;
der.sidesForced = false;
if p.complexSig && strcmp(p.sides, 'One-sided')
    p.sides = 'Two-sided (centred)';   % a complex signal has no conjugate symmetry
    der.sidesForced = true;
end
p.kSel = min(p.kSel, der.NFFT - 1);

% ---- DFT filter bank: f_m = fmin + m * step, m = 0 ... M-1
span = p.bankMax_hz - p.bankMin_hz;
if span <= 0, error('fft:badParam', 'The bank''s upper frequency must be above its lower frequency'); end
M = floor(span / p.bankStep_hz + 1e-9) + 1;
if M > 8192, error('fft:badParam', 'The bank would have %d filters (at most 8192): widen the spacing', M); end
if M * p.N > 6e7, error('fft:badParam', 'Bank too large: M x N = %d x %d multiplies', M, p.N); end
der.M = M;
der.bankF = p.bankMin_hz + (0:M-1).' * p.bankStep_hz;
p.mSel = min(p.mSel, M - 1);
end
