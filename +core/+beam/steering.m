function A = steering(cfg, az_deg)
%STEERING  Channel response to a unit plane wave from azimuth az (el = 0): Nc x T.
%   A = core.beam.steering(cfg, az_deg)
%     A(c, :) = S_c / sqrt(M_c),  S_c = sum_{alive e in c} exp(j k y_e (u - u_b)),  u = sin(az)
%   The same channel sums core.scene.dataCube puts on the targets (core.scene.arrayGains): every
%   element's phase shifter steers to the beam u_b, so a wave from the beam direction arrives
%   in phase on all channels, and |A(c)| is the channel's subarray pattern (sqrt(M_c) at the beam).
az = az_deg(:);
[~, ~, ~, ~, S] = core.scene.arrayGains(cfg, az, 0 * az);
A = (S ./ sqrt(max(cfg.ant.Malive, 1)).').';
end
