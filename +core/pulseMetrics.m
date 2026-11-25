function M = pulseMetrics(p)
%PULSEMETRICS  Zero-Doppler compressed-pulse metrics of the current waveform/filter.
%   M = core.pulseMetrics(p)
%   Uses the linear (non-circular) response r(l) = sum_n s_tx[n+l] r*[n], evaluated at
%   osf >= 16 so the mainlobe and sidelobe peaks are well sampled regardless of display osf.
%   Fields: lag_s, rNorm (|r| normalized), w3_s / w3_m (-3 dB mainlobe width in delay / range),
%   nn_s (null-to-null), pslr_db, islr_db, res_s = 1/B, res_m = c/(2B), BT, cg_db,
%   mismatchLoss_db.
c = 299792458;
p.osf = max(p.osf, 16);
wf = core.makeWaveform(p);
der = wf.der;
fs = wf.fs_hz;  NT = wf.N_T;
nfft = 2^nextpow2(2*NT);
r = ifft(fft(wf.s_tx, nfft) .* conj(fft(wf.s_ref, nfft)));
r = [r(end-NT+2:end); r(1:NT)];                 % lags -(NT-1) .. NT-1
lag = (-(NT-1):(NT-1)).' / fs;
mg = abs(r);  [pk, ip] = max(mg);  mg = mg / pk;
% Mainlobe = from the peak out to the first local minimum on each side.
iR = ip; while iR < numel(mg) && mg(iR+1) < mg(iR), iR = iR + 1; end
iL = ip; while iL > 1 && mg(iL-1) < mg(iL), iL = iL - 1; end
side = mg([1:iL-1, iR+1:end]);
if isempty(side) || max(side) == 0, pslr = -Inf; else, pslr = 20*log10(max(side)); end
islr = 10*log10(sum(side.^2) / sum(mg(iL:iR).^2));
h = 1/sqrt(2);                                   % -3 dB amplitude
jR = ip; while mg(jR+1) >= h, jR = jR + 1; end
jL = ip; while mg(jL-1) >= h, jL = jL - 1; end
xR = jR + (mg(jR) - h) / (mg(jR) - mg(jR+1));   % linear interpolation of crossings
xL = jL - (mg(jL) - h) / (mg(jL) - mg(jL-1));
M.lag_s   = lag;
M.rNorm   = mg;
M.w3_s    = (xR - xL) / fs;
M.w3_m    = c * M.w3_s / 2;
M.nn_s    = (iR - iL) / fs;
M.pslr_db = pslr;
M.islr_db = islr;
M.res_s   = 1 / p.bw_hz;
M.res_m   = c / (2 * p.bw_hz);
M.BT      = der.BT;
M.cg_db   = der.cg_db;
M.mismatchLoss_db = wf.mismatchLoss_db;
end
