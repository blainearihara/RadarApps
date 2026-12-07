function D = dopplerResponse(w, nfft)
%DOPPLERRESPONSE  Response of every Doppler bin to a unit target at the centre of every bin.
%   D = core.beam.dopplerResponse(w, nfft), w = slow-time taper (N), bins fftshifted (zero
%   Doppler at floor(nfft/2)+1), nfft >= N (zero padding):
%     D(j, k) = sum_n w(n) exp(j 2 pi n (f_k - f_j)),   f = (bin - centre) / nfft  (cycles/pulse)
%   With w.^2 / sum(w.^2) in place of w it is the noise correlation between bins j and k.
%   ref/MultiBinPostDopSTAP.dopplerResponse with nfft in place of N.
N = numel(w);
f = ((1:nfft) - (floor(nfft/2) + 1)) / nfft;
E = exp(2i*pi * (0:N-1).' * f);
D = (w(:) .* E)' * E;
end
