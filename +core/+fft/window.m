function w = window(name, N, p)
%WINDOW Analysis window w[n], n = 0..N-1 (column, peak 1).
%   w = core.fft.window(name, N, p)
%   name: 'Rectangular' | 'Hann' | 'Hamming' | 'Blackman' | 'Blackman-Harris' |
%         'Flat top' | 'Kaiser' | 'Chebyshev'
%   p (optional) supplies kaiserBeta and chebSll_db.
%
%   The cosine-sum windows are DFT-even ("periodic"): w[n] uses n/N, not n/(N-1).
%   That is the form for spectral analysis: the window's own DFT then has exact
%   zeros on the bins, and its sidelobes are the textbook values. Kaiser and
%   Chebyshev are the usual symmetric designs.
if nargin < 3, p = struct('kaiserBeta', 6, 'chebSll_db', 80); end
n = (0:N-1).';
x = 2*pi*n/N;
switch name
    case 'Rectangular'
        w = ones(N, 1);
    case 'Hann'
        w = 0.5 - 0.5*cos(x);
    case 'Hamming'
        w = 0.54 - 0.46*cos(x);
    case 'Blackman'
        w = 0.42 - 0.5*cos(x) + 0.08*cos(2*x);
    case 'Blackman-Harris'          % 4-term, -92 dB sidelobes
        w = 0.35875 - 0.48829*cos(x) + 0.14128*cos(2*x) - 0.01168*cos(3*x);
    case 'Flat top'                 % same coefficients as MATLAB flattopwin
        a = [0.21557895 0.41663158 0.277263158 0.083578947 0.006947368];
        w = a(1) - a(2)*cos(x) + a(3)*cos(2*x) - a(4)*cos(3*x) + a(5)*cos(4*x);
        w = w / max(w);
    case 'Kaiser'
        if N == 1, w = 1; return, end
        r = 2*n/(N-1) - 1;
        w = besseli(0, p.kaiserBeta*sqrt(max(0, 1 - r.^2))) / besseli(0, p.kaiserBeta);
    case 'Chebyshev'
        w = chebwin(N, p.chebSll_db);
        w = w(:) / max(w);
    otherwise
        error('fft:badParam', 'Unknown window "%s"', name);
end
end
