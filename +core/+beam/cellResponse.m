function r = cellResponse(bf, Z, out, row, col, az_deg, ib)
%CELLRESPONSE  Angle cut of one range-Doppler cell: response across steering angle and the
%   adapted pattern of output beam ib.
%   r = core.beam.cellResponse(bf, Z, out, row, col, az_deg, ib)
%     out        core.beam.process output for the same Z and bf (weights, loading; beam ib done)
%     r.scan     [T x 1] the method's output at this cell steered to each az (same scale as out.P)
%     r.pattern  [T x 1] |w' v(az)|^2: response of beam ib's weights at this cell to a unit
%                target from az (v = steering, times the cell's Doppler response for STAP)
%     r.atBeams  [nb x 1] the output at the beams computed (equals out.P(row, col, :)), else NaN
%   STAP covariances of the cell are formed directly from its training snapshots, an
%   independent check of the fast map code (BeamCoreTest). JDL's scan centres the LPR on every
%   steering angle, as its output beams do; its loading uses the noise power of beam ib.
az = az_deg(:);
V  = bf.steer(az);                                   % Nc x T
x  = reshape(Z(row, col, :), [], 1);
nb = size(bf.A, 2);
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
        z = snap(row);
        amf = @(T) I.shrink * abs(T' * (R \ z)).^2 ./ real(sum(conj(T) .* (R \ T), 1)).';
        r.scan = amf(stv(V));
        r.atBeams = amf(stv(bf.A));
        w = R \ stv(bf.A(:, ib));
        r.pattern = abs(w' * stv(V)).^2.';
    case 'jdl'
        I = out.info;  [L, nd, Nc] = size(Z);
        span = bf.jdl.train + bf.jdl.guard;
        tr = [max(1, row - span):row - bf.jdl.guard - 1, row + bf.jdl.guard + 1:min(L, row + span)];
        bins = mod(col - 1 + I.dop_off, nd) + 1;
        Zr = reshape(Z([tr row], bins, :), [], Nc);         % training cells and the cell, LPR bins
        nt = numel(tr);
        cellAmf = @(lpr, t, np) jdlCell(Zr, nt, numel(bins), lpr, t, bf.jdl.load * np * kron(lpr' * lpr, I.dop_cov));
        lprOf = @(az1) unitNorm(bf.steer(asind(min(max(sind(az1) + bf.jdl.uOff, -1), 1))));
        np = I.noise_pow(ib);
        r.scan = zeros(numel(az), 1);
        for i = 1:numel(az)
            lpr = lprOf(az(i));
            r.scan(i) = cellAmf(lpr, kron(lpr' * V(:, i), I.dop_resp), np);
        end
        r.atBeams = nan(nb, 1);
        for b = find(out.done)
            r.atBeams(b) = cellAmf(I.lpr{b}, I.T{b}, I.noise_pow(b));
        end
        [~, w] = cellAmf(I.lpr{ib}, I.T{ib}, np);
        r.pattern = abs(w' * kron(I.lpr{ib}' * V, I.dop_resp)).^2.';
end
end

function W = unitNorm(W)
W = W ./ vecnorm(W);
end

function [a, w] = jdlCell(Zr, nt, nd, lpr, t, load_mat)
% JDL at one cell with one LPR: Zr = [training cells; the cell] x LPR bins x channels (rows),
% snapshot = LPR beams x Doppler bins, Doppler index fastest; AMF and the weights R^-1 t.
Y = reshape(permute(reshape(Zr * conj(lpr), nt + 1, nd, []), [2 3 1]), [], nt + 1);
R = (Y(:, 1:nt) * Y(:, 1:nt)') / nt + load_mat;
w = R \ t;
a = abs(w' * Y(:, end))^2 / real(t' * w);
end
