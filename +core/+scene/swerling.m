function F = swerling(model, rs)
%SWERLING  RCS power fluctuation factor for one CPI (mean 1).
%   F = core.scene.swerling(model, rs), rs = RandStream
%   Convention of ref/utils/calcPdPfa.m and verify_calcPdPfa.m (vetted against MATLAB's
%   shnidman; Blaine 2026-11-28): the CPI is the unit, and the RCS is constant over the pulses of
%   a CPI for every model. Models 1/3 hold it over the CPIs of a look, 2/4 decorrelate it from
%   CPI to CPI, so a single-CPI scene draws one factor per CPI:
%     0      F = 1                      nonfluctuating
%     1 - 4  F = -ln(U), U ~ U(0,1)     exponential power, mean 1 (as in verify_calcPdPfa)
%   Replaces ref/SwerlingFactor.m, whose 3/4 branch has mean 0.56.
if model == 0
    F = 1;
else
    F = -log(rand(rs) + eps);
end
end
