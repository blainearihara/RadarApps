function [X, gen] = dataCube(cfg, sc)
%DATACUBE  Baseband IQ datacube X [fast-time sample x pulse x channel] of one CPI.
%   [X, gen] = core.scene.dataCube(cfg, sc), sc from core.scene.trajectory
%   Rewrite of ref/GenerateDataCube.m for these apps. For target k and pulse n (range R_n,
%   Doppler f_n, direction cosine u_n from the motion model):
%     x_k(m, n, c) = A_n e^{-j 4 pi R_n / lambda} s(m dt - tau_n) e^{j 2 pi y_c (u_n - u_b)/lambda}
%   - Slow-time (carrier) phase -4 pi R_n / lambda: exact for accelerating targets, since the
%     phase is the range itself (the ref used 2 pi n f_d(n)/PRF, which doubles the Doppler sweep).
%   - Delay tau_n = 2 R_n / c, wrapped into one PRI (second-time-around echoes fold, as in the
%     ref), applied as a frequency-domain phase ramp: S(f) e^{-j 2 pi f tau_n}, so fractional
%     delays are exact for a band-limited pulse and the echo walks smoothly in range.
%   - Optional fast-time Doppler e^{j 2 pi f_n t} across the pulse (t about the pulse centre).
%   - Each channel sums its working elements, phase-steered to the beam (core.scene.arrayGains):
%     channels are in phase for a target at the beam centre; failed elements contribute nothing.
%   - Amplitude: noise is unit power per complex sample per channel, and |A_{n,c}|^2 =
%     SNR_{n,c} F / N_T with SNR_{n,c} from the range equation and the channel's gain, so the
%     noise-normalized matched filter returns the range-equation SNR (F = Swerling factor).
%   - Eclipsing: the receiver is off while transmitting, samples 0 ... N_T-1 of each PRI are 0.
%   gen(k): swFactor, snrCh0_db (range equation, per pulse), snrCh_db (with F), amp,
%   delay_samp (wrapped, fractional), phase_rad.
w = cfg.wave;  a = cfg.ant;
L = w.N_PRI;  N = w.N;  Nc = a.numChan;  NT = w.N_T;
f  = ifftshift((-floor(L/2):ceil(L/2)-1).') / L;      % FFT-bin frequencies (cycles/sample)
tp = ((0:NT-1).' - (NT-1)/2) * w.dt_s;               % fast time about the pulse centre (s)
S  = fft(w.wf.s_tx, L);                              % transmitted pulse spectrum
X  = complex(zeros(L, N, Nc));
rs = RandStream('threefry', 'Seed', cfg.sim.seed);     % receiver noise (threefry: 10x faster than mrg32k3a)
K  = numel(cfg.tgt);
gen = struct('swFactor', cell(K, 1), 'snrCh0_db', [], 'snrCh_db', [], 'amp', [], ...
    'delay_samp', [], 'phase_rad', []);
for k = 1:K
    kin = sc.tgt(k).kin;
    [Gt, Gr, phT, ~, Sc, E2] = core.scene.arrayGains(cfg, kin.az_deg, kin.el_deg);
    snr0 = core.scene.rangeEquation(cfg, kin.R_m, Gt, Gr, cfg.tgt(k).rcs_dbsm);   % reference channel
    snrI = core.scene.rangeEquation(cfg, kin.R_m, Gt, 1, cfg.tgt(k).rcs_dbsm);    % unit receive gain
    rr = RandStream('threefry', 'Seed', cfg.tgt(k).rcsSeed);  rr.Substream = k;   % this target's RCS draw
    F    = core.scene.swerling(cfg.tgt(k).swerling, rr);              % its own Swerling model
    amp  = sqrt(10.^(snr0/10) * F / NT);                            % per-sample amplitude (reference)
    % channel c: field sqrt(g_e E2 / M_c) S_c, so |.|^2 = channel gain G_c (unit noise per channel)
    st   = sqrt(10.^(snrI/10) * F / NT) .* sqrt(a.ge * E2) .* Sc ./ sqrt(max(a.Malive, 1)).';   % N x Nc
    d    = mod(2 * kin.R_m / cfg.c, w.pri_s) / w.dt_s;              % wrapped delay (samples)
    if cfg.sim.fastTimeDop
        P = fft(w.wf.s_tx .* exp(1j*2*pi * tp * kin.fd_hz.'), L);   % Doppler within the pulse
    else
        P = repmat(S, 1, N);
    end
    E   = ifft(P .* exp(-1j*2*pi * f * d.'));                      % delayed pulses (L x N)
    phi = -4*pi * kin.R_m / w.lambda_m + phT;                       % slow-time phase (rad)
    X   = X + (E .* exp(1j*phi).') .* reshape(st, 1, N, Nc);
    gen(k).swFactor  = F;
    gen(k).snrCh0_db = snr0;
    gen(k).snrCh_db  = snr0 + 10*log10(F);
    gen(k).amp       = amp;
    gen(k).delay_samp = d;
    gen(k).phase_rad = phi;
end
if cfg.sim.noiseOn
    X = X + complex(randn(rs, L, N, Nc), randn(rs, L, N, Nc)) / sqrt(2);
end
if cfg.sim.eclipseOn
    X(1:NT, :, :) = 0;
end
end
