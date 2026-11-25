function Q = quadGrid(p, der, g)
%QUADGRID Quadrature over the sphere for the total radiated power.
%   Q = core.array.quadGrid(p, der, g) returns front-hemisphere directions
%   Q.U (M x 3, u_x >= 0) and weights Q.K such that, for this array,
%       P = integral |E(u) AF(u)|^2 dOmega  =  sum(|AF(Q.U)|.^2 .* Q.K)
%   Because every element has x = 0, AF is identical at u and at its mirror
%   image behind the array (-u_x), so one hemisphere is enough and the
%   back-hemisphere element power is folded into K:
%       K = (E(u)^2 + E(mirror u)^2) * dOmega
%   Grid: rings of constant angle theta from the array normal (+x), midpoint
%   rule in theta; the step is fine enough for ~8 samples per beamwidth.
%   Q.Pelem = integral E^2 dOmega (element alone), Q.dTheta_deg = step.
lamOp = der.lambdaOp_m;
L = max([g.span_m, 2*p.ringRadius_lam*der.lambda_m*strcmp(p.shape,'Ring')]) + ...
    max(p.dy_lam, p.dz_lam) * der.lambda_m;     % effective aperture
bw = lamOp / max(L, lamOp);                       % ~ null-to-null half width (rad)
dth = min(deg2rad(0.5), bw / 8);
dth = max(dth, deg2rad(0.08));
nth = ceil((pi/2) / dth);
dth = (pi/2) / nth;
th = ((1:nth) - 0.5) * dth;                       % midpoints, theta from +x
nphi = max(8, ceil(2*pi*sin(th) / dth));
nTot = sum(nphi);
U = zeros(nTot, 3); dO = zeros(nTot, 1);
i0 = 0;
for i = 1:nth
    n = nphi(i);
    ph = (0:n-1)' * 2*pi / n;
    idx = i0 + (1:n);
    U(idx, :) = [cos(th(i))*ones(n,1), sin(th(i))*cos(ph), sin(th(i))*sin(ph)];
    dO(idx) = sin(th(i)) * dth * (2*pi/n);
    i0 = i0 + n;
end
Ef = core.array.elementPattern(p, U);
Eb = core.array.elementPattern(p, U .* [-1 1 1]);
Q = struct();
Q.U = U;
Q.K = (Ef.^2 + Eb.^2) .* dO;
Q.Pelem = sum(Q.K);
Q.dTheta_deg = rad2deg(dth);
end
