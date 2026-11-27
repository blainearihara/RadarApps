function Y = filterBank(x, fs, f)
%FILTERBANK The DFT as a bank of correlators at any frequencies you choose.
%   Y = core.fft.filterBank(x, fs, f)
%   Y(m) = sum_{n=0}^{N-1} x[n] e^{-j 2 pi f_m n / fs},   m = 1 ... numel(f)
%
%   Each output is one "filter": the signal is multiplied by a complex sinusoid at
%   f_m and summed. A tone at f_m keeps a constant phase against it and the sum
%   grows to A N (complex) or A N / 2 (real); a tone elsewhere slips in and out of
%   phase and the sum mostly cancels. With f_m = m fs/N, m = 0 ... N-1, the bank is
%   exactly the DFT, and the FFT computes that particular bank in (N/2) log2 N
%   multiplies instead of N^2. Cost here: numel(f) x N multiplies.
x = x(:);
f = f(:);
N = numel(x);
n = (0:N-1).';
Y = complex(zeros(numel(f), 1));
B = max(1, floor(4e6 / N));                 % filters per block (bounded memory)
for i0 = 1:B:numel(f)
    i1 = min(numel(f), i0 + B - 1);
    E = exp(-1j * 2*pi * n * (f(i0:i1).' / fs));
    Y(i0:i1) = (x.' * E).';
end
end
