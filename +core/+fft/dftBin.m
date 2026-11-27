function b = dftBin(xw, fcyc, L)
%DFTBIN One DFT bin (or one bank filter), written out as the correlation it is.
%   b = core.fft.dftBin(xw, fcyc, L)
%   X = sum_{n=0}^{L-1} x[n] e^{-j 2 pi fcyc n}, where fcyc is the filter frequency
%   in cycles per sample (f/fs; k/NFFT for FFT bin k) and x is xw followed by
%   L - numel(xw) zeros (zero padding). Each term is one arrow in the complex plane;
%   X is their vector sum. When the signal holds a tone at that frequency every
%   arrow points the same way and they add up; otherwise they turn and mostly cancel.
%   Fields: n, x (padded), basis, terms, csum (running sum, starting at 0), X, f_cyc.
xw = xw(:);
n = (0:L-1).';
x = [xw; zeros(L - numel(xw), 1)];
basis = exp(-1j * 2*pi * fcyc * n);
terms = x .* basis;
b = struct('n', n, 'x', x, 'basis', basis, 'terms', terms, ...
    'csum', [0; cumsum(terms)], 'X', sum(terms), 'f_cyc', fcyc);
end
