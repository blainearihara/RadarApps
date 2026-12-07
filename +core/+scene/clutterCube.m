function [C, ct] = clutterCube(cfg, sc)
%CLUTTERCUBE  Ground-clutter IQ cube [fast-time sample x pulse x channel] of one CPI, on the
%   grid and noise scale of core.scene.dataCube so the two add directly.
%   [C, ct] = core.scene.clutterCube(cfg, sc)
%   Adapted from ref/GenerateClutterCube.m (Blaine Arihara, 2026-12-06), constant-gamma model
%   (Ward 1994). The ground is cut into rings one range bin thick, from the ownship altitude h
%   to the radar horizon sqrt(2 Re h + h^2), and each ring into patches every 0.25 deg of
%   azimuth. Each patch is a stationary scatterer with
%     sigma = gamma sin(graze) R dphi dR                      (m^2)
%     CNR   from the range equation with the transmit gain toward the patch (core.scene.rangeEquation)
%     field on channel c: sqrt(CNR g_e E^2 / N_T) S_c / sqrt(M_c) g,  g ~ CN(0, 1) each CPI
%           (the channel sums S_c of core.scene.arrayGains, as for a target)
%     slow time: exp(j 2 pi f_d t_n),  f_d = 2 (v_own . u) / lambda   (Hz, > 0 closing)
%   A ring's patches sum into one [pulse x channel] snapshot at the ring's (ambiguous) range
%   sample; the transmitted pulse is then applied to every ring at once by an FFT circular
%   convolution along fast time. Geometry at the CPI start; the ownship's motion within the CPI
%   moves a ring by less than a range bin. Spherical earth (Re = 6371 km) unless flatEarth:
%     el    = -asin(h/R (1 - h/(2(Re+h))) + R/(2(Re+h)))      depression of the line of sight
%     graze =  asin(h/R (1 + h/(2Re)) - R/(2Re))
%   Patches below -60 dB per channel per pulse are dropped (they stay under the noise after
%   every processing gain), and so is the half-space behind the array when the element pattern
%   has no gain there. Not modelled (unlike the reference): Doppler within the pulse.
%   ct: R_m (ring ranges), mlcFd_hz / mlcAz_deg (Doppler and body azimuth of each ring's
%   strongest patch on the beam side), cnr_db (ring CNR per channel per pulse, after the matched
%   filter, all patches), horizon_m.
w = cfg.wave;  a = cfg.ant;
L = w.N_PRI;  N = w.N;  Nc = a.numChan;  NT = w.N_T;  dR = w.rngBin_m;
Re = cfg.clut.earthRadius_m;
pos = sc.own.pos_m(1, :);  vel = sc.own.vel_mps(1, :);
[ax, ay, az] = core.scene.bodyAxes(sc.own.heading_deg(1), sc.own.pitch_deg(1));
h = max(pos(3), 0);
horizon_m = sqrt(2*Re*h + h^2);
R = (floor(h/dR) + 1 : floor(horizon_m/dR)) * dR;
if cfg.clut.flatEarth
    el    = -asind(h ./ R);
    graze =  asind(h ./ R);
else
    el    = -asind(h./R * (1 - h/(2*(Re + h))) + R/(2*(Re + h)));
    graze =  asind(h./R * (1 + h/(2*Re)) - R/(2*Re));
end
dphi = deg2rad(cfg.clut.azStep_deg);
sig_db = 10*log10(10^(cfg.clut.gamma_db/10) * max(sind(graze), 0) .* R * dphi * dR);
bin = mod(round(R / dR), L) + 1;                     % R_unamb = L dR: ambiguous range sample
beta = sc.own.heading_deg(1) + (-180 : cfg.clut.azStep_deg : 180 - cfg.clut.azStep_deg).';   % ENU azimuth
rs = RandStream('threefry', 'Seed', cfg.sim.seed);  rs.Substream = 7;   % clutter draw (noise uses substream 1)
I = complex(zeros(L, N * Nc));
nr = numel(R);
ct = struct('R_m', R, 'mlcFd_hz', nan(1, nr), 'mlcAz_deg', nan(1, nr), 'cnr_db', -Inf(1, nr), 'horizon_m', horizon_m);
iM = 1 ./ sqrt(max(a.Malive, 1)).';
front = ~strcmp(a.elem.element, 'Isotropic') || a.elem.backBaffle;   % element has no gain behind the array
n1 = 16;  n2 = ceil(N / n1);                         % exp(j 2 pi f_d t_n), t_n = (i1 + n1 i2) PRI from the CPI start: 27 exps, not N
for r = 1:nr
    U  = [sind(beta) * cosd(el(r)), cosd(beta) * cosd(el(r)), repmat(sind(el(r)), numel(beta), 1)];   % ENU LOS
    b  = [U * ax.', U * ay.', U * az.'];             % body [right nose up]
    if front, U = U(b(:,2) >= 0, :);  b = b(b(:,2) >= 0, :); end
    azb = atan2d(b(:,1), b(:,2));  elb = asind(b(:,3));
    [Gt, ~, ~, ~, S, E2] = core.scene.arrayGains(cfg, azb, elb);
    cnr = 10.^(core.scene.rangeEquation(cfg, R(r), Gt, 1, sig_db(r)) / 10);   % unit receive gain
    F  = sqrt(cnr * a.ge .* E2 / NT) .* S .* iM;      % expected field per channel
    pw = sum(abs(F).^2, 2) * NT;                      % patch CNR summed over channels
    k  = pw > 1e-6 * Nc;                              % drop patches below -60 dB per channel (invisible)
    if ~any(k), continue; end
    F = F(k, :);  pw = pw(k);  azb = azb(k);
    fd = 2 * (U(k, :) * vel.') / w.lambda_m;
    g  = complex(randn(rs, nnz(k), 1), randn(rs, nnz(k), 1)) / sqrt(2);
    E  = reshape(exp(2i*pi * (0:n1-1).' * w.pri_s * fd.'), n1, 1, []) .* ...
         reshape(exp(2i*pi * (0:n2-1).' * n1 * w.pri_s * fd.'), 1, n2, []);
    E  = reshape(E, n1 * n2, []);
    snap = E(1:N, :) * (g .* F);                      % [pulse x channel]
    I(bin(r), :) = I(bin(r), :) + snap(:).';
    ct.cnr_db(r) = 10*log10(sum(pw) / Nc);
    side = cosd(azb - a.beamAz_deg) > 0;
    if any(side)
        [~, i] = max(pw .* side);
        ct.mlcFd_hz(r) = fd(i);  ct.mlcAz_deg(r) = azb(i);
    end
end
C = reshape(ifft(fft(I) .* fft(w.wf.s_tx(:), L)), L, N, Nc);
end
