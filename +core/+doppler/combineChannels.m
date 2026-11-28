function P = combineChannels(Z, view, sel)
%COMBINECHANNELS  Power map from the channels (before any beamforming).
%   P = core.doppler.combineChannels(Z, view, sel)
%     'max'      max_c |Z_c|^2   (a target is the same height in every channel, noise rises)
%     'mean'     mean_c |Z_c|^2  (noise floor stays at 1 = 0 dB)
%     'channel'  |Z_sel|^2
switch view
    case 'max',     P = max(abs(Z).^2, [], 3);
    case 'mean',    P = mean(abs(Z).^2, 3);
    case 'channel', P = abs(Z(:, :, sel)).^2;
    otherwise, error('doppler:badParam', 'Unknown channel view "%s"', view);
end
end
