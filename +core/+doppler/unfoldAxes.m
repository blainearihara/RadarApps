function u = unfoldAxes(cfg)
%UNFOLDAXES  Axes of the unfolded range x range-rate map over the extents of interest.
%   u = core.doppler.unfoldAxes(cfg). The folded map covers one unambiguous interval in range
%   (0 ... R_unamb, R_unamb = c PRI / 2) and one in range rate (an interval of lambda PRF / 2).
%   A target at range R + k R_unamb or range rate Rdot + m lambda PRF/2 lands in the same cell,
%   so the unfolded map tiles the folded one: range sample i of the folded map is repeated at
%   R_i + k R_unamb, range-rate bin j at Rdot_j + m lambda PRF/2, for every k, m whose copy lies
%   inside [rMin_m, rMax_m] x [rdotMin_mps, rdotMax_mps] (Blaine 2026-11-29).
%     range_m  unfolded range of each row (ascending)      ri  folded range sample of each row
%     rdot_mps unfolded range rate of each column (asc.)   ci  column of the sorted folded map
%     ord      folded Doppler bins in ascending range rate (sorted map = P(:, ord))
%     nAmbR, nAmbD   ambiguity intervals touched in range and in range rate
%     bR_m, bD_mps   interval edges inside the extents (for dashed lines / planes)
%   Without Doppler filtering the columns are the N pulses (no range-rate unfolding).
w = cfg.wave;  sp = cfg.sp;  p = cfg.p;

% ---- range: R = R_i + k R_unamb
Ru = w.Runamb_m;  r = w.range_m(:);
k = ceil((p.rMin_m - r(end)) / Ru) : floor((p.rMax_m - r(1)) / Ru);
R = r + Ru * k;                                    % Nr x numel(k), each column one interval
ri = repmat((1:numel(r)).', 1, numel(k));
keep = R >= p.rMin_m & R <= p.rMax_m;
u.range_m = R(keep);  u.ri = ri(keep);
u.nAmbR = nnz(any(keep, 1));
b = Ru * (k(1):k(end) + 1);
u.bR_m = b(b > p.rMin_m & b < p.rMax_m);

% ---- range rate: Rdot = Rdot_j + m lambda PRF / 2
if sp.dfOn
    [rs, u.ord] = sort(sp.rdot_mps(:));
    A = sp.rdotAmb_mps;
    m = ceil((p.rdotMin_mps - rs(end)) / A) : floor((p.rdotMax_mps - rs(1)) / A);
    D = rs + A * m;
    ci = repmat((1:numel(rs)).', 1, numel(m));
    keep = D >= p.rdotMin_mps & D <= p.rdotMax_mps;
    u.rdot_mps = D(keep);  u.ci = ci(keep);
    u.nAmbD = nnz(any(keep, 1));
    b0 = (rs(end) + rs(1) + A) / 2;                % edge above the folded interval
    b = b0 + A * (m(1) - 1 : m(end));
    u.bD_mps = b(b > p.rdotMin_mps & b < p.rdotMax_mps);
else
    u.ord = (1:w.N).';  u.ci = u.ord;  u.rdot_mps = (0:w.N-1).';  u.nAmbD = 1;  u.bD_mps = [];
end
end
