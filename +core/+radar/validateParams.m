function [p, der] = validateParams(p)
%VALIDATEPARAMS  Check Radar App Explorer parameters: the clutter and beamforming rows here,
%   the rest by core.doppler.validateParams (errors with id 'doppler:badParam').
id = 'doppler:badParam';
p = core.scene.checkParams(p, core.radar.paramSchema(), id);
for n = {'numBeams', 'mbBanks', 'mbCutCells', 'mbGuardCells', 'mbTrainCells', 'jdlAngBins', 'jdlDopBins', 'jdlTrainCells', 'jdlGuardCells'}
    p.(n{1}) = round(p.(n{1}));
end
if mod(p.jdlDopBins, 2) == 0 || mod(p.jdlAngBins, 2) == 0
    error(id, 'JDL angle and Doppler bins must be odd (centred on the cell): %d x %d', p.jdlAngBins, p.jdlDopBins);
end
[p, der] = core.doppler.validateParams(p);
end
