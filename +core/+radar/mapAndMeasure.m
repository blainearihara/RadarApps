function [P, bfOut, beam, meas] = mapAndMeasure(cfg, Z, tr, sel, bfOut)
%MAPANDMEASURE  Beamform (or combine channels), pick each target's beam, measure the peaks.
%   [P, bfOut, beam, meas] = core.radar.mapAndMeasure(cfg, Z, tr, sel, bfOut)
%   - Beamforming on: bfOut = core.beam.process(cfg.bf, Z, beams, bfOut), reusing a cached bfOut
%     for the same Z and settings when one is passed in (JDL adds only the beams it lacks). Every target is measured in the beam nearest its CPI-centre
%     azimuth (beam(k)); P is the map of target sel's beam: AMF power, or ACE when
%     cfg.bf.stat is 'ACE' (STAP methods).
%   - Beamforming off: P = core.doppler.combineChannels (App 4), beam = NaN.
%   meas.expected_db with beamforming adds the gain of an ideal untapered beam pointed at the
%   target, G = |a_t|^2 / |a_ref|^2 (a = channel sums core.beam.steering, ref = a full healthy
%   subarray), so peak - expected is the method's loss (beam straddle, taper, adaptivity).
%   No targets: P is the centre beam.
K = numel(tr);
if ~cfg.bf.on
    P = core.doppler.combineChannels(Z, cfg.sp.chanView, cfg.sp.chanSel);
    meas = core.doppler.measure(cfg, P, tr);
    if K > 0, [meas.gainBf_db] = deal(0); end
    bfOut = struct('P', [], 'ace', [], 'done', [], 'info', [], 'method', 'off', 'time_s', 0);
    beam = nan(K, 1);
    return
end
beam = ones(K, 1);
for k = 1:K, [~, beam(k)] = min(abs(cfg.bf.beamAz_deg - tr(k).az_c_deg)); end
if K == 0, need = ceil(numel(cfg.bf.beamAz_deg) / 2); else, need = unique(beam).'; end
if nargin < 5, bfOut = []; end
bfOut = core.beam.process(cfg.bf, Z, need, bfOut);     % JDL: only the beams needed (or missing)
pick = @(b) bfOut.P(:, :, b);
if strcmp(cfg.bf.stat, 'ACE') && ~isempty(bfOut.ace), pick = @(b) bfOut.ace(:, :, b); end
if K == 0, P = pick(ceil(size(bfOut.P, 3) / 2)); else, P = pick(beam(min(max(sel, 1), K))); end
meas = struct([]);
for k = 1:K
    m = core.doppler.measure(cfg, pick(beam(k)), tr(k));
    [~, Gr, ~, ~, S, E2] = core.scene.arrayGains(cfg, tr(k).az_c_deg, tr(k).el_c_deg);
    a = S ./ sqrt(max(cfg.ant.Malive, 1)).';
    m.gainBf_db = 10*log10(sum(abs(a).^2) * cfg.ant.ge * E2 / Gr);
    m.expected_db = m.expected_db + m.gainBf_db;
    m.beam = beam(k);
    meas = [meas; m]; %#ok<AGROW>
end
end
