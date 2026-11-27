function tn = makeTones(freq_hz, amp, phase_deg, on)
%MAKETONES Build a tone list for the FFT Explorer.
%   tn = core.fft.makeTones(freq_hz, amp, phase_deg)        all tones on
%   tn = core.fft.makeTones(freq_hz, amp, phase_deg, on)
%   Each tone is A cos(2 pi f t + phi) for a real signal, or A e^{j(2 pi f t + phi)}
%   for a complex one. Scalars expand to the length of freq_hz.
n = numel(freq_hz);
if nargin < 4, on = true; end
if n == 0
    tn = struct('freq_hz', {}, 'amp', {}, 'phase_deg', {}, 'on', {});
    return
end
ex = @(v) num2cell(v(:).');
if isscalar(amp), amp = repmat(amp, 1, n); end
if isscalar(phase_deg), phase_deg = repmat(phase_deg, 1, n); end
if isscalar(on), on = repmat(logical(on), 1, n); end
tn = struct('freq_hz', ex(freq_hz), 'amp', ex(amp), 'phase_deg', ex(phase_deg), 'on', ex(logical(on)));
end
