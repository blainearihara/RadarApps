function cfg = config(p)
%CONFIG  Configuration container of the Radar App Explorer: core.doppler.config plus
%   cfg.clut (ground clutter) and cfg.bf (beamforming, core.beam.config).
p = core.radar.validateParams(p);
cfg = core.doppler.config(p);
cfg.p = p;
cfg.clut = struct('on', p.clutterOn, 'gamma_db', p.clutterGamma_db, 'flatEarth', p.flatEarth, ...
    'earthRadius_m', 6371000, 'azStep_deg', 0.25);           % GetParams sim.earth_radius_m; GenerateClutterCube az_step_deg
cfg.bf = core.beam.config(cfg);
end
