function F = slidingFrame(x, wf, n_tau, view, mGrid)
%SLIDINGFRAME  What the filter "sees" at one output lag tau = n_tau*dt (corrected lag).
%   F = core.slidingFrame(x, wf, n_tau, view)
%   F = core.slidingFrame(x, wf, n_tau, view, mGrid)   also returns the signal on extra
%                                                      tap/time indices mGrid (for display)
%   view = 'fixedFilter': filter taps h[m] fixed on u = m*dt in [0, T). The delay line holds
%          x[n_c - m] with n_c = n_tau + N_T - 1 (causal time). On the u axis the echoes are
%          time-reversed: their earliest sample has travelled furthest down the line.
%          Integrand h[m] x[n_c - m]; at alignment it equals |s|^2.
%   view = 'correlation': conjugate reference r*[j] fixed on t = j*dt in [0, T) (not reversed);
%          the signal x[n_tau + j] slides un-reversed.
%   Both give the same y(tau) = sum(integrand)*dt as core.matchedFilter (unit test 2).
x  = x(:);
N  = numel(x);
NT = wf.N_T;
dt = 1 / wf.fs_hz;
m  = (0:NT-1).';
switch view
    case 'fixedFilter'
        nc = n_tau + NT - 1;
        F.filter = wf.h;
        F.signal = x(mod(nc - m, N) + 1);
        if nargin > 4, F.gridSignal = x(mod(nc - mGrid(:), N) + 1); end
    case 'correlation'
        F.filter = conj(wf.s_ref);
        F.signal = x(mod(n_tau + m, N) + 1);
        if nargin > 4, F.gridSignal = x(mod(n_tau + mGrid(:), N) + 1); end
    otherwise
        error('core:badParam', 'view must be fixedFilter or correlation');
end
F.u_s       = m * dt;
F.integrand = F.filter .* F.signal;
F.y         = sum(F.integrand) * dt;
F.n_tau     = n_tau;
F.view      = view;
end
