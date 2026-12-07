function out = process(bf, Z, beams, prev)
%PROCESS  Beamform a Doppler-filtered cube Z [range x Doppler x channel] with bf.method.
%   out = core.beam.process(bf, Z)            every output beam
%   out = core.beam.process(bf, Z, beams, prev)
%     JDL computes only the output beams listed (each has its own LPR and costs a full pass);
%     with prev, an earlier output for the same Z and settings, only beams it lacks are added.
%     The other methods compute every beam in one pass and return prev when it is given.
%   out.P     [range x Doppler x beam]: beam power (conventional, MVDR) or AMF (STAP); NaN = not computed
%   out.ace   ACE statistic (STAP), else []
%   out.done  [1 x beam] beams computed
%   out.info  what core.beam.cellResponse needs (weights, covariance, loading, ...)
%   Conventional: w_b = t .* a_b / |t .* a_b| (unit norm, so unit noise stays at 1), y = w' x.
%   MVDR (ref/MinimumVarianceDistortionlessResponse): one covariance over every cell of the CPI,
%     R = X X'/n + load tr(R)/Nc I,  w = R^-1 s / (s' R^-1 s),  s = t .* a / |t .* a|,
%     output |w' x|^2 / (w' w): divided by the white-noise gain so the noise stays at 1 (0 dB)
%     like every other stage (the reference code leaves it as |w' x|^2).
%   Multi-bin and JDL STAP: core.beam.multiBin, core.beam.jdl.
nb = size(bf.A, 2);
if nargin < 3 || isempty(beams), beams = 1:nb; end
if nargin >= 4 && ~isempty(prev)
    if ~strcmp(bf.method, 'jdl'), out = prev; return, end
    beams = setdiff(beams, find(prev.done));
    if isempty(beams), out = prev; return, end
end
t0 = tic;
[L, nd, Nc] = size(Z);
ace = [];
done = true(1, nb);
switch bf.method
    case 'conventional'
        W = bf.taper .* bf.A;
        W = W ./ vecnorm(W);
        P = abs(reshape(reshape(Z, [], Nc) * conj(W), L, nd, [])).^2;
        info = struct('W', W);
    case 'mvdr'
        X = reshape(Z, [], Nc);
        R = (X.' * conj(X)) / size(X, 1);                  % sum x x' / n
        R = R + bf.mvdrLoad * real(trace(R)) / Nc * eye(Nc);
        s = bf.taper .* bf.A;
        s = s ./ vecnorm(s);
        RS = R \ s;
        W = RS ./ sum(conj(s) .* RS, 1);                     % w' s = 1
        P = abs(reshape(X * conj(W), L, nd, [])).^2 ./ reshape(sum(abs(W).^2, 1), 1, 1, []);
        info = struct('W', W, 'R', R);
    case 'multibin'
        [P, ace, info] = core.beam.multiBin(Z, bf);
    case 'jdl'
        [P, ace, info] = core.beam.jdl(Z, bf, beams);
        done = false(1, nb);  done(beams) = true;
        if nargin >= 4 && ~isempty(prev)                    % merge into the earlier beams
            P(:, :, prev.done) = prev.P(:, :, prev.done);
            ace(:, :, prev.done) = prev.ace(:, :, prev.done);
            for f = {'lpr', 'T', 'load_mat'}
                info.(f{1})(prev.done) = prev.info.(f{1})(prev.done);
            end
            info.noise_pow(prev.done) = prev.info.noise_pow(prev.done);
            done = done | prev.done;
        end
end
tm = toc(t0);
if nargin >= 4 && ~isempty(prev), tm = tm + prev.time_s; end
out = struct('P', P, 'ace', ace, 'done', done, 'info', info, 'method', bf.method, 'time_s', tm);
end
