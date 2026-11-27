function m = windowMetrics(w)
%WINDOWMETRICS Figures of merit of an analysis window, all in bins of the record.
%   m = core.fft.windowMetrics(w)
%     cg          coherent gain sum(w)/N (amplitude of a tone on a bin is scaled by it)
%     cg_db       20 log10(cg)
%     enbw        equivalent noise bandwidth N sum(w^2) / sum(w)^2 (bins)
%     enbw_db     10 log10(enbw)
%     scallop_db  loss for a tone exactly half-way between bins (negative dB)
%     worstLoss_db  scalloping loss + ENBW: worst-case processing loss of a tone
%     psll_db     highest sidelobe re the mainlobe peak (negative dB)
%     w3_bins, w6_bins   full mainlobe width at -3 and -6 dB (bins)
%     null_bins   half-width of the mainlobe to its first null (bins)
%     u, Wdb      window spectrum on a fine grid: offset u (bins, -N/2..N/2) and
%                 20 log10 |W| re its peak
w = w(:);
N = numel(w);
L = max(16, 2^18 / 2^nextpow2(N));       % points per bin on the fine grid (even)
M = N * L;
W = abs(fftshift(fft(w, M)));
W = W / max(W);
u = ((0:M-1).' - M/2) / L;               % offset from the mainlobe centre, in bins
Wdb = 20*log10(max(W, 1e-15));
m = struct();
m.cg = sum(w) / N;
m.cg_db = 20*log10(m.cg);
m.enbw = N * sum(w.^2) / sum(w)^2;
m.enbw_db = 10*log10(m.enbw);
i0 = M/2 + 1;                            % u = 0
m.scallop_db = Wdb(i0 + L/2);            % u = +0.5 bin
m.worstLoss_db = m.scallop_db - m.enbw_db;
% mainlobe: walk right from the peak until |W| stops falling (first null / minimum)
dW = diff(W(i0:end));
iNull = find(dW > 0 & W(i0+1:end) < 0.5, 1);   % below -6 dB: skips flat-top ripple
if isempty(iNull), iNull = numel(dW); end
m.null_bins = (iNull - 1) / L;
side = Wdb(i0 + iNull - 1:end);
m.psll_db = max(side);
m.w3_bins = 2 * (find(Wdb(i0:end) < -3, 1) - 1) / L;
m.w6_bins = 2 * (find(Wdb(i0:end) < -6, 1) - 1) / L;
m.u = u;
m.Wdb = Wdb;
end
