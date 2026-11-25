function m = patternMetrics(dirFn, pk)
%PATTERNMETRICS Beamwidths and sidelobe levels from cuts through the peak.
%   m = core.array.patternMetrics(dirFn, pk)
%   dirFn(U) returns linear directivity for M x 3 unit vectors; pk has the
%   peak .az/.el. Two principal cuts through the peak (as the toolbox's
%   Sensor Array Analyzer reports):
%     azimuth cut    el = pk.el, az = -180..180
%     elevation cut  az = pk.az, el = -90..90
%   For each: HPBW (-3 dB width), FNBW (first-null to first-null width) and
%   SLL (peak minus the highest lobe outside the main lobe, positive dB).
step = 0.05;
m = struct();
m.azCut.ang = -180:step:180;
m.azCut.D_dbi = toDb(dirFn(core.array.azel2u(m.azCut.ang, pk.el*ones(size(m.azCut.ang)))));
m.elCut.ang = -90:step:90;
m.elCut.D_dbi = toDb(dirFn(core.array.azel2u(pk.az*ones(size(m.elCut.ang)), m.elCut.ang)));
[m.hpbwAz, m.fnbwAz, m.sllAz] = widths(m.azCut.ang, m.azCut.D_dbi, pk.az);
[m.hpbwEl, m.fnbwEl, m.sllEl] = widths(m.elCut.ang, m.elCut.D_dbi, pk.el);
end

function d = toDb(x)
d = 10*log10(max(x(:)', 1e-30));
end

function [hpbw, fnbw, sll] = widths(ang, d, a0)
[~, i0] = min(abs(ang - a0));
[pkv, rel] = max(d(max(1,i0-20):min(end,i0+20)));   % local max near the peak
i0 = max(1, i0-20) + rel - 1;
n = numel(d);
% half-power points (linear interpolation in dB)
hl = halfPt(ang, d, i0, -1, pkv - 3);
hr = halfPt(ang, d, i0, +1, pkv - 3);
hpbw = hr - hl;
% first nulls: first local minimum walking outward
il = i0; while il > 1 && d(il-1) <= d(il), il = il - 1; end
ir = i0; while ir < n && d(ir+1) <= d(ir), ir = ir + 1; end
fnbw = ang(ir) - ang(il);
if il == 1 && ir == n, fnbw = NaN; end
out = [d(1:il-1), d(ir+1:end)];
if isempty(out) || all(out < pkv - 200)
    sll = NaN;
else
    sll = pkv - max(out);
end
end

function a = halfPt(ang, d, i0, dirn, lvl)
i = i0;
while i + dirn >= 1 && i + dirn <= numel(d) && d(i + dirn) > lvl
    i = i + dirn;
end
j = i + dirn;
if j < 1 || j > numel(d), a = ang(i); return, end
t = (d(i) - lvl) / (d(i) - d(j));
a = ang(i) + t * (ang(j) - ang(i));
end
