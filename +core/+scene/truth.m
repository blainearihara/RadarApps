function tr = truth(cfg, sc, gen)
%TRUTH  Truth record of every target: per-pulse history and the CPI-centre values.
%   tr = core.scene.truth(cfg, sc, gen)
%   Per pulse (from t0): t_s, R_m, Rdot_mps, az_deg, el_deg, fd_hz, snrCh_db.
%   At the CPI centre t_c (the reference for measurement errors):
%   (SNRs are for the reference channel: a full, healthy subarray.)
%     R_c_m, Rdot_c_mps, Rddot_c_mps2, az_c_deg, el_c_deg, azBeam_c_deg (from the beam centre),
%     fd_c_hz, snrCh_c_db (range equation at t_c, with the Swerling factor), swFactor
%   Folded into what one PRF can see:
%     R_fold_m = mod(R, R_unamb), rangeAmb = floor(R/R_unamb), rBin = R_fold / range bin (0-based)
%     fd_fold_hz = mod(fd + PRF/2, PRF) - PRF/2, dopAmb = (fd - fd_fold)/PRF
%     Rdot_fold_mps = -fd_fold lambda / 2      (> 0 opening, as everywhere)
%     eclFrac = fraction of the echo's samples inside the eclipse (0 ... 1)
w = cfg.wave;
K = numel(sc.tgt);
tr = struct('t_s', cell(K, 1));
for k = 1:K
    kin = sc.tgt(k).kin;  kc = sc.tgt(k).kinC;
    [Gt, Gr] = core.scene.arrayGains(cfg, kc.az_deg, kc.el_deg);
    snrC = core.scene.rangeEquation(cfg, kc.R_m, Gt, Gr, cfg.tgt(k).rcs_dbsm);
    tr(k).t_s       = kin.t_s;
    tr(k).R_m       = kin.R_m;
    tr(k).Rdot_mps  = kin.Rdot_mps;
    tr(k).az_deg    = kin.az_deg;
    tr(k).el_deg    = kin.el_deg;
    tr(k).fd_hz     = kin.fd_hz;
    tr(k).snrCh_db  = gen(k).snrCh_db;
    tr(k).tc_s      = kc.t_s;
    tr(k).R_c_m     = kc.R_m;
    tr(k).Rdot_c_mps = kc.Rdot_mps;
    tr(k).Rddot_c_mps2 = kc.Rddot_mps2;
    tr(k).az_c_deg  = kc.az_deg;
    tr(k).el_c_deg  = kc.el_deg;
    tr(k).azBeam_c_deg = kc.az_deg - cfg.ant.beamAz_deg;
    tr(k).fd_c_hz   = kc.fd_hz;
    tr(k).swFactor  = gen(k).swFactor;
    tr(k).snrCh_c_db = snrC + 10*log10(gen(k).swFactor);
    tr(k).R_fold_m  = mod(kc.R_m, w.Runamb_m);
    tr(k).rangeAmb  = floor(kc.R_m / w.Runamb_m);
    tr(k).rBin      = tr(k).R_fold_m / w.rngBin_m;
    tr(k).fd_fold_hz = mod(kc.fd_hz + w.prf_hz/2, w.prf_hz) - w.prf_hz/2;
    tr(k).dopAmb    = round((kc.fd_hz - tr(k).fd_fold_hz) / w.prf_hz);
    tr(k).Rdot_fold_mps = -tr(k).fd_fold_hz * w.lambda_m / 2;
    m = mod(round(tr(k).rBin) + (0:w.N_T-1), w.N_PRI);        % samples the echo occupies
    tr(k).eclFrac   = cfg.sim.eclipseOn * mean(m < w.N_T);
    tr(k).posOwn_c_m = kc.posOwn_m;
    tr(k).posTgt_c_m = kc.posTgt_m;
end
end
