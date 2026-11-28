function p = defaultParams()
%DEFAULTPARAMS  Default Doppler Filter Explorer parameters: GetParams look 1 (470 MHz, PRF
%   820 Hz, CPI 0.2 s, duty 0.15, B 0.5 MHz, fs = 2B, tangent NLFM, Chebyshev tapers), 60
%   elements in 10 channels, and the narwal_acc ownship and Target 1 (60 nmi, in the beam centre).
S = core.doppler.paramSchema();
p = struct();
for k = 1:numel(S), p.(S(k).name) = S(k).default; end
p.targets = core.scene.makeTarget();
end
