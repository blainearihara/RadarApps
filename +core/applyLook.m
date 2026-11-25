function p = applyLook(p, k)
%APPLYLOOK  Set the pulse width from GetParams look k: T = duty / prf_hz(k).
gp = core.getParamsDefaults();
p.look = k;
p.pw_s = p.duty / gp.prf_hz(k);
end
