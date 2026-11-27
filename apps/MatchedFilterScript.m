%% MatchedFilterScript - the math under Matched-Filter Explorer, step by step
% Bare-bones companion to MatchedFilterExplorer. Each section computes one idea into
% plainly named variables: set a breakpoint on any line (or run section by section)
% and inspect the data. Defaults match the app: GetParams look 1 (PRF 820 Hz, duty
% 0.15, B = 0.5 MHz), LFM up-chirp, fs = 8 B, one 0 dB target at 40% of the PRI.
clear; close all;

%% 0. Parameters (change these, then re-run)
c      = 299792458;            % speed of light (m/s)
B      = 0.5e6;                % sweep bandwidth (Hz)
osf    = 8;                    % oversampling: fs = osf * B
duty   = 0.15;                 % duty factor d = T / PRI
PRF0   = 820;                  % PRF (Hz); pulse width T = d / PRF
wave   = 'LFM';                % 'Rect' | 'LFM' | 'NLFM' | 'Barker13'
nlfmA  = 0.5;  nlfmG = 1.5;    % tangent-NLFM mix a and steepness g (NLFM only)
useWin = 'none';               % 'none' or 'hamming' (applied to the receive reference)
tgtDelay = [488e-6  560e-6];   % target delays t_k = 2 R_k / c (s)
tgtAmpDb = [0       -10];      % target amplitudes (dB re a 0 dB target)
tgtFd    = [0       0];        % target Doppler (Hz)
snr_db   = 0;                  % input SNR per sample of a 0 dB target (dB)
eclipse  = false;              % blank the receiver while transmitting

%% 1. Sampling grid: fs, pulse samples N_T, PRI samples N_PRI
fs   = osf * B;                % sample rate (Hz)
dt   = 1 / fs;                 % sample spacing (s)
NT   = round(duty / PRF0 * fs);% samples per pulse
T    = NT * dt;                % pulse width, snapped to whole samples
NPRI = round(NT / duty);       % samples per PRI
PRI  = NPRI * dt;  PRF = 1 / PRI;
BT       = B * T;              % time-bandwidth product
cg_db    = 10*log10(BT);       % compression gain
res_m    = c / (2*B);          % range resolution after compression
resRaw_m = c * T / 2;          % resolution of an unmodulated pulse of length T
Runamb_m = c * PRI / 2;        % unambiguous range

%% 2. The transmitted pulse s(t), 0 <= t < T  (unit amplitude, complex baseband)
t = (0:NT-1).' * dt;
switch wave
    case 'Rect'
        s = ones(NT, 1);  finst = zeros(NT, 1);
    case 'LFM'                                      % f(t) = -B/2 + (B/T) t
        finst = -B/2 + (B/T) * t;
        phi   = 2*pi * (-B/2 * t + B/(2*T) * t.^2); % phase = 2 pi * integral of f
        s     = exp(1j * phi);
    case 'NLFM'                                     % tangent NLFM, time centred on the pulse
        kc    = (0:NT-1).' - (NT-1)/2;
        tcen  = kc * dt;
        finst = B/2 * (nlfmA * tan(2*nlfmG*tcen/T) / tan(nlfmG) + (1 - nlfmA) * 2*tcen/T);
        phi   = 2*pi * cumtrapz(t, finst);
        s     = exp(1j * phi);
    case 'Barker13'                                 % 13 chips of width 1/B, osf samples each
        chips = [1 1 1 1 1 -1 -1 1 1 -1 1 -1 1].';
        s     = repelem(complex(chips), osf);
        NT = numel(s);  T = NT * dt;  t = (0:NT-1).' * dt;  finst = zeros(NT, 1);
        NPRI = round(NT / duty);  PRI = NPRI * dt;  BT = 13;  cg_db = 10*log10(BT);
end
E_pulse = sum(abs(s).^2) * dt;                      % pulse energy = T (unit amplitude)

%% 3. Window and the matched-filter reference r, taps h[m] = r*[N_T - 1 - m]
nn = (0:NT-1).';
switch useWin
    case 'none',    w = ones(NT, 1);
    case 'hamming', w = 0.54 - 0.46*cos(2*pi*nn/(NT-1));   % symmetric, as MATLAB hamming(NT)
end
s_tx  = s;                     % transmitted pulse (window on receive: "mismatched" filter)
r     = w .* s;                % reference the receiver correlates with
h     = conj(flipud(r));       % causal filter taps: time-reversed, conjugated reference
winLoss_db = 10*log10(abs(sum(s_tx.*conj(r)))^2 / (NT * sum(abs(r).^2)));   % SNR loss

%% 4. The received signal over one PRI: delayed, scaled, Doppler-shifted echoes + noise
x_sig = zeros(NPRI, 1);
nk    = round(tgtDelay * fs);                       % integer-sample delays
for kk = 1:numel(tgtDelay)
    a   = 10^(tgtAmpDb(kk)/20);
    m   = (0:NT-1).';
    idx = mod(nk(kk) + m, NPRI) + 1;                % wraps past the PRI end: range ambiguity
    dop = exp(1j*2*pi*tgtFd(kk)*(nk(kk) + m)*dt);   % Doppler phase along the echo
    x_sig(idx) = x_sig(idx) + a * dop .* s_tx;
end
mask = true(NPRI, 1);
mask(1:NT) = ~eclipse;                              % eclipse on: receiver off while transmitting
sigma2 = 10^(-snr_db/10);                           % noise variance (unit-amplitude echo = 0 dB)
rng(1);
noise  = sqrt(sigma2/2) * (randn(NPRI, 1) + 1j*randn(NPRI, 1));
x      = (x_sig + noise) .* mask;
xClean = x_sig .* mask;

%% 5. ONE output sample, by hand: the tapped delay line at time n
% y_c[n] = sum_m h[m] x[n - m] dt. The delay line holds the newest sample at m = 0, so
% an echo appears time-reversed in it; at n = n_k + N_T - 1 it fills the line exactly.
n0    = nk(1) + NT - 1;                             % the instant the first echo fills the line
taps  = mod(n0 - (0:NT-1).', NPRI) + 1;             % delay-line contents: x[n0], x[n0-1], ...
line  = xClean(taps);
prodm = h .* line;                                  % tap-by-tap products (Product tab)
yc_n0 = sum(prodm) * dt;                            % the output: ~ a T for a full echo
% The app removes the filter latency (N_T - 1 samples) so this peak is drawn at t_k:
tPeakCausal = n0 * dt;  tPeakShown = nk(1) * dt;

%% 6. The whole output as a correlation, by loop (latency removed): y(tau) = sum_j x[tau+j] r*[j] dt
yLoop = zeros(NPRI, 1);
for tau = 0:NPRI-1
    j = (0:NT-1).';
    yLoop(tau+1) = sum(xClean(mod(tau + j, NPRI) + 1) .* conj(r)) * dt;
end

%% 7. The same output by FFT (circular over one PRI, a pulse train)
yFFT  = ifft(fft(xClean) .* conj(fft(r, NPRI))) * dt;
yNs   = ifft(fft(x)      .* conj(fft(r, NPRI))) * dt;  % with noise
mfErr = max(abs(yFFT - yLoop));                     % ~1e-19: the same sum

%% 8. Reading the output: peak position -> range, peak value -> amplitude
yPeak0 = abs(sum(s_tx .* conj(r)) * dt);            % peak of a full 0 dB echo (= T, no window)
[~, iPk] = max(abs(yFFT));
tPk    = (iPk - 1) * dt;                            % peak time = target delay
R_pk   = c * tPk / 2;                               % R = c t / 2
lev_db = 20*log10(abs(yFFT(nk + 1)) / yPeak0);      % level of each target (dB re 0 dB target)

%% 9. Compression gain and SNR: input per-sample SNR -> output SNR
inSNR_db  = 10*log10(1 / sigma2);                   % 0 dB target, |s| = 1
gain_db   = 10*log10(NT);                           % = 10log10(BT) + 10log10(fs/B)
predOut_db = inSNR_db + gain_db + winLoss_db;
yNoise    = ifft(fft(noise .* mask) .* conj(fft(r, NPRI))) * dt;
measOut_db = 10*log10(abs(yNs(nk(1)+1))^2 / mean(abs(yNoise).^2));

%% 10. Pulse metrics: the zero-Doppler compressed pulse (linear, not circular)
nfft  = 2^nextpow2(2*NT);
acf   = ifft(fft(s_tx, nfft) .* conj(fft(r, nfft)));
acf   = [acf(end-NT+2:end); acf(1:NT)];             % lags -(N_T-1) ... N_T-1
lagC  = (-(NT-1):(NT-1)).' * dt;
mg    = abs(acf) / max(abs(acf));
[~, i0] = max(mg);
iR = i0; while mg(iR+1) < mg(iR), iR = iR + 1; end % mainlobe edge: first minimum
iL = i0; while mg(iL-1) < mg(iL), iL = iL - 1; end
sidelobes = mg([1:iL-1, iR+1:end]);
pslr_db   = 20*log10(max(sidelobes));               % -13.3 dB for LFM
islr_db   = 10*log10(sum(sidelobes.^2) / sum(mg(iL:iR).^2));
w3_s      = dt * nnz(mg >= 1/sqrt(2));              % -3 dB width (coarse, whole samples)

%% 11. Doppler: an LFM echo shifted by f_d peaks f_d T / B early (range-Doppler coupling)
fd    = 20e3;
eD    = exp(1j*2*pi*fd*t) .* s_tx;                  % Doppler-shifted echo, alone
yD    = ifft(fft(eD, nfft) .* conj(fft(r, nfft)));
yD    = [yD(end-NT+2:end); yD(1:NT)];
[pkD, iD] = max(abs(yD));
shift_meas = lagC(iD);                              % where it actually peaks (s)
shift_lfm  = -fd * T / B;                           % LFM theory (up-chirp)
lossD_db   = 20*log10(pkD / max(abs(acf)));         % ~ 20 log10(1 - |f_d|/B)

%% 12. Eclipsing: a blanked fraction f of the echo costs 20 log10(1 - f) of peak
f_blank  = 0.5;
eE       = s_tx;  eE(1:round(f_blank*NT)) = 0;      % first half of the echo blanked
peakE_db = 20*log10(abs(sum(eE .* conj(r))) / abs(sum(s_tx .* conj(r))));   % -6.02 dB

%% 13. Range ambiguity: a delay past the PRI shows up at t mod PRI
tFar   = 1.25 * PRI;
tShown = mod(round(tFar*fs), NPRI) * dt;            % = 0.25 PRI

%% 14. Passband: the real RF signal's output envelope is the baseband |y|
fc  = 2 * B;  U = ceil(10*(fc + B/2) / fs);         % display carrier, fine grid (>= 10 pts/cycle)
tF  = (0:NT*U-1).' * dt/U;
sF  = interp1(t, s, tF, 'nearest', 'extrap');       % pulse held on the fine grid
sP  = real(sF .* exp(1j*2*pi*fc*tF));               % real RF pulse
yP  = 2 * conv(sP, flipud(sP)) * dt/U;              % its (real) matched-filter output, x2
envRatio = max(abs(yP)) / abs(sum(sF .* conj(sF)) * dt/U);   % ~1: envelope peak = baseband peak

%% 15. Check against the app's core (same scene, noise off)
p = core.defaultParams();
p.osf = osf;  p.bw_hz = B;  p.duty = duty;  p.pw_s = duty / PRF0;  p.look = 0;
p.mfWindow = useWin;  p.windowPlacement = 'rx';  p.eclipseOn = eclipse;  p.noiseOn = false;
p.targets = core.makeTargets(tgtDelay, tgtAmpDb, 0, tgtFd);
okCheck = any(strcmp(wave, {'Rect', 'LFM', 'NLFM'}));
if okCheck
    p.modulation = wave;  p.nlfm_a = nlfmA;  p.nlfm_g = nlfmG;
    o = core.simulate(p);
    appErr = max(abs(o.y - yFFT)) / yPeak0;          % relative to the peak
else
    appErr = NaN;                                    % Barker13 here is fixed at T = 13/B
end

fprintf(['fs = %.3g MHz, N_T = %d, T = %.2f us, N_PRI = %d, PRI = %.1f us, BT = %.1f (%.1f dB)\n' ...
    'loop vs FFT %.1e | peak at %.2f us = %.2f km | levels %s dB\n' ...
    'SNR in %.1f dB -> out pred %.1f dB, meas %.1f dB | PSLR %.1f dB, ISLR %.1f dB\n' ...
    'Doppler %g Hz: peak shift %.3f us (LFM theory %.3f), loss %.2f dB | half-eclipsed %.2f dB\n' ...
    'passband envelope / baseband peak %.3f | this script vs app core %.1e\n'], fs/1e6, NT, T*1e6, NPRI, ...
    PRI*1e6, BT, cg_db, mfErr, tPk*1e6, R_pk/1e3, mat2str(round(lev_db, 2)), inSNR_db, predOut_db, ...
    measOut_db, pslr_db, islr_db, fd, shift_meas*1e6, shift_lfm*1e6, lossD_db, peakE_db, envRatio, appErr);

%% 16. Minimal plots
figure('Name', 'MatchedFilterScript');
subplot(3,1,1);  plot(t*1e6, real(s), t*1e6, finst/B, '--');  xlabel('t (\mus)');
title('Pulse: Re s(t) and instantaneous frequency f(t)/B');
subplot(3,1,2);  plot((0:NPRI-1)*dt*1e6, real(x));  xlabel('t (\mus)');  title('Received signal over one PRI (Re)');
subplot(3,1,3);  plot((0:NPRI-1)*dt*1e6, 20*log10(abs(yNs)/yPeak0 + 1e-6));  hold on;
plot((0:NPRI-1)*dt*1e6, 20*log10(abs(yFFT)/yPeak0 + 1e-6));  ylim([-60 5]);
xlabel('t (\mus)');  ylabel('dB re 0 dB target');  title('Matched-filter output: with and without noise');
