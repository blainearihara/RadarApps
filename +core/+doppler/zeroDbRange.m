function R_m = zeroDbRange(cfg, az_deg, el_deg, rcs_dbsm)
%ZERODBRANGE  Range where the post-beamformed single-CPI SNR falls to 0 dB, per direction.
%   R_m = core.doppler.zeroDbRange(cfg, az_deg, el_deg, rcs_dbsm), az / el from the ownship nose
%   (body frame, as core.scene.arrayGains). Used to scale the antenna-pattern overlay on the
%   scenario: a target inside the surface is above the noise after processing (Blaine 2026-11-30).
%     SNR_cpi(R) = SNR_pulse(R; G_t, G_r = G_t) x G_pc x G_df
%   SNR_pulse: core.scene.rangeEquation with the transmit gain both ways (the receive beam is
%   every working element steered like the transmit beam, i.e. all channels beamformed);
%   G_pc = pulse-compression taper loss (1 when matched), G_df = (sum w)^2 / sum w^2 = N x the
%   Doppler taper loss. Mean RCS (no Swerling draw), no eclipsing. The processing gains are those
%   of the configured tapers, whether or not the stages are switched on.
%   Without atmospheric loss R0 = R (SNR_cpi(R))^(1/4) in closed form; with it SNR_cpi falls
%   monotonically with R, so R0 is found by bisection on log R. 0 where even 1 m is below 0 dB.
Gt = core.scene.arrayGains(cfg, az_deg(:), el_deg(:));
gain_db = 10*log10(cfg.wave.pcGain * cfg.sp.dfGain);
snr = @(R) core.scene.rangeEquation(cfg, R, Gt, Gt, rcs_dbsm) + gain_db;
lo = ones(size(Gt));  hi = 1e8 * ones(size(Gt));          % 1 m ... 100 000 km
for i = 1:50
    mid = sqrt(lo .* hi);
    up = snr(mid) > 0;
    lo(up) = mid(up);  hi(~up) = mid(~up);
end
R_m = sqrt(lo .* hi);
R_m(snr(lo * 0 + 1) <= 0) = 0;
R_m = reshape(R_m, size(az_deg));
end
