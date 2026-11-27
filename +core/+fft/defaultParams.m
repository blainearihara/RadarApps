function p = defaultParams()
%DEFAULTPARAMS Default FFT Explorer parameters: one 1 V tone at 125 Hz, exactly on
%   bin 8 of a 64-point record sampled at 1 kHz (bin spacing 15.625 Hz).
s = core.fft.paramSchema();
p = struct();
for k = 1:numel(s)
    p.(s(k).name) = s(k).default;
end
p.tones = core.fft.makeTones(125, 1, 0);
end
