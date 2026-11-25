function wf = makeWaveform(p)
%MAKEWAVEFORM  Complex-baseband pulse s(t), 0 <= t < T, and the matched-filter reference.
%   wf = core.makeWaveform(p)
%
%   Pulse: s(t) = A(t) * exp(j*phi(t)), sampled at fs = osf*B, N_T samples, t_n = n*dt.
%     Rect : phi = 0
%     LFM  : f(t) = -B/2 + (B/T) t,  phi(t) = 2*pi*(-B/2 t + B/(2T) t^2)   (ref 'LFM')
%     PhaseCode: Barker / Frank chips (core.phaseCode), chip width 1/B, T = N/B
%     NLFM : tangent NLFM, f(t) = B/2*[a*tan(2g t'/T)/tan(g) + (1-a)*2t'/T], t' centred
%            (ref 'TANNLFM'); phase by cumulative trapezoid, referenced to the pulse start
%   Chirps come from ref/WaveformGenerator (unchanged). It normalizes to unit energy; here the
%   pulse is rescaled to unit amplitude |s| = 1 (decision 2026-11-19), so the pulse energy is
%   E = sum|s|^2 * dt = T.
%
%   Window placement (p.windowPlacement, window w from core.makeWindow):
%     'rx': transmit s, filter reference r = w.*s  -> mismatched filter, SNR loss
%     'tx': transmit w.*s, reference r = w.*s      -> matched filter, less transmitted energy
%
%   Fields: s_tx (transmitted pulse), s_ref (reference r), h (causal taps h[m] = r*[N_T-1-m]),
%   t_s, finst_hz (instantaneous frequency), win, fs_hz, N_T, T_s, E_tx_Js (sum|s_tx|^2 dt),
%   peak0 (noise-free filter peak for a 0 dB target = sum s_tx.*conj(r) dt),
%   mismatchLoss_db, label, der.
[p, der] = core.validateParams(p);
fs = der.fs_hz;  NT = der.N_T;
t  = (0:NT-1).' / fs;
switch p.modulation
    case 'Rect'
        s = ones(NT, 1);  finst = zeros(NT, 1);  label = 'Rectangular';
    case {'LFM', 'NLFM'}
        [s, finst] = refChirp(p, der);
        if strcmp(p.modulation, 'LFM')
            label = sprintf('LFM (%s)', p.chirpDir);
        else
            label = sprintf('NLFM a=%.2f g=%.2f (%s)', p.nlfm_a, p.nlfm_g, p.chirpDir);
        end
    case 'PhaseCode'
        % N chips of width 1/B, each held for osf samples (fs/B = osf samples per chip)
        s = repelem(core.phaseCode(p.code, p.codeLen), p.osf);
        finst = zeros(NT, 1);                % frequency is 0 between phase jumps
        if strcmpi(p.code, 'Frank')
            label = sprintf('Frank-%d (M=%d)', p.codeLen, round(sqrt(p.codeLen)));
        else
            label = sprintf('Barker-%d', p.codeLen);
        end
end
w = core.makeWindow(p.mfWindow, NT);
switch p.windowPlacement
    case 'rx', s_tx = s;      s_ref = w .* s;
    case 'tx', s_tx = w .* s; s_ref = s_tx;
end
dt = 1 / fs;
num = abs(sum(s_tx .* conj(s_ref)))^2;
den = sum(abs(s_tx).^2) * sum(abs(s_ref).^2);
wf = struct('s_tx', s_tx, 's_ref', s_ref, 'h', conj(flipud(s_ref)), 't_s', t, ...
    'finst_hz', finst, 'phase_deg', rad2deg(angle(s)), 'win', w, 'fs_hz', fs, 'N_T', NT, 'T_s', der.T_s, ...
    'E_tx_Js', sum(abs(s_tx).^2) * dt, 'peak0', sum(s_tx .* conj(s_ref)) * dt, ...
    'mismatchLoss_db', 10*log10(num / den), 'label', label, 'der', der);
end

function [s, finst] = refChirp(p, der)
% Wrap ref/WaveformGenerator. Window is applied here, not in the ref class.
if exist('WaveformGenerator', 'class') ~= 8
    error('core:refMissing', 'ref/WaveformGenerator.m is not on the path; run setupPaths');
end
wfs.pulse_width_s  = der.T_s;
wfs.bw_hz          = p.bw_hz;
wfs.sample_freq_hz = der.fs_hz;
wfs.pri_s          = der.PRI_s;
wfs.center_freq_hz = 500e6;           % stored by ref only; not used at baseband
wfs.window_type    = 'none';
wfs.up_or_down     = double(strcmp(p.chirpDir, 'down'));
if strcmp(p.modulation, 'LFM')
    wfs.waveform_type = 'LFM';
else
    wfs.waveform_type = 'TANNLFM';
    wfs.a_tanfm = p.nlfm_a;
    wfs.g_tanfm = p.nlfm_g;
end
ws = warning('off', 'WaveformGenerator:LowTimeBandwidth');
c = onCleanup(@() warning(ws));
gen = WaveformGenerator(wfs);
NT = der.N_T;
% ref uses ceil(T*fs) samples; floating point can give N_T+1. Keep the first N_T.
if numel(gen.Waveform) < NT, error('core:refSamples', 'ref returned too few samples'); end
s     = exp(1j * angle(gen.Waveform(1:NT)));   % unit amplitude, same phase
finst = gen.FreqVector(1:NT);
end
