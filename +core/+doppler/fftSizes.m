function n = fftSizes(N)
%FFTSIZES  The Doppler FFT sizes the slider steps through for N pulses.
%   n = core.doppler.fftSizes(N) = [N, P, 2P, 4P, 8P], P = 2^nextpow2(N)
%   Stop 0 = no zero padding; stop 1 = the next power of 2 (what ref DopplerFilter intended).
P = 2^nextpow2(N);
n = [N, P, 2*P, 4*P, 8*P];
end
