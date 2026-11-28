function p = checkParams(p, S, id)
%CHECKPARAMS  Fill missing fields from a schema and check every value against it.
%   p = core.scene.checkParams(p, S, id) errors with identifier id on a bad value.
%   Choice rows are canonicalized (case-insensitive match), logical rows cast to logical,
%   numeric rows must be finite real scalars inside [min, max].
for k = 1:numel(S)
    n = S(k).name;
    if ~isfield(p, n), p.(n) = S(k).default; end
    v = p.(n);
    if ~isempty(S(k).choices)
        if ~(ischar(v) || isstring(v)) || ~any(strcmpi(v, S(k).choices))
            error(id, '%s must be one of: %s', n, strjoin(S(k).choices, ', '));
        end
        p.(n) = S(k).choices{find(strcmpi(v, S(k).choices), 1)};
    elseif islogical(S(k).default)
        if ~isscalar(v) || ~(islogical(v) || isnumeric(v))
            error(id, '%s must be true/false', n);
        end
        p.(n) = logical(v);
    else
        if ~isnumeric(v) || ~isscalar(v) || ~isreal(v) || ~isfinite(v)
            error(id, '%s must be a finite real scalar', n);
        end
        if v < S(k).min || v > S(k).max
            error(id, '%s = %g %s is outside [%g, %g]', n, v, S(k).unit, S(k).min, S(k).max);
        end
        p.(n) = double(v);
    end
end
end
