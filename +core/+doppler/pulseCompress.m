function Y = pulseCompress(X, r)
%PULSECOMPRESS  Matched filter along fast time of every pulse and channel (noise-normalized).
%   Y = core.doppler.pulseCompress(X, r), X [samples x pulses x channels], r = reference pulse
%     y(m) = sum_j x(m + j) r*(j) / sqrt(sum |r|^2)      circular over one PRI
%   Correlation form with the filter latency removed (as core.matchedFilter), so an echo that
%   starts at sample d peaks at sample d and R = c t / 2 holds on the output too. Dividing by
%   sqrt(sum |r|^2) keeps unit-power noise at unit power, so the peak power of a target is its
%   SNR (0 dB = the noise floor).
L = size(X, 1);
H = conj(fft(r(:), L)) / sqrt(sum(abs(r).^2));
Y = ifft(fft(X) .* H);
end
