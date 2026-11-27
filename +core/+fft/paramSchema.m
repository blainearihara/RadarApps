function s = paramSchema()
%PARAMSCHEMA Parameter table for the FFT Explorer.
%   Each entry: name, unit, default, min, max, choices, group, desc.
%   Numeric parameters are validated against [min, max]; char parameters against
%   choices; logical parameters must be true/false. The tone list (p.tones) is
%   validated separately in core.fft.validateParams.
wins = {'Rectangular','Hann','Hamming','Blackman','Blackman-Harris','Flat top','Kaiser','Chebyshev'};
S = {
% name           unit     default         min     max      choices                                         group       desc
'fs_hz'          'Hz'     1000            1       1e7      {}                                              'Sampling'  'Sample rate fs; sample spacing dt = 1/fs'
'T_s'            's'      0.064           1e-6    1e4      {}                                              'Sampling'  'Signal duration T; the record holds N = round(T fs) samples (4 ... 8192)'
'showCont'       ''       true            []      []       {}                                              'Sampling'  'Draw the continuous-time signal'
'showSamples'    ''       true            []      []       {}                                              'Sampling'  'Draw the discrete samples x[n] = x(n dt)'
'complexSig'     ''       false           []      []       {}                                              'Signal'    'false: real cosines A cos(2 pi f t + phi); true: complex exponentials A e^{j(2 pi f t + phi)}'
'dc'             ''       0               -10     10       {}                                              'Signal'    'Constant (DC) offset added to the signal'
'noiseOn'        ''       false           []      []       {}                                              'Signal'    'Add white Gaussian noise'
'snr_db'         'dB'     20              -40     80       {}                                              'Signal'    'Per-sample SNR of a unit-amplitude tone (tone power / noise variance)'
'seed'           ''       1               0       1e6      {}                                              'Signal'    'Noise random seed'
'window'         ''       'Rectangular'   []      []       wins                                            'Analysis'  'Window w[n] applied before the FFT'
'kaiserBeta'     ''       6               0       20       {}                                              'Analysis'  'Kaiser window shape (larger = lower sidelobes, wider mainlobe)'
'chebSll_db'     'dB'     80              20      150      {}                                              'Analysis'  'Chebyshev window sidelobe level'
'method'         ''       'DFT (filter bank)' []  []       {'DFT (filter bank)','FFT'}                     'Transform' 'DFT: a bank of M correlators at frequencies you choose. FFT: the fast algorithm, fixed grid k fs/NFFT'
'bankMin_hz'     'Hz'     0               -1e9    1e9      {}                                              'Transform' 'Lowest filter frequency of the DFT bank'
'bankMax_hz'     'Hz'     500             -1e9    1e9      {}                                              'Transform' 'Highest filter frequency of the DFT bank'
'bankStep_hz'    'Hz'     15.625          1e-9    1e9      {}                                              'Transform' 'Spacing between bank filters; M = floor((max - min)/spacing) + 1'
'showFftBins'    ''       true            []      []       {}                                              'Transform' 'Overlay the FFT bins on the DFT bank (they coincide when the bank sits on the FFT grid)'
'showBankResp'   ''       false           []      []       {}                                              'Transform' 'Draw each bank filter''s frequency response (its passband)'
'padFactor'      ''       1               1       64       {}                                              'Transform' 'Zero padding (FFT): FFT length NFFT = padFactor x N'
'specView'       ''       'Magnitude'     []      []       {'Magnitude','Power spectrum','PSD','Phase','Real & imaginary'} 'Display' 'What the Spectrum tab plots'
'magDb'          ''       false           []      []       {}                                              'Display'   'Magnitude on a dB scale (20 log10)'
'ampScale'       ''       'Tone amplitude' []     []       {'Tone amplitude','Raw |X[k]|'}                 'Display'   'Tone amplitude: scaled so a tone of amplitude A on a bin reads A. Raw: |X[k]| as the FFT returns it'
'sides'          ''       'One-sided'     []      []       {'One-sided','Two-sided (centred)','Two-sided (0 to fs)'} 'Display' 'Frequency range shown'
'freqAxis'       ''       'Hz'            []      []       {'Hz','Bin k','Cycles/sample'}                  'Display'   'Frequency axis unit (time axis: seconds for Hz, sample n otherwise)'
'showDtft'       ''       true            []      []       {}                                              'Display'   'Draw the DTFT (the continuous spectrum the FFT bins sample)'
'showTrue'       ''       true            []      []       {}                                              'Display'   'Mark the true tone frequencies'
'showPeriodic'   ''       false           []      []       {}                                              'Display'   'Draw the periodic extension the DFT assumes (copies of the record either side)'
'showWindow'     ''       true            []      []       {}                                              'Display'   'Draw the window shape and the windowed samples'
'phaseMask_db'   'dB'     40              0       400      {}                                              'Display'   'Hide phase of bins more than this far below the peak (their phase is meaningless)'
'floor_db'       'dB'     80              10      300      {}                                              'Display'   'Range of dB plots below the peak'
'kSel'           ''       8               0       1e7      {}                                              'Display'   'FFT bin shown in the bin explorer (0 ... NFFT-1)'
'mSel'           ''       8               0       1e7      {}                                              'Display'   'DFT bank filter shown in the bin explorer (0 ... M-1)'
'fftStage'       ''       3               0       3        {}                                              'Display'   'Butterfly stage highlighted in the How-the-FFT-works tab'
};
s = cell2struct(S, {'name','unit','default','min','max','choices','group','desc'}, 2);
end
