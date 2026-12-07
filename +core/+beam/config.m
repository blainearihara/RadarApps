function bf = config(cfg)
%CONFIG  Beamforming settings and output beams (cfg from core.radar.config, parameters in cfg.p).
%   Output beams: numBeams beams around the beam azimuth u_b, spaced one DFT beamwidth in sine
%   space (orthogonal beams), du = lambda / (Nc d_ch) with d_ch the channel spacing
%   (span of the channel centres x Nc/(Nc-1), as ref/JdlStap's LPR beams):
%     u_i = u_b + du (i - (n+1)/2),  az_i = asin(u_i)
%   Doppler: STAP banks take bins s = round(nfft/N) apart, i.e. about one Doppler resolution
%   cell apart when the FFT is zero-padded (s = 1 without padding, as in ref/).
p = cfg.p;  a = cfg.ant;
bf.on = p.bfOn;
bf.method = p.bfMethod;
bf.stat = p.bfStat;
bf.stap = any(strcmp(p.bfMethod, {'multibin', 'jdl'}));
if bf.stap && ~cfg.sp.dfOn
    bf.method = 'conventional';  bf.stap = false;           % STAP needs Doppler bins
    bf.note = 'STAP needs Doppler filtering: conventional beams shown';
else
    bf.note = '';
end
Nc = a.numChan;
span = max(a.yChan_m) - min(a.yChan_m);
if Nc > 1, bf.du = cfg.wave.lambda_m / (span * Nc / (Nc - 1)); else, bf.du = 0; end
u = sind(a.beamAz_deg) + bf.du * ((1:p.numBeams) - (p.numBeams + 1)/2);
bf.beamAz_deg = asind(min(max(u, -1), 1)).';
bf.steer = @(az) core.beam.steering(cfg, az);
bf.A = bf.steer(bf.beamAz_deg);
bf.taper = core.makeWindow(p.bfTaper, Nc);
bf.w = cfg.sp.w;
bf.N = cfg.wave.N;
bf.nfft = cfg.sp.nfft;
bf.s = max(1, round(bf.nfft / bf.N));
bf.mvdrLoad = p.mvdrLoad;
bf.mb = struct('bank', p.mbBanks, 'cut', p.mbCutCells, 'guard', p.mbGuardCells, ...
    'train', p.mbTrainCells, 'load', p.mbDiagLoad, 'chunkBytes', 64e6);
uL = sind(a.beamAz_deg) + bf.du * ((1:p.jdlAngBins) - (p.jdlAngBins + 1)/2);
bf.jdl = struct('nAng', p.jdlAngBins, 'nDop', p.jdlDopBins, 'train', p.jdlTrainCells, ...
    'guard', p.jdlGuardCells, 'load', p.jdlDiagLoad, 'lprAz_deg', asind(min(max(uL, -1), 1)).');
end
