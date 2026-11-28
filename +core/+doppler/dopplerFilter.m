function Z = dopplerFilter(Y, w, nfft)
%DOPPLERFILTER  Doppler filter bank: tapered FFT across pulses, zero Doppler centred.
%   Z = core.doppler.dopplerFilter(Y, w, nfft), Y [samples x pulses x channels], w = taper (N)
%     Z(m, k, c) = sum_n w_n Y(m, n, c) e^{-j 2 pi k n / nfft} / sqrt(sum w^2)
%   nfft >= N zero-pads (finer sampling of the same filters). fftshift puts zero Doppler at
%   index floor(nfft/2)+1; the matching axis is core.doppler.config's cfg.sp.fd_hz. Dividing by
%   sqrt(sum w^2) keeps unit-power noise at unit power, so a target on a bin gains
%   (sum w)^2 / sum w^2 = N x taper loss.
%   Fresh implementation of ref DopplerFilter.dopplerProcess with its axis and FFT-length
%   issues fixed (see wiki doppler-filter).
N = size(Y, 2);
if nfft < N, error('doppler:badParam', 'nfft = %d is shorter than N = %d pulses', nfft, N); end
w = w(:).';
Z = fftshift(fft(Y .* w, nfft, 2), 2) / sqrt(sum(w.^2));
end
