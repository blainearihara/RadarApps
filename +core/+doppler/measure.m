function m = measure(cfg, P, tr)
%MEASURE  Find each target's peak near its folded truth and compare with truth at the CPI centre.
%   m = core.doppler.measure(cfg, P, tr), P = power map [range sample x Doppler bin (or pulse)]
%   - Gate: +/- 2 bins around the folded truth in range and in Doppler (both circular: range
%     folds at R_unamb, Doppler at the PRF). Without Doppler filtering the pulse nearest the
%     CPI centre is used and only range is measured.
%   - Peak refined by parabolic interpolation of the dB values over the three bins around it:
%       delta = (y(-1) - y(+1)) / (2 (y(-1) - 2 y(0) + y(+1))),  |delta| <= 1/2
%   - Errors = measured - truth, wrapped into one ambiguity interval (folded quantities).
%   - expected_db: the peak a target on a bin centre should reach, from the range-equation SNR:
%       SNR + 10log10(G_pc) (or - 10log10(N_T) without pulse compression) + 10log10(G_df)
w = cfg.wave;  sp = cfg.sp;
L = size(P, 1);  nc = size(P, 2);
wrapc = @(x, per) mod(x + per/2, per) - per/2;
K = numel(tr);
m = struct('rBin', cell(K, 1));
for k = 1:K
    t = tr(k);
    rows = mod(round(t.rBin) + (-2:2), L) + 1;
    if sp.dfOn
        dB0 = t.fd_fold_hz / w.prf_hz * sp.nfft;              % centred bin coordinate
        cols = mod(round(dB0) + floor(sp.nfft/2) + (-2:2), nc) + 1;
    else
        cols = round((w.N - 1)/2) + 1;
    end
    G = P(rows, cols);
    [~, i] = max(G(:));
    [ir, ic] = ind2sub(size(G), i);
    pr = rows(ir);  pc = cols(ic);
    y0 = 10*log10(P(pr, pc));
    dr = parab(10*log10(P(mod(pr-2, L)+1, pc)), y0, 10*log10(P(mod(pr, L)+1, pc)));
    m(k).rBin   = pr - 1 + dr;
    m(k).R_m    = mod(m(k).rBin * w.rngBin_m, w.Runamb_m);
    m(k).errR_m = wrapc(m(k).R_m - t.R_fold_m, w.Runamb_m);
    m(k).errR_bins = m(k).errR_m / w.rngBin_m;
    if sp.dfOn
        dd = parab(10*log10(P(pr, mod(pc-2, nc)+1)), y0, 10*log10(P(pr, mod(pc, nc)+1)));
        m(k).dBin   = pc - 1 - floor(sp.nfft/2) + dd;
        m(k).fd_hz  = wrapc(m(k).dBin * w.prf_hz / sp.nfft, w.prf_hz);
        m(k).errFd_hz = wrapc(m(k).fd_hz - t.fd_fold_hz, w.prf_hz);
        m(k).Rdot_mps = -m(k).fd_hz * w.lambda_m / 2;
        m(k).errRdot_mps = -m(k).errFd_hz * w.lambda_m / 2;
        m(k).errD_bins = m(k).errFd_hz / (w.prf_hz / sp.nfft);
    else
        [m(k).dBin, m(k).fd_hz, m(k).errFd_hz, m(k).Rdot_mps, m(k).errRdot_mps, m(k).errD_bins] = deal(NaN);
    end
    m(k).peak_db = y0;
    e = t.snrCh_c_db;
    if sp.pcOn, e = e + 10*log10(w.pcGain); else, e = e - 10*log10(w.N_T); end
    if sp.dfOn, e = e + 10*log10(sp.dfGain); end
    m(k).expected_db = e;
    m(k).gateRows = rows;  m(k).gateCols = cols;
    m(k).peakRow = pr;  m(k).peakCol = pc;            % map indices of the peak (1-based)
end
end

function d = parab(ym, y0, yp)
% Vertex offset of the parabola through (-1, ym), (0, y0), (1, yp).
den = ym - 2*y0 + yp;
if den < 0
    d = max(-0.5, min(0.5, 0.5 * (ym - yp) / den));
else
    d = 0;                                     % not a local maximum: keep the bin centre
end
end
