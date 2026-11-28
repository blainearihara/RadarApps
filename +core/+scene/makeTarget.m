function t = makeTarget(varargin)
%MAKETARGET  One target struct with the core.scene.targetSchema defaults.
%   t = core.scene.makeTarget()                       narwal_acc Target 1
%   t = core.scene.makeTarget('range_m', 9e4, ...)    name/value overrides
%   Concatenate for several targets: [makeTarget(), makeTarget('range_m', 1e5)].
S = core.scene.targetSchema();
t = struct();
for k = 1:numel(S), t.(S(k).name) = S(k).default; end
for k = 1:2:numel(varargin)
    if ~isfield(t, varargin{k}), error('scene:badParam', 'Unknown target field "%s"', varargin{k}); end
    t.(varargin{k}) = varargin{k+1};
end
end
