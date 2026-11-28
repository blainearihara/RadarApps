function [Gt, Gr, phT, phR] = arrayGains(cfg, u)
%ARRAYGAINS  Transmit gain and receive gain per channel toward direction cosines u.
%   [Gt, Gr, phT, phR] = core.scene.arrayGains(cfg, u), u = sin(az)cos(el) along the array
%   Uniform weights, phase-steered to the beam u_b at every element (subarrays steered by
%   analog phase shifters), isotropic elements of gain g_e:
%     AF_tx(u) = (1/N_e) sum_e exp(j 2 pi y_e (u - u_b)/lambda)     whole array
%     AF_rx(u) = (1/M)   sum_m exp(j 2 pi y_m (u - u_b)/lambda)     one subarray (M elements)
%     Gt = N_e g_e |AF_tx|^2,   Gr = M g_e |AF_rx|^2   (per receive channel)
%   phT, phR are the phases of the (real, symmetric) array factors: 0, or pi beyond a null.
a = cfg.ant;
k = 2*pi / cfg.wave.lambda_m;
du = u(:).' - a.uBeam;                                   % 1 x T
AFt = sum(exp(1j * k * a.yElem_m .* du), 1).' / a.numElem;
AFr = sum(exp(1j * k * a.ySub_m  .* du), 1).' / a.M;
Gt  = a.numElem * a.ge * abs(AFt).^2;
Gr  = a.M       * a.ge * abs(AFr).^2;
phT = angle(AFt);
phR = angle(AFr);
end
