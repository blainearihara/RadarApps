function cfg = config(p, g)
%CONFIG  The scene configuration container that feeds the motion model and the datacube.
%   cfg = core.scene.config(p, g), p validated (e.g. core.doppler.validateParams), g from
%   core.scene.timing. Plays the role of ref GetParams' simParams, for one look.
%     cfg.wave  carrier, PRF/PRI, CPI, sampling grid, pulse (core.makeWaveform), range axis
%     cfg.ant   ULA along the body right axis: subarrays (ratio r:1, partial last one), failed
%               elements, element pattern, powers, gains, losses, beam
%     cfg.own   ownship state at t = 0: pos0, vel0, acc0, hdg0 (unit heading = the nose, from theta / phi)
%     cfg.tgt   target states at t = 0 (placed by range/angle), rcs
%     cfg.sim   scene time t0, noise, seeds (noise, RCS), Swerling model, eclipsing, fast-time Doppler
c = 299792458;
cfg.c = c;

% ---- carrier, timing, sampling grid ------------------------------------------------------
w = g;
w.fc_hz    = p.fc_hz;
w.lambda_m = c / p.fc_hz;                       % wavelength (m)
w.bw_hz    = p.bw_hz;
w.osf      = p.osf;
w.t_pulse_s = (0:g.N-1).' * g.pri_s;            % transmit times after t0 (s)
w.rngBin_m = c * g.dt_s / 2;                     % range per fast-time sample (m)
w.range_m  = (0:g.N_PRI-1).' * w.rngBin_m;       % R = c t / 2, t from transmit start
w.Runamb_m = c * g.pri_s / 2;                    % unambiguous range c PRI / 2 (m)
w.blank_m  = c * g.T_s / 2;                      % eclipsed near range c T / 2 (m)
if strcmp(p.modulation, 'Rect'), w.rngRes_m = c * g.T_s / 2; else, w.rngRes_m = c / (2*p.bw_hz); end
w.modulation = p.modulation;
% Pulse and matched-filter reference from App 1's core.makeWaveform (unit amplitude |s| = 1)
q = core.defaultParams();
q.look = 0;  q.modulation = p.modulation;  q.pw_s = g.T_s;  q.bw_hz = p.bw_hz;  q.osf = p.osf;
q.duty = g.duty;  q.chirpDir = p.chirpDir;  q.nlfm_a = p.nlfm_a;  q.nlfm_g = p.nlfm_g;
q.code = p.code;  q.codeLen = p.codeLen;
q.mfWindow = p.pcTaper;  q.windowPlacement = p.pcTaperPlacement;
w.wf = core.makeWaveform(q);
if w.wf.N_T ~= g.N_T, error('scene:internal', 'Pulse length mismatch (%d vs %d samples)', w.wf.N_T, g.N_T); end
% pulse-compression gain relative to a matched unit-amplitude pulse (noise-normalized filter):
%   G_pc = |sum s_tx r*|^2 / (N_T sum |r|^2)  (1 for an untapered pulse; < 1 with a taper)
w.pcGain = abs(sum(w.wf.s_tx .* conj(w.wf.s_ref)))^2 / (g.N_T * sum(abs(w.wf.s_ref).^2));
cfg.wave = w;

% ---- antenna: ULA along the body right axis, broadside = nose -----------------------------
a.numElem = p.numElem;
a.M       = p.subarrayRatio;                       % elements per (full) subarray, ratio r:1
a.numChan = ceil(p.numElem / a.M);                 % receive channels; the last may be partial
a.d_m     = p.elemSpacing_m;
a.yElem_m = ((0:a.numElem-1).' - (a.numElem-1)/2) * a.d_m;     % element positions (m)
a.chan    = ceil((1:a.numElem).' / a.M);                        % channel of each element
a.Mfull   = accumarray(a.chan, 1, [a.numChan 1]);               % elements per channel
a.yChan_m = accumarray(a.chan, a.yElem_m, [a.numChan 1]) ./ a.Mfull;   % channel phase centres (m)
a.ySub_m  = ((0:a.M-1).' - (a.M-1)/2) * a.d_m;                 % positions within a full subarray
% failed elements: a random failPct % of them, drawn with failSeed (they neither transmit nor receive)
nf = round(p.failPct / 100 * a.numElem);
a.alive = true(a.numElem, 1);
a.failed = sort(randperm(RandStream('threefry', 'Seed', p.failSeed), a.numElem, nf)).';
a.alive(a.failed) = false;
a.Malive  = accumarray(a.chan, double(a.alive), [a.numChan 1]);  % alive elements per channel
a.chanMat = sparse(a.chan, (1:a.numElem).', double(a.alive), a.numChan, a.numElem);   % channel sums
a.elem = struct('element', p.elemPattern, 'backBaffle', false, 'cosPowAz', p.cosPowAz, ...
    'cosPowEl', p.cosPowEl, 'sincBwAz_deg', p.sincBwAz_deg, 'sincBwEl_deg', p.sincBwEl_deg);
a.Pe_w    = p.elemPower_w;
a.ge      = 10^(p.elemGain_db/10);
a.NF_db   = p.noiseFigure_db;
a.sysLoss_db = p.sysLoss_db;
a.atm_dbpkm  = p.atmLoss_dbpkm;
a.beamAz_deg = p.beamAz_deg;
a.uBeam   = sind(p.beamAz_deg);                  % beam direction cosine (beam at el = 0)
cfg.ant = a;

% ---- ownship and targets at t = 0 ---------------------------------------------------------
o.pos0 = [p.ownE_m, p.ownN_m, p.ownU_m];
o.vel0 = [p.ownVE_mps, p.ownVN_mps, p.ownVU_mps];
o.acc0 = [p.ownAE_mps2, p.ownAN_mps2, p.ownAU_mps2];
o.hdg0 = headingVector(p.ownHeading_deg, p.ownPitch_deg);   % nose at t = 0 (Blaine 2026-12-01)
cfg.own = o;
[h0, p0] = core.scene.attitude(o, o.vel0);
[ax, ay, az] = core.scene.bodyAxes(h0, p0);
K = numel(p.targets);
cfg.tgt = repmat(struct('pos0', [], 'vel0', [], 'acc0', [], 'hdg0', [], 'rcs_dbsm', [], 'swerling', [], 'rcsSeed', [], 'range0_m', [], ...
    'az0_deg', [], 'el0_deg', [], 'az_deg', []), K, 1);
for k = 1:K
    t = p.targets(k);
    % bearing = ownship heading + az on the North-East plane, elevation = ownship pitch + el
    % (Blaine 2026-12-01: independent of the beam)
    u = headingVector(p.ownHeading_deg + t.az_deg, p.ownPitch_deg + t.el_deg);
    cfg.tgt(k).pos0 = o.pos0 + t.range_m * u;
    azk = atan2d(dot(u, ax), dot(u, ay));        % body azimuth at t = 0 (from the nose)
    cfg.tgt(k).vel0 = [t.vE_mps, t.vN_mps, t.vU_mps];
    cfg.tgt(k).acc0 = [t.aE_mps2, t.aN_mps2, t.aU_mps2];
    cfg.tgt(k).hdg0 = headingVector(t.heading_deg, t.pitch_deg);
    cfg.tgt(k).rcs_dbsm = t.rcs_dbsm;
    cfg.tgt(k).swerling = t.swerling;  cfg.tgt(k).rcsSeed = t.rcsSeed;   % per target (Blaine 2026-12-05)
    cfg.tgt(k).range0_m = t.range_m;
    cfg.tgt(k).az0_deg  = azk;
    cfg.tgt(k).el0_deg  = asind(dot(u, az));
    cfg.tgt(k).az_deg   = t.az_deg;
end

% ---- simulation ---------------------------------------------------------------------------
cfg.sim = struct('t0_s', p.t0_s, 'noiseOn', p.noiseOn, 'seed', p.seed, ...
    'eclipseOn', p.eclipseOn, 'fastTimeDop', p.fastTimeDop);
end

function u = headingVector(theta_deg, phi_deg)
% Unit ENU vector at compass angle theta (from North, + toward East) and elevation phi.
u = [sind(theta_deg)*cosd(phi_deg), cosd(theta_deg)*cosd(phi_deg), sind(phi_deg)];
end
