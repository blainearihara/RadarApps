function [a, colW, rowW] = taper(p, g)
%TAPER Element amplitude weights from separable column and row tapers.
%   [a, colW, rowW] = core.array.taper(p, g)
%   a     N x 1 amplitude weights (peak-normalised to 1)
%   colW  1 x nCols column window, rowW nRows x 1 row window
%   The weight of an element is colW(col) * rowW(row), the usual separable
%   taper of a planar array (Sensor Array Analyzer: "Row and Column").
%   Clipped (circular) apertures keep the full-lattice windows. Ring arrays
%   are untapered.
if strcmp(p.shape, 'Ring') || any(isnan(g.col))
    a = ones(g.N, 1); colW = 1; rowW = 1;
    return
end
colW = win(p.colTaper, g.nCols, p.colSll_db, p.nbar).';
rowW = win(p.rowTaper, g.nRows, p.rowSll_db, p.nbar);
a = colW(g.col).' .* rowW(g.row);
a = a / max(a);
end

function w = win(name, n, sll, nbar)
if n == 1, w = 1; return, end
switch name
    case 'None',      w = ones(n,1);
    case 'Taylor',    w = taylorwin(n, nbar, -sll);
    case 'Chebyshev', w = chebwin(n, sll);
    case 'Hamming',   w = hamming(n);
    case 'Hann',      w = hann(n+2);     w = w(2:end-1);   % drop the zero end points
    case 'Blackman',  w = blackman(n+2); w = w(2:end-1);   % so no element is switched off
end
w = w(:) / max(w);
end
