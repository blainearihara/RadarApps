function res = simulate(p, cache, lite)
%SIMULATE Full array-pattern computation, reusing cached pieces when possible.
%   res = core.array.simulate(p)          from scratch
%   res = core.array.simulate(p, cache)   reuse res.cache from a previous call
%
%   Expensive pieces and what invalidates them:
%     geometry g                 shape/lattice/size/spacing/ring/fc
%     display basis              geometry, operating frequency, grid step
%     quadrature (basis + K)     geometry, operating frequency, element
%     element on display grid    element settings, grid step
%   Steering, taper, phase bits, subarrays and failed elements only change
%   the weights, which costs a few matrix products.
%
%   Output (all angles in degrees):
%     res.az (1 x Naz), res.el (Nel x 1)   display grid
%     res.D_dbi (Nel x Naz)                directivity of the full array
%     res.Delem_dbi (Nel x Naz)            element directivity pattern
%     res.peak  .az .el .D_dbi             refined beam peak
%     res.m     metrics (see core.array.patternMetrics) + scan loss, efficiency
%     res.gl    grating-lobe analysis (see core.array.gratingLobes)
%     res.uv    .ax (1 x 161 sine-space axis), .D_dbi (161 x 161, rows = w)
%     res.cut   .az / .el cuts: total, element, array factor (core.array.cutData)
%     res.g, res.a, res.w, res.winfo, res.der, res.p
%   res = core.array.simulate(p, cache, true)  'lite': skip the metrics
%   that only feed the readout table (beamwidths, sidelobe levels,
%   broadside reference, scan loss); used while a slider is dragged.
if nargin < 2 || isempty(cache), cache = struct(); end
if nargin < 3, lite = false; end
[p, der] = core.array.validateParams(p);

geoKey  = {p.shape, p.lattice, p.nRows, p.nCols, p.dy_lam, p.dz_lam, p.ringN, p.ringRadius_lam, p.fc_hz};
elemKey = {p.element, p.backBaffle, p.cosPowAz, p.cosPowEl, p.sincBwAz_deg, p.sincBwEl_deg};
dispKey = [geoKey, {p.f_hz, p.gridStep_deg}];
quadKey = [geoKey, {p.f_hz}, elemKey];
edKey   = [elemKey, {p.gridStep_deg}];

if ~same(cache, 'geoKey', geoKey)
    cache = struct();
    cache.geoKey = geoKey;
    cache.g = core.array.geometry(p, der);
end
g = cache.g;
if ~same(cache, 'dispKey', dispKey)
    [cache.az, cache.el, cache.Ud] = core.array.angleGrid(p.gridStep_deg);
    cache.Bd = core.array.basis(g, der.k, cache.Ud);
    cache.dispKey = dispKey;
end
if ~same(cache, 'quadKey', quadKey)
    cache.Q = core.array.quadGrid(p, der, g);
    cache.Bq = core.array.basis(g, der.k, cache.Q.U);
    cache.quadKey = quadKey;
end
uvKey = [geoKey, {p.f_hz}];
if ~same(cache, 'uvKey', uvKey)
    % sine-space grid over the visible disk (front hemisphere)
    cache.uvAx = linspace(-1, 1, 161);
    [Vg, Wg] = meshgrid(cache.uvAx);
    cache.uvIn = Vg.^2 + Wg.^2 <= 1;
    Uuv = [sqrt(max(1 - Vg(cache.uvIn).^2 - Wg(cache.uvIn).^2, 0)), Vg(cache.uvIn), Wg(cache.uvIn)];
    cache.Uuv = Uuv;
    cache.Buv = core.array.basis(g, der.k, Uuv);
    cache.uvKey = uvKey;
    cache.uvEKey = {};
end
if ~same(cache, 'uvEKey', elemKey)
    cache.Euv = core.array.elementPattern(p, cache.Uuv);
    cache.uvEKey = elemKey;
end
if ~same(cache, 'edKey', edKey)
    cache.Ed = core.array.elementPattern(p, cache.Ud);
    cache.edKey = edKey;
end

a = core.array.taper(p, g);
[w, winfo] = core.array.weights(p, der, g, a);

Nel = numel(cache.el); Naz = numel(cache.az);
P = sum(abs(core.array.afFromBasis(cache.Bq, g, w)).^2 .* cache.Q.K);
AFd = core.array.afFromBasis(cache.Bd, g, w);
D = 4*pi * abs(AFd).^2 .* cache.Ed.^2 / max(P, realmin);
res = struct();
res.p = p; res.der = der; res.g = g; res.a = a; res.w = w; res.winfo = winfo;
res.az = cache.az; res.el = cache.el;
res.D_dbi = reshape(10*log10(max(D, 1e-30)), Nel, Naz);
res.Delem_dbi = reshape(10*log10(max(4*pi*cache.Ed.^2/cache.Q.Pelem, 1e-30)), Nel, Naz);
res.P = P;

% --- refined peak and cuts ---------------------------------------------
dirFn = @(U) 4*pi * abs(core.array.arrayFactor(g, der.k, U, w)).^2 .* ...
    core.array.elementPattern(p, U).^2 / max(P, realmin);
% Peak: among (near-)equal maxima take the one closest to the commanded
% direction. A linear array has a whole cone of equal maxima around its axis.
% Main beam = the local maximum within 6 dB of the strongest one that lies
% nearest the commanded direction (a grating lobe can be stronger than the
% beam you steered, and it stays a grating lobe).
i = mainLobe(reshape(D, Nel, Naz), cache.Ud, der.u0, 10^(-6/10));
[ie, ia] = ind2sub([Nel Naz], i);
pk = refinePeak(dirFn, cache.az(ia), cache.el(ie), p.gridStep_deg, der.u0);
res.peak = pk;
if lite
    res.m = struct();
else
    res.m = core.array.patternMetrics(dirFn, pk);
end
res.lite = lite;

% --- bookkeeping numbers for the readout --------------------------------
res.m.Delem_dbi = 10*log10(4*pi / cache.Q.Pelem);     % element peak directivity (peak response 1)
res.m.taperEff = abs(sum(a))^2 / (g.N * sum(abs(a).^2));
res.m.taperLoss_db = -10*log10(res.m.taperEff);
nOn = g.N - numel(p.failed(p.failed >= 1 & p.failed <= g.N));
res.m.nOn = nOn;
if ~lite
    % broadside reference with the same taper, ideal steering
    pb = p; pb.steerAz_deg = 0; pb.steerEl_deg = 0; pb.phaseBits = 0;
    [~, derB] = core.array.validateParams(pb);
    wb = core.array.weights(pb, derB, g, a);
    Pb = sum(abs(core.array.afFromBasis(cache.Bq, g, wb)).^2 .* cache.Q.K);
    Db = 4*pi * abs(sum(wb))^2 * core.array.elementPattern(p, [1 0 0])^2 / max(Pb, realmin);
    res.m.Dbroad_dbi = 10*log10(max(Db, 1e-30));
    % directivity in the commanded direction (differs from the peak when the
    % element pattern pulls the beam or the beam squints)
    res.m.Dsteer_dbi = 10*log10(max(dirFn(der.u0), 1e-30));
    res.m.scanLoss_db = res.m.Dbroad_dbi - res.m.Dsteer_dbi;
end
res.gl = core.array.gratingLobes(p, der, g);
res.gl = lobeLevels(res.gl, dirFn, pk);
% sine-space (u-v) directivity over the visible disk, NaN outside
Duv = 4*pi * abs(core.array.afFromBasis(cache.Buv, g, w)).^2 .* cache.Euv.^2 / max(P, realmin);
res.uv.ax = cache.uvAx;
res.uv.D_dbi = nan(numel(cache.uvAx));
res.uv.D_dbi(cache.uvIn) = 10*log10(max(Duv, 1e-30));
% principal cuts split into element x array factor
res.cut = core.array.cutData(p, der, g, w, pk);
% aperture limit 4*pi*A/lambda^2 * cos(theta) (lattice arrays only)
if ~isempty(g.A_m)
    Acell = abs(det(g.A_m));
    if g.isLinear, Acell = NaN; end
    res.m.Dap_dbi = 10*log10(4*pi * g.N * Acell / der.lambdaOp_m^2 * max(der.u0(1), 1e-6));
else
    res.m.Dap_dbi = NaN;
end
upk = core.array.azel2u(pk.az, pk.el);
res.m.pointErr_deg = acosd(min(1, upk * der.u0.'));
res.cache = cache;
end

function tf = same(c, f, key)
tf = isfield(c, f) && isequal(c.(f), key);
end

function gl = lobeLevels(gl, dirFn, pk)
% Direction and level of every visible grating lobe.
%   2-D lattice: the lobe sits at (v, w) in sine space, front hemisphere.
%   Linear array: lobes are cones (v fixed); report the point at the beam's
%   elevation where that exists.
vis = find(gl.visible);
gl.az = zeros(numel(vis), 1); gl.el = gl.az; gl.D_dbi = gl.az; gl.rel_db = gl.az;
for i = 1:numel(vis)
    v = gl.pos(vis(i), 1); w = gl.pos(vis(i), 2);
    if gl.linear
        w = sign(w) * min(abs(w), sqrt(max(1 - v^2, 0)));
    end
    ux = sqrt(max(1 - v^2 - w^2, 0));
    U = [ux v w] / norm([ux v w]);
    gl.az(i) = atan2d(U(2), U(1)); gl.el(i) = asind(U(3));
    gl.D_dbi(i) = 10*log10(max(dirFn(U), 1e-30));
    gl.rel_db(i) = gl.D_dbi(i) - pk.D_dbi;
end
end

function i = mainLobe(Dm, U, u0, tol)
% Local maxima of the coarse grid (8-neighbour, az wraps), then nearestTop.
pad = -Inf(1, size(Dm, 2));
up = [Dm(2:end, :); pad]; dn = [pad; Dm(1:end-1, :)];
isMax = Dm >= up & Dm >= dn & Dm >= circshift(Dm, 1, 2) & Dm >= circshift(Dm, -1, 2) & ...
    Dm >= circshift(up, 1, 2) & Dm >= circshift(up, -1, 2) & Dm >= circshift(dn, 1, 2) & Dm >= circshift(dn, -1, 2);
d = Dm(:);
cand = find(isMax(:) & d >= max(d) * tol);
[~, j] = max(U(cand, :) * u0.');
i = cand(j);
end

function i = nearestTop(d, U, u0, tol)
top = find(d >= max(d) * tol);
[~, j] = max(U(top, :) * u0.');
i = top(j);
end

function pk = refinePeak(dirFn, az0, el0, step, u0)
% Two zoom passes of a local grid around the coarse peak.
for s = [step/2, step/10, step/100]   % +-5, +-1, +-0.1 steps
    a = az0 + (-10:10)*s;  e = el0 + (-10:10)*s;
    e = min(max(e, -90), 90);
    [A, E] = meshgrid(a, e);
    U = core.array.azel2u(A(:), E(:));
    i = nearestTop(dirFn(U), U, u0, 1 - 1e-4);
    az0 = A(i); el0 = E(i);
end
pk = struct('az', az0, 'el', el0, 'D_dbi', 10*log10(max(dirFn(core.array.azel2u(az0, el0)), 1e-30)));
end
