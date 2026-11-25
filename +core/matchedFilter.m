function [y, lag_s, info] = matchedFilter(x, wf)
%MATCHEDFILTER  Circular matched-filter output over one PRI, delay-corrected.
%   [y, lag_s, info] = core.matchedFilter(x, wf)
%
%   Causal filter (tapped delay line): h(u) = r*(T - u) on [0, T), discrete h[m] = r*[N_T-1-m].
%   Its output y_c(n) = sum_m h[m] x[n-m] dt peaks at n = n_k + (N_T - 1): the filter must hold
%   the whole echo before it lines up. Substituting j = N_T-1-m gives the correlation form
%       y(tau) = y_c(tau + (N_T-1) dt) = sum_j x[tau + j] r*[j] dt,
%   i.e. y_c is the correlation shifted by (N_T-1)*dt (continuous time: by T). This function
%   returns the corrected y(tau), whose peaks sit at the target delays t_k.
%   Computed by FFT over one PRI (circular = periodic pulse train):
%       y = IFFT{ X(f) R*(f) } * dt
%   Scaling: |r| = |s| = 1 gives peak = a_k * sum|s|^2 dt = a_k * T (pulse energy).
x = x(:);
N  = numel(x);
NT = numel(wf.s_ref);
dt = 1 / wf.fs_hz;
y  = ifft(fft(x) .* conj(fft(wf.s_ref, N))) * dt;
lag_s = (0:N-1).' * dt;
info = struct('offset_samples', NT - 1, 'offset_s', (NT - 1)*dt, ...
    'eqFixed', 'y(\tau) = \Sigma_u h(u) x(\tau - u) \Deltat,  h(u) = s^*(T - u)', ...
    'eqCorr',  'y(\tau) = \Sigma_t x(t + \tau) s^*(t) \Deltat');
end
