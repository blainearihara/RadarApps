function r = cellResponse(bf, Z, out, row, col, az_deg, ib)
%CELLRESPONSE  Angle cut of one range-Doppler cell: response across steering angle and the
%   adapted pattern of output beam ib.
%   r = core.beam.cellResponse(bf, Z, out, row, col, az_deg, ib)
%     out     core.beam.process output for the same Z and bf (its weights and loading)
%     r.scan     [T x 1] the method's output at this cell, steered to each az (same scale as out.P)
%     r.pattern  [T x 1] |w' v(az)|^2: response of beam ib's weights at this cell to a unit
%                target from az (v = steering, times the cell's Doppler response for STAP)
%     r.atBeams  [nb x 1] the scan at the output beams (equals out.P(row, col, :))
%   The STAP covariance of the cell is formed directly from its training snapshots, an
%   independent check of the fast map code (BeamCoreTest).
az = az_deg(:);
V  = bf.steer(az);                                   % Nc x T
Vb = bf.A;
x  = reshape(Z(row, col, :), [], 1);
switch bf.method
    case 'conventional'
        W = unitNorm(bf.taper .* V);
        r.scan = abs(W' * x).^2;
        r.pattern = abs(out.info.W(:, ib)' * V).^2.';
        r.atBeams = abs(out.info.W' * x).^2;
    case 'mvdr'
        R = out.info.R;
        Wv = R \ unitNorm(bf.taper .* V);                  % MVDR weights (scale cancels below)
        r.scan = abs(Wv' * x).^2 ./ sum(abs(Wv).^2, 1).';   % noise-normalized, as out.P
        r.pattern = abs(out.info.W(:, ib)' * V).^2.';
        r.atBeams = abs(out.info.W' * x).^2 ./ sum(abs(out.info.W).^2, 1).';
    case 'multibin'
        I = out.info;  [~, nd, Nc] = size(Z);
        b = ceil(row / bf.mb.cut);
        iv = I.train_iv{b};
        tr = [iv(1,1):iv(1,2), iv(2,1):iv(2,2)];
        bins = mod(col - 1 + I.offsets, nd) + 1;
        snap = @(rows) reshape(permute(Z(rows, bins, :), [3 2 1]), Nc * numel(bins), []);   % channel fastest
        Yt = snap(tr);
        R = (Yt * Yt') / numel(tr) + I.loading;
        d = I.D(bins, col);
        stv = @(A) reshape(reshape(A, Nc, 1, []) .* d.', Nc * numel(bins), []);              % kron(d, a)
        [r.scan, r.pattern, r.atBeams] = adaptive(R, stv(V), stv(Vb), snap(row), ib, I.shrink);

    case 'jdl'
        I = out.info;  [L, nd, Nc] = size(Z);
        span = bf.jdl.train + bf.jdl.guard;
        tr = [max(1, row - span):row - bf.jdl.guard - 1, row + bf.jdl.guard + 1:min(L, row + span)];
        bins = mod(col - 1 + I.dop_off, nd) + 1;
        snap = @(rows) reshape(permute(reshape(reshape(Z(rows, bins, :), [], Nc) * conj(I.lpr), ...
            numel(rows), numel(bins), []), [2 3 1]), [], numel(rows));                    % Doppler fastest
        Yt = snap(tr);
        R = (Yt * Yt') / numel(tr) + I.load_mat;
        stv = @(A) kron(I.lpr' * A, I.dop_resp);
        [r.scan, r.pattern, r.atBeams] = adaptive(R, stv(V), stv(Vb), snap(row), ib, 1);
end
end

function W = unitNorm(W)
W = W ./ vecnorm(W);
end

function [scan, pattern, atBeams] = adaptive(R, T, Tb, z, ib, shrink)
% AMF = shrink |t' R^-1 z|^2 / (t' R^-1 t) for every column t; adapted pattern of beam ib.
Rz = R \ z;
amf = @(T) shrink * abs(T' * Rz).^2 ./ real(sum(conj(T) .* (R \ T), 1)).';
scan = amf(T);
atBeams = amf(Tb);
w = R \ Tb(:, ib);
pattern = abs(w' * T).^2.';
end
