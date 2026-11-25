function T = snrTable(o)
%SNRTABLE  Per-target SNR before and after pulse compression.
%   T = core.snrTable(out) with out from core.simulate. Struct array, one element per target:
%   inSNR_db      single-pulse input SNR: per-sample signal power a^2|s|^2 over the noise power
%                 sigma^2 in the sampled bandwidth fs (|s| = 1, so = snr_db + amp_db)
%   gain_db       matched-filter gain for white noise sampled at fs: 10log10(N_T) = 10log10(T*fs)
%                 = 10log10(BT) [compression] + 10log10(fs/B) [noise bandwidth fs > signal band B]
%   bt_db, osf_db the two parts of gain_db (for a rectangular pulse BT = 1 by convention)
%   windowLoss_db 10log10(|sum s_tx r*|^2 / (N_T sum|r|^2)): mismatch loss (rx window) or the
%                 transmitted-energy loss (tx window); 0 dB for no window
%   otherLoss_db  eclipse + Doppler mismatch losses at the target lag (remainder)
%   predOut_db    predicted output SNR = |y_alone(t_k)|^2 / (sigma^2 sum|r|^2 dt^2), exact for
%                 the echo alone = inSNR + gain + windowLoss + otherLoss
%   measOut_db    measured from this realization: |y(t_k)|^2 / mean|y_noise|^2 (NaN if noise off)
der = o.der;  wf = o.wf;  r = wf.s_ref;  dt = der.dt_s;  NT = der.N_T;
sigma2 = o.scene.sigma2;
PnTheory = sigma2 * sum(abs(r).^2) * dt^2;          % E|y_noise|^2 for white noise
gain = 10*log10(NT);
osfDb = 10*log10(der.fs_hz / o.p.bw_hz);
if strcmp(o.p.modulation, 'Rect'), osfDb = gain; end   % BT = 1: all the gain is "fs*T"
winLoss = 10*log10(abs(sum(wf.s_tx .* conj(r)))^2 / (NT * sum(abs(r).^2)));
if o.p.noiseOn
    PnMeas = mean(abs(o.yNoise).^2);
else
    PnMeas = NaN;
end
tg = o.scene.tgt;
T = struct('inSNR_db', {}, 'gain_db', {}, 'bt_db', {}, 'osf_db', {}, 'windowLoss_db', {}, ...
    'otherLoss_db', {}, 'predOut_db', {}, 'measOut_db', {});
for k = 1:numel(tg)
    pred = 10*log10(abs(tg(k).peakAlone)^2 / PnTheory);
    T(k).inSNR_db      = tg(k).inSNR_db;
    T(k).gain_db       = gain;
    T(k).bt_db         = gain - osfDb;
    T(k).osf_db        = osfDb;
    T(k).windowLoss_db = winLoss;
    T(k).predOut_db    = pred;
    T(k).otherLoss_db  = pred - (tg(k).inSNR_db + gain + winLoss);
    T(k).measOut_db    = 10*log10(abs(o.y(tg(k).n_k + 1))^2 / PnMeas);
end
end
