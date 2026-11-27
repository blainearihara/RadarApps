function st = radix2(x)
%RADIX2 Textbook radix-2 decimation-in-time FFT that keeps every stage.
%   st = core.fft.radix2(x)      numel(x) must be a power of 2
%
%   1. Reorder the input in bit-reversed index order (x[0], x[4], x[2], x[6], ...
%      for N = 8): this is the even/odd split applied log2(N) times.
%   2. Stage s = 1..log2(N) combines pairs of (2^(s-1))-point DFTs into 2^s-point
%      DFTs with butterflies:
%          top    = a + W_N^p b
%          bottom = a - W_N^p b,      W_N = e^{-j 2 pi / N}
%      Each butterfly costs one complex multiply, so a stage costs N/2 and the
%      whole FFT (N/2) log2 N, against N^2 for the direct DFT.
%   Fields: N, order (input index on each row), V (N x (log2 N + 1): column 1 is the
%   reordered input, column s+1 the output of stage s), pairs{s} ([top bottom] rows,
%   1-based), tw{s} (twiddle exponent p of W_N^p per butterfly), X (= fft(x)).
x = x(:);
N = numel(x);
S = log2(N);
if S ~= round(S) || N < 2, error('fft:badParam', 'radix2 needs a power-of-2 length'); end
r = zeros(N, 1);
for i = 0:N-1
    r(i+1) = bin2dec(fliplr(dec2bin(i, S)));
end
V = complex(zeros(N, S + 1));
V(:, 1) = x(r + 1);
pairs = cell(1, S);  tw = cell(1, S);
for s = 1:S
    m = 2^s;  h = m/2;
    a = V(:, s);  out = a;
    P = zeros(N/2, 2);  E = zeros(N/2, 1);  c = 0;
    for j = 0:m:N-1
        for q = 0:h-1
            top = j + q + 1;  bot = top + h;
            pexp = q * N / m;                    % W_m^q = W_N^(q N/m)
            tb = exp(-1j*2*pi*pexp/N) * a(bot);
            out(top) = a(top) + tb;
            out(bot) = a(top) - tb;
            c = c + 1;  P(c, :) = [top bot];  E(c) = pexp;
        end
    end
    V(:, s + 1) = out;
    pairs{s} = P;  tw{s} = E;
end
st = struct('N', N, 'order', r, 'V', V, 'X', V(:, end));
st.pairs = pairs;  st.tw = tw;
end
