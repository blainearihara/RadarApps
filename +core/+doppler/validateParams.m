function [p, der] = validateParams(p)
%VALIDATEPARAMS  Check Doppler Filter Explorer parameters and compute the timing grid.
%   [p, der] = core.doppler.validateParams(p) fills missing fields with defaults, rounds
%   integer fields, checks p.targets, and errors (id 'doppler:badParam') on bad values.
%   der = core.scene.timing(p) plus nfftStops and nfft (Doppler FFT size).
id = 'doppler:badParam';
p = core.scene.checkParams(p, core.doppler.paramSchema(), id);
for n = {'osf', 'codeLen', 'numElem', 'subarrayRatio', 'failSeed', 'seed', 'rcsSeed', 'swerling', 'dopFftStep', 'chanSel'}
    p.(n{1}) = round(p.(n{1}));
end
if ~isfield(p, 'targets'), p.targets = core.scene.makeTarget(); end
p.targets = core.scene.checkTargets(p.targets, id);
nc = ceil(p.numElem / p.subarrayRatio);                 % receive channels (last may be partial)
if p.chanSel > nc, error(id, 'chanSel = %d but there are %d channels', p.chanSel, nc); end
if norm([p.ownHdgE, p.ownHdgN, p.ownHdgU]) < 1e-6, error(id, 'Ownship heading: at least one component must be non-zero'); end
for k = 1:numel(p.targets)
    t = p.targets(k);
    if norm([t.hdgE, t.hdgN, t.hdgU]) < 1e-6, error(id, 'Target %d heading: at least one component must be non-zero', k); end
end
if p.rMin_m >= p.rMax_m, error(id, 'Range of interest: min (%g m) must be below max (%g m)', p.rMin_m, p.rMax_m); end
if p.rdotMin_mps >= p.rdotMax_mps
    error(id, 'Range rate of interest: min (%g m/s) must be below max (%g m/s)', p.rdotMin_mps, p.rdotMax_mps);
end
der = core.scene.timing(p, id);
der.numChan = nc;
der.nfftStops = core.doppler.fftSizes(der.N);
der.nfft = der.nfftStops(p.dopFftStep + 1);
% memory guard: complex double cube, before and after Doppler filtering
if der.N_PRI * der.N * nc > 2e7
    error(id, 'The datacube would hold %.3g M samples (at most 20 M): lower B, osf, CPI or channels', ...
        der.N_PRI * der.N * nc / 1e6);
end
if p.dfOn && der.N_PRI * der.nfft * nc > 4e7
    error(id, 'The Doppler-filtered cube would hold %.3g M samples (at most 40 M): use less zero padding', ...
        der.N_PRI * der.nfft * nc / 1e6);
end
end
