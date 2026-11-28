function snr_db = rangeEquation(cfg, R_m, Gt, Gr, rcs_dbsm)
%RANGEEQUATION  Single-pulse SNR after matched filtering, per receive channel (dB).
%   snr_db = core.scene.rangeEquation(cfg, R_m, Gt, Gr, rcs_dbsm)
%     SNR = Pt Gt Gr lambda^2 sigma T / ((4 pi)^3 k T0 F L L_atm R^4)
%   Pt = N_e P_e (all elements transmit), T = pulse width (energy Pt T: the matched filter's
%   output SNR), F = noise figure, L = system losses, L_atm = 2 x (dB/km) x R/1000 (two-way).
%   Same terms as ref/RadarRangeEquation.m, written in linear form.
kB = 1.380649e-23;                       % Boltzmann constant (J/K)
T0 = 290;                                % reference temperature (K)
a  = cfg.ant;  w = cfg.wave;
Pt = a.numElem * a.Pe_w;                 % total peak power (W)
L_db = a.NF_db + a.sysLoss_db + 2 * a.atm_dbpkm * R_m / 1e3;
num = Pt .* Gt .* Gr .* w.lambda_m^2 .* 10.^(rcs_dbsm/10) .* w.T_s;
den = (4*pi)^3 * kB * T0 .* R_m.^4 .* 10.^(L_db/10);
snr_db = 10*log10(num ./ den);
end
