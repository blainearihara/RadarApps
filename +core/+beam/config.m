function bf = config(cfg)
%CONFIG  Beamforming settings and output beams (cfg from core.radar.config, parameters in cfg.p).
%   Output beams: numBeams beams around the beam azimuth, half a 3-dB beamwidth apart in azimuth
%   (Blaine 2026-12-07). The 3-dB width theta3 is measured on the conventional beam pointed at
%   the beam azimuth (channels, taper and subarray patterns included):
%     az_i = az_b + (i - (n+1)/2) theta3 / 2
%   JDL STAP: for each output beam, nAng orthogonal LPR beams one DFT beamwidth apart centred on
%   it (Blaine 2026-12-07; ref/JdlStap centres them on the steering angle for every beam):
%     u = sin(az_i) + du (j - (nAng+1)/2),  du = lambda / (Nc d_ch)  (channel spacing d_ch)
%   Doppler: STAP banks take bins s = round(nfft/N) apart, about one Doppler resolution cell when
%   the FFT is zero-padded (s = 1 without padding, as in ref/).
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
bf.steer = @(az) core.beam.steering(cfg, az);
bf.taper = core.makeWindow(p.bfTaper, Nc);
% 3-dB beamwidth of the conventional beam at the beam azimuth
az0 = a.beamAz_deg;
wd = min(rad2deg(max(bf.du, 1e-3) / max(cosd(az0), 0.05)), 60);     % about one DFT beamwidth (deg)
g = az0 + linspace(-1.5, 1.5, 3001).' * wd;
g = g(abs(g) < 90);
w0 = bf.taper .* bf.steer(az0);
Pg = abs((w0 ./ norm(w0))' * bf.steer(g)).^2;
Pg = Pg / max(Pg);
[~, i0] = min(abs(g - az0));
iL = find(Pg(1:i0) < 0.5, 1, 'last');  iR = i0 - 1 + find(Pg(i0:end) < 0.5, 1, 'first');
if isempty(iL) || isempty(iR)
    bf.bw3_deg = g(end) - g(1);                                  % no 3-dB points in reach
else
    lo = interp1(Pg([iL iL+1]), g([iL iL+1]), 0.5);
    hi = interp1(Pg([iR-1 iR]), g([iR-1 iR]), 0.5);
    bf.bw3_deg = hi - lo;
end
bf.beamAz_deg = min(max(az0 + ((1:p.numBeams).' - (p.numBeams + 1)/2) * bf.bw3_deg / 2, -89.9), 89.9);
bf.A = bf.steer(bf.beamAz_deg);
% subarray field of view: the 3-dB width of one full subarray steered to the beam (angle cut)
uS = 0.443 * cfg.wave.lambda_m / (a.M * a.d_m);
bf.fov_deg = asind(min(max(sind(az0) + [-1 1] * uS, -1), 1));
bf.w = cfg.sp.w;
bf.N = cfg.wave.N;
bf.nfft = cfg.sp.nfft;
bf.s = max(1, round(bf.nfft / bf.N));
bf.mvdrLoad = p.mvdrLoad;
bf.mb = struct('bank', p.mbBanks, 'cut', p.mbCutCells, 'guard', p.mbGuardCells, ...
    'train', p.mbTrainCells, 'load', p.mbDiagLoad, 'chunkBytes', 64e6);
off = ((1:p.jdlAngBins).' - (p.jdlAngBins + 1)/2) * bf.du;
bf.jdl = struct('nAng', p.jdlAngBins, 'nDop', p.jdlDopBins, 'train', p.jdlTrainCells, ...
    'guard', p.jdlGuardCells, 'load', p.jdlDiagLoad, 'uOff', off, ...
    'lprAz_deg', asind(min(max(sind(bf.beamAz_deg.') + off, -1), 1)));    % [nAng x numBeams]
end
