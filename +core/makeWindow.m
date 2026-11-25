function w = makeWindow(name, n)
%MAKEWINDOW  Amplitude window of length n (column), with the same settings as
%   ref/WaveformGenerator.applyWindow so results are comparable. Needs Signal Processing Toolbox.
switch lower(name)
    case 'none',      w = ones(n, 1);
    case 'hamming',   w = hamming(n);
    case 'hann',      w = hann(n);
    case 'blackman',  w = blackman(n);
    case 'kaiser',    w = kaiser(n, 4);           % beta = 4
    case 'tukey',     w = tukeywin(n, 0.25);      % 25% cosine taper
    case 'taylor',    w = taylorwin(n, 5, -30);   % nbar = 5, -30 dB
    case 'chebyshev', w = chebwin(n, 60);         % -60 dB equiripple (GetParams pc_taper)
    otherwise, error('core:badParam', 'Unknown window "%s"', name);
end
w = w(:);
end
