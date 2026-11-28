function T = checkTargets(T, id)
%CHECKTARGETS  Check a target struct array against core.scene.targetSchema (at most 8).
%   Missing fields get their defaults; an empty array means no targets (noise only).
S = core.scene.targetSchema();
if isempty(T)
    T = repmat(core.scene.makeTarget(), 0, 1);
    return
end
if ~isstruct(T), error(id, 'targets must be a struct array (core.scene.makeTarget)'); end
if numel(T) > 8, error(id, 'At most 8 targets'); end
T = T(:);
out = repmat(core.scene.makeTarget(), numel(T), 1);
for k = 1:numel(T)
    tk = T(k);
    for f = fieldnames(tk).'
        if ~isfield(out, f{1}), error(id, 'Target %d: unknown field "%s"', k, f{1}); end
    end
    out(k) = core.scene.checkParams(tk, S, id);
end
T = out;
end
