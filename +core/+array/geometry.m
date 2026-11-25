function g = geometry(p, der)
%GEOMETRY Element positions for the array described by p.
%   g = core.array.geometry(p, der) returns a struct with
%     pos_m     N x 3 element positions [x y z] (x = 0: array in y-z plane),
%               centred on the origin
%     row, col  N x 1 lattice indices (1-based; NaN for Ring)
%     N         number of elements
%     yU, zU    unique y and z coordinates (column vectors)
%     iy, iz    index of each element into yU / zU
%     A_m       2x2 lattice basis [a1 a2] in (y,z) metres ([] for Ring)
%     isLinear  true when every element has the same z (one row)
%     span_m    [y-extent z-extent]
%
%   Shapes:
%     Rectangular        nRows x nCols lattice
%     Linear             1 x nCols along y (nRows ignored)
%     Circular aperture  nRows x nCols lattice clipped to the inscribed ellipse
%     Ring               ringN elements on a circle of radius ringRadius_lam
%   Lattice Triangular offsets every other row by dy/2 (a hexagonal-style
%   lattice when dz = dy*sqrt(3)/2).
lam = der.lambda_m;
dy = p.dy_lam * lam;
dz = p.dz_lam * lam;
switch p.shape
    case 'Ring'
        phi = (0:p.ringN-1)' * 2*pi / p.ringN;
        R = p.ringRadius_lam * lam;
        y = R*cos(phi); z = R*sin(phi);
        row = nan(size(y)); col = nan(size(y));
        A = [];
    otherwise
        nR = p.nRows; nC = p.nCols;
        if strcmp(p.shape, 'Linear'), nR = 1; end
        [C, Rw] = meshgrid(1:nC, 1:nR);          % Rw: row index (z), C: column (y)
        col = C(:); row = Rw(:);
        y = (col - (nC+1)/2) * dy;
        z = (row - (nR+1)/2) * dz;
        A = [dy 0; 0 dz];
        if strcmp(p.lattice, 'Triangular') && nR > 1
            odd = mod(row, 2) == 0;              % shift every second row
            y(odd) = y(odd) + dy/2;
            y = y - (max(y) + min(y))/2;         % re-centre
            A = [dy dy/2; 0 dz];
        end
        if strcmp(p.shape, 'Circular aperture')
            ay = max(abs(y)); az = max(abs(z));
            r2 = (y/max(ay,eps)).^2 + (z/max(az,eps)).^2;
            if ay == 0, r2 = (z/max(az,eps)).^2; end
            if az == 0, r2 = (y/max(ay,eps)).^2; end
            keep = r2 <= 1 + 1e-9;
            y = y(keep); z = z(keep); row = row(keep); col = col(keep);
        end
end
g = struct();
g.pos_m = [zeros(size(y)) y z];
g.row = row; g.col = col;
g.N = numel(y);
tol = 1e-9 * lam;
[g.yU, ~, g.iy] = uniquetol(y, tol, 'DataScale', 1);
[g.zU, ~, g.iz] = uniquetol(z, tol, 'DataScale', 1);
g.yU = g.yU(:); g.zU = g.zU(:);
g.A_m = A;
g.isLinear = numel(g.zU) == 1;
g.span_m = [max(y)-min(y), max(z)-min(z)];
g.nRows = max([row; 1]); g.nCols = max([col; 1]);
end
