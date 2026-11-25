function [p, der] = validateParams(p)
%VALIDATEPARAMS Check parameters against the schema and compute derived values.
%   [p, der] = core.array.validateParams(p) errors (identifier
%   'arr:badParam') on any out-of-range value. der holds lambda_m, k etc.
s = core.array.paramSchema();
d = core.array.defaultParams();
for k = 1:numel(s)
    n = s(k).name;
    if ~isfield(p, n), p.(n) = d.(n); end
    v = p.(n);
    if ~isempty(s(k).choices)
        if ~(ischar(v) || isstring(v)) || ~any(strcmp(char(v), s(k).choices))
            error('arr:badParam', '%s must be one of: %s', n, strjoin(s(k).choices, ', '));
        end
        p.(n) = char(v);
    elseif islogical(s(k).default)
        if ~(isscalar(v) && (islogical(v) || isnumeric(v)))
            error('arr:badParam', '%s must be true/false', n);
        end
        p.(n) = logical(v);
    else
        if ~(isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v))
            error('arr:badParam', '%s must be a finite real scalar', n);
        end
        if v < s(k).min || v > s(k).max
            error('arr:badParam', '%s = %g is outside [%g, %g] %s', n, v, s(k).min, s(k).max, s(k).unit);
        end
    end
end
intNames = {'nRows','nCols','ringN','nbar','phaseBits','subRows','subCols'};
for k = 1:numel(intNames)
    p.(intNames{k}) = round(p.(intNames{k}));
end
if ~isfield(p, 'failed'), p.failed = []; end
p.failed = unique(round(p.failed(:)))';

c = physconst('LightSpeed');
der = struct();
der.c = c;
der.lambda_m = c / p.fc_hz;              % design wavelength
der.lambdaOp_m = c / p.f_hz;             % operating wavelength
der.k = 2*pi / der.lambdaOp_m;           % operating wavenumber
der.kc = 2*pi / der.lambda_m;            % design wavenumber
der.u0 = core.array.azel2u(p.steerAz_deg, p.steerEl_deg);
end
