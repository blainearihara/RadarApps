function p = defaultParams()
%DEFAULTPARAMS  Default scenario: GetParams look 1 (PRF 820 Hz, d = 0.15, B = 0.5 MHz) with an
%   up-chirp LFM, no window, and one 0 dB target at 40% of the PRI. Noise and eclipse off.
S = core.paramSchema();
p = struct();
for k = 1:numel(S), p.(S(k).name) = S(k).default; end
p.targets = core.makeTargets([], [], [], []);
[~, der] = core.validateParams(p);
p.targets = core.makeTargets(0.4 * der.PRI_s, 0, 0, 0);
end
