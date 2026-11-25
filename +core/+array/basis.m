function B = basis(g, k, U)
%BASIS Precomputed phase factors for evaluating the array factor at U.
%   B = core.array.basis(g, k, U) depends only on geometry, frequency and
%   directions, NOT on the weights, so it is computed once and reused while
%   the beam is steered or the taper changes.
%   B.mode 'separable': B.Ey = exp(j k u_y yU'), B.Ez = exp(j k u_z zU')
%   B.mode 'direct'   : B.E  = exp(j k U r')
Ny = numel(g.yU); Nz = numel(g.zU);
B = struct('mode', '', 'Ey', [], 'Ez', [], 'E', [], 'M', size(U,1));
if Ny * Nz <= 4 * g.N
    B.mode = 'separable';
    B.Ey = exp(1j * k * U(:,2) * g.yU.');
    B.Ez = exp(1j * k * U(:,3) * g.zU.');
else
    B.mode = 'direct';
    B.E = exp(1j * k * (U(:,2:3) * g.pos_m(:,2:3).'));
end
end
