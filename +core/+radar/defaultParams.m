function p = defaultParams()
%DEFAULTPARAMS  Default Radar App Explorer parameters (core.radar.paramSchema) and one target.
S = core.radar.paramSchema();
p = struct();
for k = 1:numel(S), p.(S(k).name) = S(k).default; end
p.targets = core.scene.makeTarget();
end
