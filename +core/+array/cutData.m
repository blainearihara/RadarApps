function cut = cutData(p, der, g, w, pk, step_deg)
%CUTDATA Principal cuts through the beam peak, split into pattern factors.
%   cut = core.array.cutData(p, der, g, w, pk, step)
%   Pattern multiplication: total field F(u) = E(u) * AF(u). In dB the
%   three curves add: total = element + array factor (+ a constant).
%   For each cut (cut.az: el = pk.el, az = -180..180;
%                 cut.el: az = pk.az, el = -90..90):
%     .ang       angles (deg)
%     .tot_db    |F|^2 normalised to the beam peak (0 dB at the peak)
%     .elem_db   |E|^2, element normalised to its own maximum (1)
%     .af_db     |AF|^2 / (sum|w|)^2: 0 dB where every element adds in phase
if nargin < 6, step_deg = 0.1; end
cut = struct();
a = -180:step_deg:180;
cut.az = one(p, der, g, w, pk, a, pk.el * ones(size(a)), a);
e = -90:step_deg:90;
cut.el = one(p, der, g, w, pk, pk.az * ones(size(e)), e, e);
end

function c = one(p, der, g, w, pk, az, el, ang)
U = core.array.azel2u(az, el);
AF = core.array.arrayFactor(g, der.k, U, w);
E = core.array.elementPattern(p, U);
Upk = core.array.azel2u(pk.az, pk.el);
Fpk = abs(core.array.arrayFactor(g, der.k, Upk, w) * core.array.elementPattern(p, Upk))^2;
c.ang = ang(:)';
c.tot_db  = db(abs(AF .* E).^2 / max(Fpk, realmin));
c.elem_db = db(E.^2);
c.af_db   = db(abs(AF).^2 / max(sum(abs(w))^2, realmin));
end

function d = db(x)
d = 10*log10(max(x(:)', 1e-30));
end
