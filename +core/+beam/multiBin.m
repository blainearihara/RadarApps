function [Zamf, Zace, info] = multiBin(Xdf, bf)
%MULTIBIN  Multi-bin post-Doppler STAP (Ward 1994, adjacent-bin): AMF and ACE maps.
%   [Zamf, Zace, info] = core.beam.multiBin(Xdf, bf), Xdf [range x Doppler (fftshifted) x channel]
%   Adapted from ref/MultiBinPostDopSTAP.m (Blaine Arihara, 2026-12-06): same estimator, with
%   - steering bf.A from core.beam.steering (this app's channel convention), and
%   - zero-padded Doppler FFTs: the bank takes bins s = bf.s apart (s = 1 is the reference code)
%     and the Doppler responses use the nfft grid (core.beam.dopplerResponse).
%   Snapshot of range cell r at bin k: the n_ch channels of the K bins k + s*(offsets), stacked
%     y = [x(r, k-s, :); x(r, k, :); x(r, k+s, :)],  target steering s = kron(d_k, a(theta))
%   Per block of bf.mb.cut cells, R = (R_hat + rho sigma2 Q) / (1 + rho), Q = kron(C_w, I) the
%   noise covariance shape, sigma2 the median eigenvalue of the per-bin spatial covariances;
%   with L = chol(R):  AMF = |t'z|^2 / (t't),  ACE = AMF / (z'z),  t = L\s, z = L\y.
%   Covariances come from per-segment pair Grams of bins (p, p + m s) shared by every bank.
[n_rng, n_dop, n_ch] = size(Xdf);
K = bf.mb.bank;  s = bf.s;
n_dof = K * n_ch;
n_beams = size(bf.A, 2);
offsets = ((0:K-1) - floor((K-1)/2)) * s;

[cut, train_iv] = trainingIntervals(n_rng, bf.mb.cut, bf.mb.guard, bf.mb.train);
[seg_idx, member, n_train_blk] = segments(n_rng, cut, train_iv);
n_blk = numel(cut);

Xq = permute(Xdf, [3 2 1]);                % [n_ch x n_dop x n_rng]
Xq(:, :, n_rng+1) = 0;                     % zero cell: pads segments and ragged blocks
[len_max, n_seg] = size(seg_idx);
Xs = permute(reshape(Xq(:, :, seg_idx(:)), n_ch, n_dop, len_max, n_seg), [1 3 4 2]);  % [ch x cell x seg x dop]

% Noise power: median eigenvalue of each bin's spatial covariance, median over bins
Xb   = reshape(Xs, n_ch, len_max * n_seg, n_dop);
Cbin = pagemtimes(Xb, 'none', Xb, 'ctranspose') / n_rng;
ev   = real(pageeig((Cbin + pagectranspose(Cbin)) / 2));
sigma2 = median(median(ev, 1));

D  = core.beam.dopplerResponse(bf.w, n_dop);                       % D(j,k): bin j to target at bin k
Cw = core.beam.dopplerResponse(bf.w.^2, n_dop) / sum(bf.w.^2);
c0 = floor(n_dop/2) + 1;
Q  = kron(Cw(c0 + offsets, c0 + offsets), eye(n_ch));             % same for every bin
loading = bf.mb.load * sigma2 * Q;
loading(1:n_dof+1:end) = real(diag(loading));
shrink  = 1 + bf.mb.load;
A  = reshape(bf.A, n_ch, 1, n_beams);

n_cut_max = max(cellfun(@numel, cut));
cut_pad = repmat(n_rng + 1, n_cut_max, n_blk);
for b = 1:n_blk, cut_pad(1:numel(cut{b}), b) = cut{b}; end
is_cell = cut_pad <= n_rng;

bytes_per_bin = 16 * n_ch^2 * (n_seg + K * n_blk);
chunk = max(1, floor(bf.mb.chunkBytes / bytes_per_bin));
Zamf = nan(n_rng, n_dop, n_beams);
Zace = nan(n_rng, n_dop, n_beams);
lower = struct('LT', true);
for k0 = 1:chunk:n_dop
    ks  = k0:min(k0 + chunk - 1, n_dop);
    ext = mod(ks(1) + offsets(1) - 1 : ks(end) + offsets(end) - 1, n_dop) + 1;   % bins the chunk's banks use
    Cpair = pairGrams(Xs(:, :, :, ext), member, n_train_blk, K, s);
    for k = ks
        pos = k - ks(1) + 1 + (0:K-1) * s;          % bank of bin k, as positions in ext
        R = assembleCovariance(Cpair, pos, n_ch, K) + loading;
        bins = ext(pos);
        S = reshape(A .* reshape(D(bins, k), 1, K), n_dof, n_beams);
        Y = reshape(Xq(:, bins, :), n_dof, n_rng + 1);
        amf = nan(n_cut_max, n_blk, n_beams);
        ace = amf;
        for b = 1:n_blk
            if n_train_blk(b) == 0, continue; end
            L  = chol(R(:, :, b), 'lower');
            T  = linsolve(L, S, lower);
            Z  = linsolve(L, Y(:, cut_pad(:, b)), lower);
            a  = shrink * abs(Z.' * conj(T)).^2 ./ sum(abs(T).^2, 1);
            amf(:, b, :) = reshape(a, n_cut_max, 1, n_beams);
            ace(:, b, :) = reshape(a ./ (shrink * sum(abs(Z).^2, 1).'), n_cut_max, 1, n_beams);
        end
        amf = reshape(amf, [], n_beams);
        ace = reshape(ace, [], n_beams);
        Zamf(cut_pad(is_cell), k, :) = reshape(amf(is_cell(:), :), [], 1, n_beams);
        Zace(cut_pad(is_cell), k, :) = reshape(ace(is_cell(:), :), [], 1, n_beams);
    end
end
info = struct('sigma2', sigma2, 'loading', loading, 'shrink', shrink, 'D', D, 'offsets', offsets, ...
    'cut', {cut}, 'train_iv', {train_iv}, 'n_train_blk', n_train_blk);
end

function [cut, train_iv] = trainingIntervals(n_rng, n_cut, n_guard, n_train)
% Blocks of n_cut cells; n_train training cells split either side of the block and its guards,
% the shortfall at a range edge moved to the other side. train_iv{b} = [first last] per side.
n_blk = ceil(n_rng / n_cut);
want_l = floor(n_train / 2);
want_r = n_train - want_l;
cut = cell(1, n_blk);
train_iv = cell(1, n_blk);
for b = 1:n_blk
    c1 = (b - 1) * n_cut + 1;
    c2 = min(b * n_cut, n_rng);
    room_l = max(c1 - 1 - n_guard, 0);
    room_r = max(n_rng - c2 - n_guard, 0);
    n_l = min(room_l, want_l + max(want_r - room_r, 0));
    n_r = min(room_r, want_r + max(want_l - room_l, 0));
    cut{b} = c1:c2;
    train_iv{b} = [c1 - n_guard - n_l, c1 - n_guard - 1;
                   c2 + n_guard + 1,   c2 + n_guard + n_r];
end
end

function [seg_idx, member, n_train_blk] = segments(n_rng, cut, train_iv)
% Cut the range axis at every block and training edge: cells of each segment (padded with the
% zero cell n_rng+1), segment-trains-block membership, training cells per block.
iv = cat(1, train_iv{:});
iv = iv(iv(:, 2) >= iv(:, 1), :);
edges = cellfun(@(c) [c(1); c(end) + 1], cut, 'UniformOutput', false);
starts = unique([1; iv(:, 1); iv(:, 2) + 1; cat(1, edges{:})]);
starts = starts(starts <= n_rng);
len = diff([starts; n_rng + 1]);
seg_idx = starts.' + (0:max(len) - 1).';
seg_idx(seg_idx >= (starts + len).') = n_rng + 1;
n_blk = numel(cut);
member = zeros(numel(starts), n_blk);
for b = 1:n_blk
    for side = 1:2
        member(starts >= train_iv{b}(side, 1) & starts <= train_iv{b}(side, 2), b) = 1;
    end
end
n_train_blk = len.' * member;
end

function Cpair = pairGrams(Xs, member, n_train_blk, K, s)
% Cpair{m+1}(:, :, b, p) = mean over block b's training cells of x_p x_{p+ms}' for bins p, p+ms of Xs.
[n_ch, ~, n_seg, n_bins] = size(Xs);
n_blk = size(member, 2);
Cpair = cell(1, K);
for m = 0:K-1
    p  = 1:n_bins - m*s;
    Cs = pagemtimes(Xs(:, :, :, p), 'none', Xs(:, :, :, p + m*s), 'ctranspose');   % [ch x ch x seg x bin]
    Cpair{m+1} = reshape(pagemtimes(reshape(Cs, n_ch^2, n_seg, numel(p)), member), n_ch, n_ch, n_blk, numel(p)) ...
                 ./ reshape(max(n_train_blk, 1), 1, 1, n_blk);
end
end

function R = assembleCovariance(Cpair, pos, n_ch, K)
% Bank covariance at positions pos for every block: block (p, q) = Cpair{q-p+1}(pos(p)), lower
% half by conjugate symmetry, exactly real diagonal (chol).
n_blk = size(Cpair{1}, 3);
R = complex(zeros(n_ch * K, n_ch * K, n_blk));
for p = 1:K
    rows = (p - 1) * n_ch + (1:n_ch);
    for q = p:K
        cols = (q - 1) * n_ch + (1:n_ch);
        blk = Cpair{q - p + 1}(:, :, :, pos(p));
        R(rows, cols, :) = blk;
        if q > p, R(cols, rows, :) = pagectranspose(blk); end
    end
end
n = n_ch * K;
R = reshape(R, n^2, n_blk);
R(1:n+1:end, :) = real(R(1:n+1:end, :));
R = reshape(R, n, n, n_blk);
end
