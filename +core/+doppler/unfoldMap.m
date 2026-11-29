function [Z, y, x] = unfoldMap(V, u, nyMax, nxMax)
%UNFOLDMAP  Tile a folded range x Doppler map over the extents of interest (unfolded map).
%   [Z, y, x] = core.doppler.unfoldMap(V, u, nyMax, nxMax). V = folded map [range sample x
%   Doppler bin] (dB or linear), u = core.doppler.unfoldAxes(cfg). Z(i, j) = V at folded range
%   sample u.ri(i) and range-rate bin u.ci(j): the same cells repeated in every ambiguity
%   interval. When the tiling has more than nyMax rows or nxMax columns, blocks of q rows or
%   columns are replaced by their maximum (peaks survive) without building the full tiling: a
%   block of consecutive unfolded rows is a cyclic run of folded rows, so a running maximum over
%   the folded map (wrapped by q - 1) gives every block's maximum. y, x = block centres (m, m/s).
%   The last block of a trimmed edge may reach up to q - 1 samples past the extent.
Vs = V(:, u.ord);                                      % columns in ascending range rate
[Z, y] = pool(Vs, u.ri, u.range_m, nyMax);
[Z, x] = pool(Z.', u.ci, u.rdot_mps, nxMax);
Z = Z.';  x = x.';
end

function [Z, c] = pool(A, idx, coord, nMax)
% Rows idx(1), idx(2), ... of A (a cyclic run through A's rows), max-pooled in blocks of q.
n = numel(idx);  q = max(1, ceil(n / nMax));
g = 1:q:n;
if q == 1
    Z = A(idx, :);
else
    Nf = size(A, 1);
    if q >= Nf
        M = repmat(max(A, [], 1), Nf, 1);              % a block covers every folded row
    else
        M = movmax([A; A(1:q-1, :)], [0 q-1], 1);      % max over rows i ... i + q - 1 (cyclic)
        M = M(1:Nf, :);
    end
    Z = M(idx(g), :);
end
c = (coord(g) + coord(min(g + q - 1, n))) / 2;
c = c(:);
end
