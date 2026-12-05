function S = paramSchema()
%PARAMSCHEMA  Parameters of the Doppler Filter Explorer: the shared scene table
%   (core.scene.paramSchema) plus Doppler filtering and display rows. Targets: p.targets
%   (core.scene.targetSchema). Columns: see core.scene.schemaTable.
wins = {'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'};
C = {
'dfOn'         ''      true         []     []     []    {}  'sigproc'  'spec' 'Apply Doppler filtering (FFT across pulses)'
'dfTaper'      ''      'chebyshev'  []     []     []    wins 'sigproc' 'GetParams sigproc.df_taper' 'Doppler (slow-time) taper'
'dopFftStep'   ''      1            0      4      1     {}  'sigproc'  'ref DopplerFilter doppler_fft_size = 2^nextpow2(N)' 'Doppler FFT size: 0 = N (no padding), 1 = next power of 2, 2/3/4 = 2x/4x/8x that'
'rMin_m'       'm'     20*1852      0      2e6    1e3   {}  'sigproc'  'Blaine 2026-11-29: 20 nmi' 'Smallest range of interest: the unfolded map starts here'
'rMax_m'       'm'     100*1852     1e3    2e6    1e3   {}  'sigproc'  'Blaine 2026-11-29: 100 nmi' 'Largest range of interest: sets how many range ambiguities the unfolded map spans'
'rdotMin_mps'  'm/s'   -1029        -1e4   1e4    1     {}  'sigproc'  'Blaine 2026-11-29: Mach 3 closing' 'Most negative (closing) range rate of interest'
'rdotMax_mps'  'm/s'   343          -1e4   1e4    1     {}  'sigproc'  'Blaine 2026-11-29: Mach 1 opening' 'Most positive (opening) range rate of interest'
'cutFold'      ''      'folded'     []     []     []    {'folded','unfolded'} 'display' 'Blaine 2026-12-01' 'Range and Doppler cuts: one unambiguous interval, or unfolded over the extents of interest'
'mapFold'      ''      'folded'     []     []     []    {'folded','unfolded'} 'display' 'Blaine 2026-11-29' 'Datacube map: folded (one unambiguous interval) or unfolded (tiled over the extents of interest)'
'patOverlay'   ''      'on'         []     []     []    {'on','off'} 'display' 'Blaine 2026-11-30' 'Draw the 0 dB SNR antenna pattern on the scenario'
'patAlpha'     ''      0.06         0      1      0.01  {}  'display'  'Blaine 2026-11-30 (very translucent)' 'Opacity of the antenna-pattern overlay'
'chanView'     ''      'mean'       []     []     []    {'max','mean','channel'} 'display' 'Blaine 2026-12-05: mean (was max)' 'Map from the channels: max over channels, mean power, or one channel'
'chanSel'      ''      1            1      256    1     {}  'display'  'spec' 'Channel shown when chanView = channel'
'patternStep_deg' 'deg' 2          0.5    10     0.5   {}  'display'  'APE gridStep_deg' 'Angle step of the 3-D pattern grids (resolution vs speed)'
'distUnit'     ''      'nmi'        []     []     []    {'km','nmi'} 'display' 'Blaine 2026-12-05 (was km)' 'Unit of displayed distances'
'plotDim'      ''      '3D'         []     []     []    {'2D','3D'} 'display' 'Blaine 2026-11-29' 'Plot dimension for every plot that has both: datacube image/surface, array geometry, element and array patterns (3D or az/el cuts)'
'plotScale'    ''      'dB'         []     []     []    {'dB','linear'} 'display' 'Blaine 2026-11-29' 'Plot scale for every power/gain plot: dB or linear'
};
S = [core.scene.paramSchema(); core.scene.schemaTable(C)];
end
