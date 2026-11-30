function snr_db = cpiSnr(cfg, R_m, az_deg, el_deg, rcs_dbsm)
%CPISNR  Post-beamformed single-CPI SNR (dB) of a target at range R in direction (az, el).
%   snr_db = core.doppler.cpiSnr(cfg, R_m, az_deg, el_deg, rcs_dbsm), az / el from the nose
%     SNR_cpi = SNR_pulse(R; G_t, G_r = G_t) x G_pc x G_df
%   SNR_pulse: core.scene.rangeEquation with the transmit gain both ways (the receive beam is
%   every working element steered like the transmit beam, i.e. all channels beamformed);
%   G_pc = pulse-compression taper loss (1 when matched), G_df = (sum w)^2 / sum w^2 = N x the
%   Doppler taper loss. Mean RCS (no Swerling draw), no eclipsing; the configured tapers' gains
%   whether or not the stages are switched on. Inputs of the same size (or scalars).
Gt = core.scene.arrayGains(cfg, az_deg(:), el_deg(:));
snr_db = core.scene.rangeEquation(cfg, R_m(:), Gt, Gt, rcs_dbsm) + 10*log10(cfg.wave.pcGain * cfg.sp.dfGain);
if ~isscalar(az_deg), snr_db = reshape(snr_db, size(az_deg)); end
end
