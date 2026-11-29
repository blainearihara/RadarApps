function cfg = config(p)
%CONFIG  Configuration container of the Doppler Filter Explorer.
%   cfg = core.doppler.config(p): validates p, builds the scene container (core.scene.config)
%   and adds cfg.sp, the Doppler-filtering settings and axes:
%     nfft, nfftStops, w (slow-time taper, N x 1)
%     fd_hz      Doppler axis, zero Doppler centred (core.doppler.dopplerAxis)
%     rdot_mps   range-rate axis -fd lambda/2 (> 0 opening)
%     dfGain     (sum w)^2 / sum w^2 = N x taper loss  (coherent gain over the noise gain)
%     unf        unfolded-map axes over the extents of interest (core.doppler.unfoldAxes)
%     dopRes_hz = PRF/N,  rdotRes_mps = lambda PRF/(2N),  rdotAmb_mps = lambda PRF/2 (interval)
[p, der] = core.doppler.validateParams(p);
cfg = core.scene.config(p, der);
w = cfg.wave;
sp.pcOn = p.pcOn;
sp.dfOn = p.dfOn;
sp.dfTaper = p.dfTaper;
sp.nfftStops = der.nfftStops;
sp.nfft = der.nfft;
sp.w = core.makeWindow(p.dfTaper, w.N);
sp.fd_hz = core.doppler.dopplerAxis(sp.nfft, w.prf_hz);
sp.rdot_mps = -sp.fd_hz * w.lambda_m / 2;
sp.dfGain = sum(sp.w)^2 / sum(sp.w.^2);
sp.dopRes_hz = w.prf_hz / w.N;
sp.rdotRes_mps = w.lambda_m * w.prf_hz / (2 * w.N);
sp.rdotAmb_mps = w.lambda_m * w.prf_hz / 2;
sp.chanView = p.chanView;
sp.chanSel = p.chanSel;
cfg.sp = sp;
cfg.p = p;
cfg.sp.unf = core.doppler.unfoldAxes(cfg);      % unfolded map over the extents of interest
end
