function [Zamf, Zace, info] = jdl(Xdf, bf, beams)
%JDL  Joint-domain localized post-Doppler STAP (Wang & Cai 1994): AMF and ACE maps.
%   [Zamf, Zace, info] = core.beam.jdl(Xdf, bf, beams), Xdf [range x Doppler (fftshifted) x
%   channel]; only the output beams listed in beams are computed (the others stay NaN).
%   Adapted from ref/JdlStap.m (Blaine Arihara, 2026-12-06): same estimator, with
%   - each output beam's own localized processing region (LPR): bf.jdl.nAng beams one DFT
%     beamwidth apart centred on it (bf.jdl.lprAz_deg(:, b); Blaine 2026-12-07. The reference
%     centres one LPR on the steering angle, so output beams outside it have zero steering);
%   - steering from core.beam.steering and zero-padded Doppler FFTs (LPR bins bf.s apart).
%   Per output beam b and cell: nAng x nDop snapshot z (Doppler index fastest), covariance from
%   bf.jdl.train cells each side (the cell and bf.jdl.guard cells either side excluded), loaded
%   with load x noise power x the LPR noise covariance (adjacent tapered bins are correlated);
%   noise power = median LPR-beam power / ln 2.
%     AMF = |t' R^-1 z|^2 / (t' R^-1 t),  ACE = AMF / (z' R^-1 z)
[num_rng, num_dop, num_chan] = size(Xdf);
nb = size(bf.A, 2);
if nargin < 3, beams = 1:nb; end
dop_off = ((1:bf.jdl.nDop) - (bf.jdl.nDop + 1)/2) * bf.s;
num_lpr_dop = numel(dop_off);
win = bf.w(:);
E   = exp(2i*pi * (0:numel(win)-1).' * dop_off / num_dop);
dop_resp = (win.' * conj(E)).';                              % LPR bins' response to the centre bin
dop_cov  = (E' * (win.^2 .* E)) / sum(win.^2);               % noise correlation between them
span  = bf.jdl.train + bf.jdl.guard;
guard = bf.jdl.guard;
num_cells = movsum(ones(num_rng, 1), [span span]) - movsum(ones(num_rng, 1), [guard guard]);
Xr = reshape(Xdf, [], num_chan);
Zamf = nan(num_rng, num_dop, nb);
Zace = nan(num_rng, num_dop, nb);
info = struct('lpr', {cell(1, nb)}, 'T', {cell(1, nb)}, 'load_mat', {cell(1, nb)}, 'noise_pow', nan(1, nb), ...
    'dop_off', dop_off, 'dop_resp', dop_resp, 'dop_cov', dop_cov);
for b = beams(:).'
    lpr = bf.steer(bf.jdl.lprAz_deg(:, b));
    lpr = lpr ./ vecnorm(lpr);                               % [num_chan x num_ang] LPR beams
    num_ang = size(lpr, 2);
    T = kron(lpr' * bf.A(:, b), dop_resp);                   % [num_dof x 1]
    num_dof = numel(T);
    % LPR beams, then snapshots: num_lpr_dop adjacent Doppler bins (circular) x num_ang beams
    Y = reshape(Xr * conj(lpr), num_rng, num_dop, num_ang);
    Z = zeros(num_rng, num_dop, num_lpr_dop, num_ang);
    for j = 1:num_lpr_dop
        Z(:, :, j, :) = reshape(circshift(Y, -dop_off(j), 2), num_rng, num_dop, 1, num_ang);
    end
    Z = reshape(Z, num_rng, num_dop, num_dof);              % Doppler index fastest
    noise_pow = median(abs(Y(:)).^2) / log(2);
    load_mat  = bf.jdl.load * noise_pow * kron(lpr' * lpr, dop_cov);
    % Sliding-window covariance per cell (cell under test and guards excluded), solved at once
    chunk = max(1, floor(2^22 / (num_rng * num_dof^2)));    % Doppler bins per pass (~64 MB)
    for d0 = 1:chunk:num_dop
        dop   = d0:min(d0 + chunk - 1, num_dop);
        cells = num_rng * numel(dop);
        Zc    = Z(:, dop, :);
        O     = Zc .* conj(reshape(Zc, num_rng, numel(dop), 1, num_dof));    % z z' per cell
        R     = (movsum(O, [span span], 1) - movsum(O, [guard guard], 1)) ./ num_cells ...
                + reshape(load_mat, 1, 1, num_dof, num_dof);
        R     = permute(reshape(R, cells, num_dof, num_dof), [2 3 1]);
        z     = permute(reshape(Zc, cells, num_dof), [2 3 1]);
        X     = pagemldivide(R, cat(2, repmat(T, 1, 1, cells), z));          % [R\t, R\z]
        tRz   = pagemtimes(T, 'ctranspose', X(:, 2, :), 'none');
        tRt   = real(sum(conj(T) .* X(:, 1, :), 1));
        zRz   = real(sum(conj(z) .* X(:, 2, :), 1));
        amf   = abs(tRz).^2 ./ tRt;
        Zamf(:, dop, b) = reshape(amf, num_rng, numel(dop));
        Zace(:, dop, b) = reshape(amf ./ zRz, num_rng, numel(dop));
    end
    info.lpr{b} = lpr;  info.T{b} = T;  info.load_mat{b} = load_mat;  info.noise_pow(b) = noise_pow;
end
end
