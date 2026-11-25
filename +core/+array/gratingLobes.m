function gl = gratingLobes(p, der, g)
%GRATINGLOBES Grating-lobe positions in sine space (u-v diagram).
%   gl = core.array.gratingLobes(p, der, g)
%   Sine space: v = u_y = cos(el)sin(az), w = u_z = sin(el). Every real
%   direction lies inside the unit circle v^2 + w^2 <= 1 ("visible region").
%   A periodic lattice with basis A = [a1 a2] (columns, metres) repeats its
%   array factor on the reciprocal lattice: lobes appear at
%       s_mn = s0 + lambda * (m b1 + n b2),   [b1 b2] = inv(A)'
%   where s0 is where the main beam actually points:
%       phase shifters: s0 = (fc/f) * (v0, w0)   (beam squint off-frequency)
%       true time delay: s0 = (v0, w0)
%   Fields
%     s0        1 x 2 main-beam position
%     pos       K x 2 lobe positions (m,n ~= 0), visible  K x 1 logical
%     mn        K x 2 lobe orders
%     linear    true for a single row: lobes are lines v = s0(1) + m lambda/dy
%     maxScanFree_deg  largest scan (any direction) that keeps every grating
%               lobe out of visible space: sin(theta) = min|lambda b| - 1
%     periodic  false for Ring (no lattice: no true grating lobes)
%   core.array.simulate adds, for the visible lobes (in gl.visible order):
%     az, el    lobe direction (deg)      D_dbi   directivity there
%     rel_db    level relative to the main-beam peak
gl = struct('s0', [], 'pos', zeros(0,2), 'visible', false(0,1), 'mn', zeros(0,2), ...
    'linear', g.isLinear, 'maxScanFree_deg', 90, 'periodic', ~isempty(g.A_m));
v0 = der.u0(2); w0 = der.u0(3);
if strcmp(p.steerMode, 'Phase shifters')
    s0 = (p.fc_hz / p.f_hz) * [v0 w0];
else
    s0 = [v0 w0];
end
gl.s0 = s0;
if isempty(g.A_m), gl.maxScanFree_deg = NaN; return, end
lam = der.lambdaOp_m;
if g.isLinear
    step = lam / g.A_m(1,1);
    M = ceil(2/step) + 1;
    m = [-M:-1, 1:M]';
    gl.pos = [s0(1) + m*step, s0(2)*ones(size(m))];
    gl.mn = [m zeros(size(m))];
    gl.visible = abs(gl.pos(:,1)) <= 1;
    minR = step;
else
    Bm = inv(g.A_m).';                       % columns b1, b2 (1/m)
    R = lam * Bm;
    M = ceil(2 / min(vecnorm(R))) + 1;
    [mm, nn] = meshgrid(-M:M, -M:M);
    mn = [mm(:) nn(:)];
    mn(all(mn == 0, 2), :) = [];
    off = mn * R.';
    gl.pos = s0 + off;
    gl.mn = mn;
    gl.visible = vecnorm(gl.pos, 2, 2) <= 1;
    minR = min(vecnorm(off, 2, 2));
end
sinMax = minR - 1;
if sinMax >= 1
    gl.maxScanFree_deg = 90;
elseif sinMax <= 0
    gl.maxScanFree_deg = 0;
else
    gl.maxScanFree_deg = asind(sinMax);
end
end
