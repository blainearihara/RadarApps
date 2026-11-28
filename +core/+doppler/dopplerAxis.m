function fd_hz = dopplerAxis(nfft, prf_hz)
%DOPPLERAXIS  Doppler frequency of each fftshifted FFT bin, zero Doppler centred.
%   fd_hz = core.doppler.dopplerAxis(nfft, prf_hz)
%     fd_k = k PRF / nfft,  k = -floor(nfft/2) ... ceil(nfft/2) - 1      (column)
%   fftshift moves bin 0 to index floor(nfft/2)+1 for even and odd nfft alike, which is where
%   k = 0 sits here. (ref DopplerFilter applied a second fftshift to an already centred axis,
%   which mislabels the bins; wiki doppler-filter.)
fd_hz = (-floor(nfft/2):ceil(nfft/2)-1).' * prf_hz / nfft;
end
