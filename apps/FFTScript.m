%% FFTScript - the math under FFT Explorer, step by step
% Bare-bones companion to FFTExplorer. Each section computes one idea into plainly
% named variables: set a breakpoint on any line (or run section by section with
% Ctrl/Cmd+Enter) and inspect the data in the Workspace. Pure MATLAB, no toolboxes.
% Defaults match the app: fs = 1 kHz, T = 64 ms, one 1 V tone on bin 8 (125 Hz).
clear; close all;

%% 0. Parameters (change these, then re-run)
fs     = 1000;                 % sample rate (samples per second, Hz)
T      = 0.064;                % signal duration (s)
f_tone = [125  140.625];       % tone frequencies (Hz)   (140.625 Hz = bin 9)
A_tone = [1    0.3];           % tone amplitudes
ph_deg = [0    0];             % tone phases (deg)
useWin = 'hann';               % 'rect' or 'hann'
bank   = [0 500 15.625];       % DFT bank: [f_min f_max spacing] (Hz)

%% 1. Sampling: dt = 1/fs, N = T fs, n = 0 ... N-1
dt = 1 / fs;                   % sample interval (s): the reciprocal of fs
N  = round(T * fs);            % number of samples in the record
n  = (0:N-1).';                % sample index (column)
t  = n * dt;                   % sample times (s)
df = fs / N;                   % record bin spacing = 1/T: the frequency resolution

%% 2. The signal: continuous x(t) and its samples x[n] = x(n dt)
tc = linspace(0, T, 20*N).';                        % fine grid, stands in for continuous time
xc = zeros(size(tc));
x  = zeros(N, 1);
for i = 1:numel(f_tone)                             % a sum of cosines
    xc = xc + A_tone(i) * cos(2*pi*f_tone(i)*tc + ph_deg(i)*pi/180);
    x  = x  + A_tone(i) * cos(2*pi*f_tone(i)*t  + ph_deg(i)*pi/180);
end

%% 3. Window: w[n], then xw[n] = x[n] w[n]
switch useWin
    case 'rect', w = ones(N, 1);
    case 'hann', w = 0.5 - 0.5*cos(2*pi*n/N);       % DFT-even ("periodic") Hann
end
xw   = x .* w;
S1   = sum(w);                 % coherent gain sum: a tone on a bin gives |X| = A S1/2 (real)
S2   = sum(w.^2);              % noise gain: E|X|^2 = sigma^2 S2
CG   = S1 / N;                 % coherent gain (0.5 for Hann)
ENBW = N * S2 / S1^2;          % equivalent noise bandwidth in bins (1.5 for Hann)

%% 4. ONE DFT filter, by hand: multiply by a complex sinusoid at f0 and add
f0     = 125;                                       % the filter's frequency (Hz)
basis  = exp(-1j*2*pi*f0*n/fs);                     % e^{-j 2 pi f0 n / fs}
prod_n = xw .* basis;                               % one complex "arrow" per sample
walk   = cumsum(prod_n);                            % the phasor walk (Bin explorer tab)
Y0     = sum(prod_n);                               % the filter output
A0     = 2*abs(Y0)/S1;                              % tone-amplitude scale (one-sided, real signal)

%% 5. The DFT as a BANK of filters (DFT tab), as a loop: one filter per pass
fb = (bank(1):bank(3):bank(2)).';                   % filter frequencies f_m
M  = numel(fb);                                     % number of filters = span/spacing + 1
Yb = zeros(M, 1);
for m = 1:M
    e     = exp(-1j*2*pi*fb(m)*n/fs);               % filter m's complex sinusoid
    Yb(m) = sum(xw .* e);                           % correlate and add
end
% the same bank as one matrix product (M x N matrix times the N samples)
E   = exp(-1j*2*pi*fb*n.'/fs);                      % row m = filter m
Yb2 = E * xw;                                       % = Yb
bankErr = max(abs(Yb - Yb2));

%% 6. The DFT on its own grid: f_k = k fs/N, k = 0 ... N-1  (N^2 multiplies)
k  = (0:N-1).';
Wk = exp(-1j*2*pi*k*n.'/N);                         % DFT matrix, W(k+1,n+1) = e^{-j 2 pi k n / N}
X_dft = Wk * xw;                                    % X[k] = sum_n xw[n] e^{-j 2 pi k n / N}

%% 7. The FFT: the same numbers, in (N/2) log2 N multiplies (radix-2, see local function below)
X_fft    = radix2(xw);                              % step into radix2 to watch the butterflies
X_matlab = fft(xw);
fftErr   = [max(abs(X_fft - X_dft)), max(abs(X_matlab - X_dft))];
ops      = [N^2, N/2*log2(N)];                      % complex multiplies: DFT vs FFT

%% 8. The bank on the FFT grid IS the FFT: spacing fs/N over 0 ... fs - df
fGrid  = (0:N-1).' * df;
Ygrid  = exp(-1j*2*pi*fGrid*n.'/fs) * xw;
gridErr = max(abs(Ygrid - X_fft));                  % ~1e-13: the same numbers

%% 9. Zero padding = a finer bank: fft(xw, 4N) samples the same DTFT 4x as finely
P     = 4;
Xpad  = fft(xw, P*N);                               % N samples + 3N zeros
fPad  = (0:P*N-1).' * fs/(P*N);
Yfine = exp(-1j*2*pi*fPad*n.'/fs) * xw;             % bank with spacing df/4
padErr = max(abs(Xpad - Yfine));                    % same numbers; resolution is still df = 1/T

%% 10. Scaling: magnitude, one-sided amplitude, power, PSD, phase, dB
X    = X_fft;
kos  = (0:floor(N/2)).';                            % one-sided: 0 ... fs/2
fos  = kos * df;
fac  = 2*ones(size(kos));  fac([1 end]) = 1;        % real signal: double every bin but DC and Nyquist
mag  = abs(X(kos+1));                               % raw |X[k]| (A N/2 for a real tone on a bin)
amp  = fac .* mag / S1;                             % amplitude: a tone of A on a bin reads A
pwr  = fac .* mag.^2 / S1^2;                        % power: a tone reads A^2/2
psd  = fac .* mag.^2 / (fs*S2);                     % PSD (per Hz): white noise reads 2 sigma^2/fs
phs  = angle(X(kos+1)) * 180/pi;                    % phase (deg)
phs(mag < 1e-6*max(mag)) = NaN;                     % hide the phase of bins with ~no signal
amp_dB = 20*log10(max(amp, eps));
pwr_dB = 10*log10(max(pwr, eps));
psd_dB = 10*log10(max(psd, eps));

%% 11. Leakage and scalloping: a tone half-way between two bins
fh  = 8.5 * df;                                     % 132.8125 Hz
xh  = cos(2*pi*fh*t);
for wname = {'rect', 'hann'}
    if strcmp(wname{1}, 'rect'), wh = ones(N, 1); else, wh = 0.5 - 0.5*cos(2*pi*n/N); end
    Xh = fft(xh .* wh);
    leakBins_dB = 20*log10(2*abs(Xh(1:N/2+1))/sum(wh));   % energy spread over every bin
    scallop_dB  = max(leakBins_dB);                       % -3.73 dB rect (incl. -f image), -1.42 Hann
    fprintf('%-4s half-bin tone: peak bin reads %.2f dB\n', wname{1}, scallop_dB);
end

%% 12. Why leakage happens: the DFT treats the record as one period of a periodic signal
xPer = [xh; xh];                                    % two copies back to back
seamJump = xh(1) - xh(end);                         % non-zero: a jump at every seam

%% 13. Window figures of merit, from the window's own spectrum
L    = 64;                                          % points per bin on the fine grid
Wsp  = abs(fftshift(fft(w, L*N)));  Wsp = Wsp / max(Wsp);
u    = ((0:L*N-1).' - L*N/2) / L;                   % offset from the mainlobe centre (bins)
Wdb  = 20*log10(max(Wsp, 1e-15));
scallopWin_dB = Wdb(L*N/2 + 1 + L/2);               % response half a bin off centre
iNull = find(diff(Wsp(L*N/2+1:end)) > 0, 1);        % first null after the peak
psll_dB = max(Wdb(L*N/2 + iNull:end));              % peak sidelobe level

%% 14. Aliasing: a tone above fs/2 gives the same samples as one below it
fa     = 700;                                       % > fs/2 = 500
xa     = cos(2*pi*fa*t);
xalias = cos(2*pi*(fs - fa)*t);                     % 300 Hz
aliasErr = max(abs(xa - xalias));                   % ~0: indistinguishable after sampling

%% 15. Parseval: energy in time = energy in frequency
E_time = sum(abs(xw).^2);
E_freq = sum(abs(X_fft).^2) / N;

%% 16. Noise and processing gain: the tone rises above the noise by ~N/(2 ENBW)
rng(1);
sigma2 = 0.5 / 10^(10/10);                          % per-sample SNR of a unit tone = 10 dB
xn  = x + sqrt(sigma2) * randn(N, 1);
Xn  = fft(xn .* w);
psdN_dB = 10*log10(fac .* abs(Xn(kos+1)).^2 / (fs*S2));
floorTheory_dB = 10*log10(2*sigma2/fs);             % expected one-sided noise PSD
procGain_dB    = 10*log10(N/ENBW);

%% 17. Check against the app's core (same parameters)
p = core.fft.defaultParams();
p.fs_hz = fs;  p.T_s = T;  p.tones = core.fft.makeTones(f_tone, A_tone, ph_deg);
winNames = struct('rect', 'Rectangular', 'hann', 'Hann');
p.window = winNames.(useWin);
p.bankMin_hz = bank(1);  p.bankMax_hz = bank(2);  p.bankStep_hz = bank(3);
sim = core.fft.simulate(p);
appErr = [max(abs(sim.X - X_fft)), max(abs(sim.bank.Y - Yb))];

fprintf(['N = %d, df = %g Hz, M = %d filters\n' ...
    'bank loop vs matrix %.1e | DFT vs FFT %.1e | bank on grid vs FFT %.1e | pad vs fine bank %.1e\n' ...
    'Parseval %.6g = %.6g | aliasing %.1e | this script vs app core %.1e %.1e\n' ...
    'multiplies: DFT %d, FFT %d\n'], N, df, M, bankErr, fftErr(1), gridErr, padErr, ...
    E_time, E_freq, aliasErr, appErr, ops);

%% 18. Minimal plots
figure('Name', 'FFTScript');
subplot(3,1,1);  plot(tc*1e3, xc, 'Color', [.7 .7 .7]);  hold on;  stem(t*1e3, x, 'filled', 'MarkerSize', 3);
xlabel('t (ms)');  title('Signal: continuous and sampled');
subplot(3,1,2);  stem(fb, 2*abs(Yb)/S1, 'filled', 'MarkerSize', 3);  hold on;
plot(fPad, 2*abs(Xpad)/S1, 'Color', [.6 .6 .6]);  plot(fGrid, 2*abs(X_fft)/S1, 'ro');
xlim([0 fs/2]);  xlabel('f (Hz)');  title('DFT bank (stems), FFT bins (o), DTFT via padding (line)');
subplot(3,1,3);  plot(fos, psdN_dB);  hold on;  yline(floorTheory_dB, '--');
xlabel('f (Hz)');  ylabel('dB/Hz');  title('PSD of signal + noise, and the theoretical noise floor');

%% ----- local function: radix-2 decimation-in-time FFT (N a power of 2) -----
function X = radix2(x)
x = x(:);  N = numel(x);  S = log2(N);
r = bin2dec(fliplr(dec2bin(0:N-1, S)));             % bit-reversed order: 0 4 2 6 1 5 3 7 for N = 8
X = x(r + 1);                                       % stage 0: N one-point DFTs
for s = 1:S                                         % stage s: 2^s-point DFTs from pairs of 2^(s-1)-point ones
    m = 2^s;  h = m/2;
    Wm = exp(-1j*2*pi*(0:h-1).'/m);                 % twiddle factors W_m^q
    for j = 0:m:N-1                                 % each block of m outputs
        top = j + (1:h).';  bot = top + h;
        tb  = Wm .* X(bot);                         % one complex multiply per butterfly
        a   = X(top);
        X(top) = a + tb;                            % butterfly: a + W b
        X(bot) = a - tb;                            %            a - W b
    end
end
end
