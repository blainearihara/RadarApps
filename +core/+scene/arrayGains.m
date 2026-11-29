function [Gt, Gr, phT, phR, S, E2] = arrayGains(cfg, az_deg, el_deg)
%ARRAYGAINS  Transmit gain, receive gain and per-channel receive sums toward (az, el).
%   [Gt, Gr, phT, phR, S, E2] = core.scene.arrayGains(cfg, az_deg, el_deg)
%   Angles from the nose (az > 0 = right); column vectors of T directions.
%   Array: N elements along the body right axis at y_e, uniform weights, phase-steered to the
%   beam u_b at every element; failed elements (cfg.ant.alive = false) neither transmit nor
%   receive. Element power pattern E2 = |E(az, el)|^2 (core.array.elementPattern, peak 1), peak
%   element gain g_e. With u = sin(az) cos(el) and du = u - u_b:
%     Transmit (alive elements, N_a of them, all transmitting):
%       Gt  = g_e E2 |sum_alive e^{j k y_e du}|^2 / N_a      (so Pt Gt = P_e g_e E2 |sum|^2 with Pt = N_a P_e)
%     Receive channel c (consecutive elements, subarray ratio r, the last one may be partial):
%       S_c = sum_{alive e in c} e^{j k y_e du}            (T x Nc, includes the channel's phase centre)
%       G_c = g_e E2 |S_c|^2 / M_c   (M_c = alive elements in c; unit noise per channel)
%     Gr  = gain of a full, healthy subarray of r elements (the reference channel for truth SNR)
%   phT, phR: phases of the transmit sum and of the reference subarray sum (0, or pi past a null).
a = cfg.ant;
k = 2*pi / cfg.wave.lambda_m;
az = az_deg(:);  el = el_deg(:);
u  = sind(az) .* cosd(el);
du = u.' - a.uBeam;                                              % 1 x T
U  = [cosd(el).*cosd(az), cosd(el).*sind(az), sind(el)];        % x = nose (element boresight)
E2 = core.array.elementPattern(a.elem, U).^2;                    % element power pattern (peak 1)
Ph = exp(1j * k * a.yElem_m .* du);                             % N x T
Na = max(nnz(a.alive), 1);
st = (double(a.alive).' * Ph).';                                % T x 1, alive elements only
Gt = a.ge * E2 .* abs(st).^2 / Na;
phT = angle(st);
S  = (a.chanMat * Ph).';                                        % T x Nc (chanMat: Nc x N, alive only)
AFr = sum(exp(1j * k * a.ySub_m .* du), 1).' / a.M;
Gr = a.M * a.ge * E2 .* abs(AFr).^2;
phR = angle(AFr);
end
