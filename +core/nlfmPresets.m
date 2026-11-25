function P = nlfmPresets()
%NLFMPRESETS  Tangent-NLFM (a, g) presets. PSLR / mainlobe width (vs LFM) measured at BT = 100,
%   no window (test 6, 2026-11-19).
P = struct('name', {'GetParams (a 0.5, g 1.5): -22 dB', 'Medium (a 0.7, g 1.4): -32 dB', ...
                    'Low (a 0.9, g 1.3): -34 dB', 'Very low (a 1.0, g 1.5): -45 dB'}, ...
           'a', {0.5, 0.7, 0.9, 1.0}, 'g', {1.5, 1.4, 1.3, 1.5});
end
