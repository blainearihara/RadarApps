function R_m = zeroDbRange(cfg, az_deg, el_deg, rcs_dbsm)
%ZERODBRANGE  Range where the post-beamformed single-CPI SNR falls to 0 dB, per direction.
%   R_m = core.doppler.zeroDbRange(cfg, az_deg, el_deg, rcs_dbsm), az / el from the ownship nose
%   (body frame, as core.scene.arrayGains); SNR from core.doppler.cpiSnr.
%   Without atmospheric loss R0 = R (SNR_cpi(R))^(1/4) in closed form; with it SNR_cpi falls
%   monotonically with R, so R0 is found by bisection on log R. 0 where even 1 m is below 0 dB.
lo = ones(numel(az_deg), 1);  hi = 1e8 * lo;              % 1 m ... 100 000 km
snr = @(R) core.doppler.cpiSnr(cfg, R, az_deg(:), el_deg(:), rcs_dbsm);
for i = 1:50
    mid = sqrt(lo .* hi);
    up = snr(mid) > 0;
    lo(up) = mid(up);  hi(~up) = mid(~up);
end
R_m = sqrt(lo .* hi);
R_m(snr(1 + 0 * lo) <= 0) = 0;
R_m = reshape(R_m, size(az_deg));
end
