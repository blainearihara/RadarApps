function [Zamf, Zace, info] = jdl(Xdf, bf)
%JDL  Joint-domain localized post-Doppler STAP (Wang & Cai 1994): AMF and ACE maps.
%   [Zamf, Zace, info] = core.beam.jdl(Xdf, bf), Xdf [range x Doppler (fftshifted) x channel]
%   Adapted from ref/JdlStap.m (Blaine Arihara, 2026-12-06): same estimator, with steering from
%   core.beam.steering and zero-padded Doppler FFTs (LPR bins bf.s apart, offsets / nfft).
%   - nAng orthogonal beams (one DFT beamwidth apart) around the beam azimuth and nDop adjacent
%     Doppler bins form each cell's localized processing region: nAng x nDop weights.
%   - Covariance per cell from a sliding window of `train` cells each side, the cell under test
%     and `guard` cells either side excluded, loaded with load x noise power x the LPR noise
%     covariance (adjacent tapered bins are correlated); noise power = median beam power / ln 2.
%   - AMF = |t' R^-1 z|^2 / (t' R^-1 t),  ACE = AMF / (z' R^-1 z).
[num_rng, num_dop, num_chan] = size(Xdf);
lpr = bf.steer(bf.jdl.lprAz_deg);
lpr = lpr ./ vecnorm(lpr);                                   % [num_chan x num_ang] LPR beams
num_ang = size(lpr, 2);
dop_off = ((1:bf.jdl.nDop) - (bf.jdl.nDop + 1)/2) * bf.s;
num_lpr_dop = numel(dop_off);
win = bf.w(:);
E   = exp(2i*pi * (0:numel(win)-1).' * dop_off / num_dop);
dop_resp = (win.' * conj(E)).';                              % LPR bins' response to the centre bin
dop_cov  = (E' * (win.^2 .* E)) / sum(win.^2);               % noise correlation between them
T = kron(lpr' * bf.A, dop_resp);                             % [num_dof x num_beams]
load_shape = kron(lpr' * lpr, dop_cov);
[num_dof, num_beams] = size(T);

% LPR beams, then snapshots: num_lpr_dop adjacent Doppler bins (circular) x num_ang beams
Y = reshape(reshape(Xdf, [], num_chan) * conj(lpr), num_rng, num_dop, num_ang);
Z = zeros(num_rng, num_dop, num_lpr_dop, num_ang);
for j = 1:num_lpr_dop
    Z(:, :, j, :) = reshape(circshift(Y, -dop_off(j), 2), num_rng, num_dop, 1, num_ang);
end
Z = reshape(Z, num_rng, num_dop, num_dof);                  % Doppler index fastest

noise_pow = median(abs(Y(:)).^2) / log(2);
load_mat  = bf.jdl.load * noise_pow * load_shape;

% Sliding-window covariance per cell (cell under test and guards excluded), all cells solved at once
span      = bf.jdl.train + bf.jdl.guard;
guard     = bf.jdl.guard;
num_cells = movsum(ones(num_rng, 1), [span span]) - movsum(ones(num_rng, 1), [guard guard]);
chunk     = max(1, floor(2^22 / (num_rng * num_dof^2)));    % Doppler bins per pass (~64 MB)
Zamf = zeros(num_rng, num_dop, num_beams);
Zace = zeros(num_rng, num_dop, num_beams);
for d0 = 1:chunk:num_dop
    dop   = d0:min(d0 + chunk - 1, num_dop);
    cells = num_rng * numel(dop);
    Zc    = Z(:, dop, :);
    O     = Zc .* conj(reshape(Zc, num_rng, numel(dop), 1, num_dof));    % z z' per cell
    R     = (movsum(O, [span span], 1) - movsum(O, [guard guard], 1)) ./ num_cells ...
            + reshape(load_mat, 1, 1, num_dof, num_dof);
    R     = permute(reshape(R, cells, num_dof, num_dof), [2 3 1]);
    z     = permute(reshape(Zc, cells, num_dof), [2 3 1]);
    X     = pagemldivide(R, cat(2, repmat(T, 1, 1, cells), z));          % [R\T, R\z]
    Rz    = X(:, end, :);
    tRz   = pagemtimes(T, 'ctranspose', Rz, 'none');
    tRt   = permute(real(sum(conj(T) .* X(:, 1:num_beams, :), 1)), [2 1 3]);
    zRz   = real(sum(conj(z) .* Rz, 1));
    amf   = abs(tRz).^2 ./ tRt;
    Zamf(:, dop, :) = reshape(permute(amf, [3 1 2]), num_rng, numel(dop), num_beams);
    Zace(:, dop, :) = reshape(permute(amf ./ zRz, [3 1 2]), num_rng, numel(dop), num_beams);
end
info = struct('lpr', lpr, 'T', T, 'dop_off', dop_off, 'dop_resp', dop_resp, 'load_mat', load_mat, ...
    'noise_pow', noise_pow);
end
