function [w, info] = weights(p, der, g, a)
%WEIGHTS Complex element weights: taper x steering phase, with hardware effects.
%   [w, info] = core.array.weights(p, der, g, a)
%   Convention: the array factor is AF(u) = sum_n w_n exp(j k r_n . u),
%   so steering toward u0 uses w_n = a_n exp(-j phi_n) with phi_n = k r_n . u0.
%
%   Effects modelled
%     Phase shifters   phi_n = kc r_n . u0, set at the DESIGN frequency fc and
%                      wrapped to [0, 2pi). At f ~= fc the beam squints:
%                      sin-space position moves to (fc/f) u0.
%     True time delay  phi_n = k r_n . u0 at the operating frequency: no squint.
%     phaseBits > 0    phase-shifter phase rounded to 2pi/2^bits steps
%                      (ignored for true time delay).
%     Subarray steer   every element of a subarray gets the phase computed at
%                      the subarray centroid (one phase shifter per subarray).
%     failed           listed elements get weight 0.
%   info.sub           N x 1 subarray number of each element
%   info.subCentre_m   centroid of each subarray (nSub x 3)
%   info.phase_rad     applied steering phase per element
r = g.pos_m;
[sub, cen] = subarrays(p, g);
if strcmp(p.subSteer, 'Subarray') && (p.subRows > 1 || p.subCols > 1)
    rs = cen(sub, :);                        % steer each element as its subarray centre
else
    rs = r;
end
if strcmp(p.steerMode, 'True time delay')
    phi = der.k * (rs * der.u0.');
else
    phi = mod(der.kc * (rs * der.u0.'), 2*pi);
    if p.phaseBits > 0
        q = 2*pi / 2^p.phaseBits;
        phi = mod(round(phi / q) * q, 2*pi);
    end
end
w = a(:) .* exp(-1j * phi);
f = p.failed(p.failed >= 1 & p.failed <= g.N);
w(f) = 0;
info = struct('sub', sub, 'subCentre_m', cen, 'phase_rad', phi);
end

function [sub, cen] = subarrays(p, g)
% Partition the lattice into blocks of subRows x subCols (by row/col index).
if any(isnan(g.row))
    sub = (1:g.N)'; cen = g.pos_m; return
end
sr = max(1, p.subRows); sc = max(1, p.subCols);
if strcmp(p.shape, 'Linear'), sr = 1; end
br = ceil(g.row / sr); bc = ceil(g.col / sc);
nbc = ceil(g.nCols / sc);
[~, ~, sub] = unique((br-1)*nbc + bc);
nSub = max(sub);
cen = zeros(nSub, 3);
for d = 1:3
    cen(:, d) = accumarray(sub, g.pos_m(:, d), [nSub 1], @mean);
end
end
