function scene = buildEchoes(p, wf)
%BUILDECHOES  Received baseband signal over one PRI (periodic, length N_PRI).
%   scene = core.buildEchoes(p, wf)
%
%   x(t) = sum_k a_k e^{j phi_k} e^{j 2 pi f_dk t} s_tx(t - t_k) + n(t),  0 <= t < PRI
%   - t_k is snapped to the sample grid: n_k = round(t_k*fs). Delays past the PRI end wrap
%     (circular index mod N_PRI), modelling a pulse train: range ambiguity.
%   - f_dk = p.fd_hz + target fd_hz. The Doppler phase uses time continuous along the echo
%     (t = (n_k + m)*dt), so a wrapped echo stays a single smooth echo.
%   - Noise: complex AWGN, variance sigma^2 = 10^(-snr_db/10). A 0 dB target has per-sample
%     power |a s|^2 = 1, so snr_db is the input (per-pulse, pre-compression) SNR.
%   - Eclipse: samples in [0, T + t_rec) are zeroed (signal and noise) before filtering.
%
%   Fields: t_s, x (into the filter), x_clean (noise-free, after blanking), x_sig (noise-free,
%   no blanking), noise, mask (true = receiving), sigma2, tgt (per-target info), der.
[p, der] = core.validateParams(p);
c  = 299792458;
N  = der.N_PRI;  NT = der.N_T;  fs = der.fs_hz;
m  = (0:NT-1).';
mask = true(N, 1);
if p.eclipseOn, mask(1:der.N_blank) = false; end

x_sig = zeros(N, 1);
K = numel(p.targets);
tgt = struct('n_k', cell(1,K), 'delay_s', [], 'delayWrapped_s', [], 'range_m', [], ...
    'wrapped', [], 'a', [], 'fd_hz', [], 'eclFrac', [], 'eclLoss_db', [], 'inSNR_db', [], 'peakAlone', [], ...
    'peakShift_s', [], 'peakDelay_s', []);
nfft = 2^nextpow2(2*NT);
Rf = conj(fft(wf.s_ref, nfft));
lagOf = [0:nfft/2-1, -nfft/2:-1].';                % circular index -> lag (samples)
for k = 1:K
    tk  = p.targets(k);
    nk  = round(tk.delay_s * fs);                 % integer-sample delay (may exceed N)
    a   = 10^(tk.amp_db / 20);
    fd  = p.fd_hz + tk.fd_hz;
    idx = mod(nk + m, N) + 1;                     % circular placement (wrap)
    e   = a * exp(1j*deg2rad(tk.phase_deg)) * exp(1j*2*pi*fd*(nk + m)/fs) .* wf.s_tx;
    x_sig(idx) = x_sig(idx) + e;
    Et = sum(abs(e).^2);  Eb = sum(abs(e(~mask(idx))).^2);   % total / blanked energy
    tgt(k).n_k            = mod(nk, N);
    tgt(k).delay_s        = nk / fs;
    tgt(k).delayWrapped_s = mod(nk, N) / fs;
    tgt(k).range_m        = c * (nk / fs) / 2;
    tgt(k).wrapped        = (nk + NT) > N;        % echo crosses or starts past the PRI end
    tgt(k).a              = a;
    tgt(k).fd_hz          = fd;
    tgt(k).eclFrac        = Eb / Et;              % fraction of echo energy lost to blanking
    tgt(k).eclLoss_db     = 10*log10(max(1 - Eb/Et, realmin));
    tgt(k).inSNR_db       = p.snr_db + tk.amp_db;
    % noise-free filter output of this echo alone at its own lag (after blanking):
    % sum_j e[j] r*[j] dt. Includes window, eclipse and Doppler mismatch effects.
    tgt(k).peakAlone      = sum(e .* mask(idx) .* conj(wf.s_ref)) / fs;
    % where this echo's output actually peaks (noise-free, alone, after blanking). With
    % Doppler the peak moves off the true delay (range-Doppler coupling: LFM/NLFM shift).
    [tgt(k).peakShift_s] = peakOffset(e .* mask(idx), Rf, lagOf, nfft, fs);
    tgt(k).peakDelay_s    = mod(tgt(k).n_k / fs + tgt(k).peakShift_s, N / fs);
end
sigma2 = 10^(-p.snr_db / 10);
if p.noiseOn
    rs = RandStream('mt19937ar', 'Seed', p.seed);
    noise = sqrt(sigma2/2) * (randn(rs, N, 1) + 1j*randn(rs, N, 1));
else
    noise = zeros(N, 1);
end
scene = struct('t_s', (0:N-1).'/fs, 'x', (x_sig + noise) .* mask, 'x_clean', x_sig .* mask, ...
    'x_sig', x_sig, 'noise', noise, 'mask', mask, 'sigma2', sigma2, 'tgt', tgt, 'der', der);
end

function sh = peakOffset(em, Rf, lagOf, nfft, fs)
% Lag of max |y| for one echo, y(l) = sum_j em[j+l] r*[j], refined by a parabola through the
% three samples around the max (sub-sample). Returns NaN for a fully blanked echo.
y = abs(ifft(fft(em, nfft) .* Rf));
[ym, i] = max(y);
if ym == 0, sh = NaN; return; end
a = y(mod(i-2, nfft) + 1);  b = ym;  c = y(mod(i, nfft) + 1);
den = a - 2*b + c;
if den < 0, d = 0.5 * (a - c) / den; else, d = 0; end
sh = (lagOf(i) + d) / fs;
end
