function pb = passband(o, fcRatio)
%PASSBAND  Real RF (passband) version of the scene and filter, for display.
%   pb = core.passband(out, fcRatio), out from core.simulate, display carrier fc = fcRatio*B.
%   The carrier is scaled down for display (a real radar uses hundreds of MHz).
%   - Fine grid: fsF = U*fs, U chosen so fsF >= 10*(fc + B/2) (>= 10 samples per cycle).
%   - The scene is regenerated on the fine grid with the same snapped delays, T, PRI and
%     blanking (exact chips / chirps, no interpolation); the noise is the same realization,
%     band-limited-interpolated (interpft) onto the fine grid.
%   - Received: x_p(t) = Re{x(t) e^{j 2 pi fc t}}. Reference s_p(t) = Re{r(t) e^{j 2 pi fc t}};
%     filter taps h_p(u) = s_p(T - u) (real, time-reversed; no conjugate for a real signal).
%   - Output: y_p(tau) = sum_t x_p(t + tau) s_p(t) dtF, by FFT. Since
%     s_p x_p = 1/2 Re{x r* e^{j 2 pi fc tau}} + (2fc term that sums to ~0),
%     2*y_p(tau) ~= Re{y(tau) e^{j 2 pi fc tau}}: its envelope is the baseband |y(tau)|.
%     pb.yP is returned already multiplied by 2; pb.yEnv = |y| on the fine grid.
p = o.p;  der = o.der;
B = p.bw_hz;  fc = fcRatio * B;
U = max(1, ceil(10 * (fc + B/2) / der.fs_hz));
q = p;
q.osf = p.osf * U;  q.pw_s = der.T_s;  q.duty = der.duty;   % same snapped T and PRI
q.trec_s = der.N_rec * der.dt_s;  q.noiseOn = false;
for k = 1:numel(q.targets), q.targets(k).delay_s = o.scene.tgt(k).delay_s; end  % snapped
oF = core.simulate(q);
NF = oF.der.N_PRI;  dtF = oF.der.dt_s;
assert(NF == der.N_PRI * U, 'core:passband', 'fine grid mismatch');
xF = oF.scene.x_clean;
if p.noiseOn, xF = xF + oF.scene.mask .* interpft(o.scene.noise, NF); end
tF  = (0:NF-1).' * dtF;
xP  = real(xF .* exp(1j*2*pi*fc*tF));
M   = oF.der.N_T;
sP  = real(oF.wf.s_ref .* exp(1j*2*pi*fc*(0:M-1).'*dtF));
sTxP = real(oF.wf.s_tx .* exp(1j*2*pi*fc*(0:M-1).'*dtF));   % transmitted pulse (display)
yP  = 2 * real(ifft(fft(xP) .* conj(fft(sP, NF)))) * dtF;
yF  = core.matchedFilter(xF, oF.wf);
pb = struct('U', U, 'dtF', dtF, 'fc', fc, 'M', M, 'xP', xP, 'xEnv', abs(xF), ...
    'sP', sP, 'sTxP', sTxP, 'hP', flipud(sP), 'yP', yP, 'yEnv', abs(yF));
end
