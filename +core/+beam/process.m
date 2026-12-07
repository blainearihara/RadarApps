function out = process(bf, Z)
%PROCESS  Beamform a Doppler-filtered cube Z [range x Doppler x channel] with bf.method.
%   out = core.beam.process(bf, Z)  (bf from core.beam.config)
%     out.P     [range x Doppler x beam]: beam power (conventional, MVDR) or AMF (STAP)
%     out.ace   ACE statistic (STAP), else []
%     out.info  what core.beam.cellResponse needs (weights, covariance, loading, ...)
%   Conventional: w_b = t .* a_b / |t .* a_b| (unit norm, so unit noise stays at 1), y = w' x.
%   MVDR (ref/MinimumVarianceDistortionlessResponse): one covariance over every cell of the CPI,
%     R = X X'/n + load tr(R)/Nc I,  w = R^-1 s / (s' R^-1 s),  s = t .* a / |t .* a|,
%     output |w' x|^2 / (w' w): divided by the white-noise gain so the noise stays at 1 (0 dB)
%     like every other stage (the reference code leaves it as |w' x|^2).
%   Multi-bin and JDL STAP: core.beam.multiBin, core.beam.jdl.
t0 = tic;
[L, nd, Nc] = size(Z);
ace = [];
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
        [P, ace, info] = core.beam.jdl(Z, bf);
end
out = struct('P', P, 'ace', ace, 'info', info, 'method', bf.method, 'time_s', toc(t0));
end
