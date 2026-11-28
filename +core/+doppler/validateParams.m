function [p, der] = validateParams(p)
%VALIDATEPARAMS  Check Doppler Filter Explorer parameters and compute the timing grid.
%   [p, der] = core.doppler.validateParams(p) fills missing fields with defaults, rounds
%   integer fields, checks p.targets, and errors (id 'doppler:badParam') on bad values.
%   der = core.scene.timing(p) plus nfftStops and nfft (Doppler FFT size).
id = 'doppler:badParam';
p = core.scene.checkParams(p, core.doppler.paramSchema(), id);
for n = {'osf', 'codeLen', 'numElem', 'numChan', 'seed', 'rcsSeed', 'swerling', 'dopFftStep', 'chanSel'}
    p.(n{1}) = round(p.(n{1}));
end
if ~isfield(p, 'targets'), p.targets = core.scene.makeTarget(); end
p.targets = core.scene.checkTargets(p.targets, id);
if mod(p.numElem, p.numChan) ~= 0
    error(id, '%d elements cannot be split into %d equal channels', p.numElem, p.numChan);
end
if p.chanSel > p.numChan, error(id, 'chanSel = %d but there are %d channels', p.chanSel, p.numChan); end
der = core.scene.timing(p, id);
der.nfftStops = core.doppler.fftSizes(der.N);
der.nfft = der.nfftStops(p.dopFftStep + 1);
% memory guard: complex double cube, before and after Doppler filtering
if der.N_PRI * der.N * p.numChan > 2e7
    error(id, 'The datacube would hold %.3g M samples (at most 20 M): lower B, osf, CPI or channels', ...
        der.N_PRI * der.N * p.numChan / 1e6);
end
if p.dfOn && der.N_PRI * der.nfft * p.numChan > 4e7
    error(id, 'The Doppler-filtered cube would hold %.3g M samples (at most 40 M): use less zero padding', ...
        der.N_PRI * der.nfft * p.numChan / 1e6);
end
end
