function p = targetPreset(name, p)
%TARGETPRESET  Fill p.targets with a teaching scenario. Spacings use the compressed resolution
%   cell 1/B in delay (c/(2B) in range), so a rectangular pulse of the same T cannot resolve them.
%   'Single target'                    one 0 dB target at 0.4 PRI
%   'Two targets, resolvable'          2 cells apart (dip between peaks)
%   'Two targets, unresolved'          0.5 cell apart (peaks merge)
%   'Strong + weak (sidelobe masking)' 30 dB apart, weak one 5.5 cells away, on an LFM sidelobe
%                                      (LFM sidelobes there are ~ -25 dB; NLFM or a window reveals it)
%   'Eclipsed target'                  echo starts at 0.5 T, half inside the transmit blank;
%                                      also turns eclipse on
%   'Range-ambiguous target'           delay 1.25 PRI, wraps to 0.25 PRI
[~, der] = core.validateParams(p);
PRI = der.PRI_s;  T = der.T_s;  cell = 1 / p.bw_hz;
switch name
    case 'Single target'
        p.targets = core.makeTargets(0.4*PRI, 0, 0, 0);
    case 'Two targets, resolvable'
        p.targets = core.makeTargets(0.3*PRI + [0, 2*cell], [0 0], [0 0], 0);
    case 'Two targets, unresolved'
        p.targets = core.makeTargets(0.3*PRI + [0, 0.5*cell], [0 0], [0 0], 0);
    case 'Strong + weak (sidelobe masking)'
        p.targets = core.makeTargets(0.3*PRI + [0, 5.5*cell], [0 -30], [0 0], 0);
    case 'Eclipsed target'
        p.targets = core.makeTargets(0.5*T, 0, 0, 0);
        p.eclipseOn = true;
    case 'Range-ambiguous target'
        p.targets = core.makeTargets(1.25*PRI, 0, 0, 0);
    otherwise
        error('core:badParam', 'Unknown target preset "%s"', name);
end
end
