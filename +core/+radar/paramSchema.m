function S = paramSchema()
%PARAMSCHEMA  Parameters of the Radar App Explorer: the Doppler Filter Explorer's table
%   (core.doppler.paramSchema) plus ground clutter and beamforming. Columns: core.scene.schemaTable.
%   Defaults: ref/GetParams.m (2026-12-06) and the beamformer classes in ref/.
wins = {'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'};
C = {
% ---- ground clutter (ref/GenerateClutterCube.m)
'clutterOn'      ''    true    []    []    []    {}  'sim'     'GetParams sim.generate_clutter' 'Add ground clutter (constant-gamma rings out to the radar horizon)'
'clutterGamma_db' 'dB' -10     -40   10    1     {}  'sim'     'GetParams sim.clutter_gamma_db' 'Constant-gamma reflectivity: sigma = gamma sin(graze) R dphi dR'
'flatEarth'      ''    false   []    []    []    {}  'sim'     'GetParams sim.flat_earth' 'Flat-earth clutter geometry (else a 6371 km spherical earth)'
% ---- beamforming
'bfOn'           ''    true    []    []    []    {}  'sigproc' 'spec' 'Apply beamforming (off: the map combines the channels as in App 4)'
'bfMethod'       ''    'jdl'   []    []    []    {'conventional','mvdr','multibin','jdl'} 'sigproc' 'GetParams sim.beamform_method = jdlstap' 'Beamformer: conventional, MVDR, multi-bin post-Doppler STAP, or JDL STAP'
'numBeams'       ''    5       1     15    1     {}  'sigproc' 'GetParams sigproc.num_beams' 'Output beams around the beam azimuth, half a 3-dB beamwidth apart (Blaine 2026-12-07)'
'bfTaper'        ''    'none'  []    []    []    wins 'sigproc' 'GetParams sigproc.bf_taper' 'Taper across the channels (conventional and MVDR)'
'mvdrLoad'       ''    1e-3    0     1     1e-4  {}  'sigproc' 'ref MinimumVarianceDistortionlessResponse' 'MVDR diagonal loading, times the mean channel power'
'mbBanks'        ''    3       1     7     1     {}  'sigproc' 'GetParams sigproc.num_dop_filt_banks' 'Multi-bin STAP: Doppler bins per snapshot'
'mbCutCells'     ''    90      10    600   10    {}  'sigproc' 'GetParams sigproc.stap_cut_cells' 'Multi-bin STAP: range cells per block sharing one covariance'
'mbGuardCells'   ''    2       0     20    1     {}  'sigproc' 'GetParams sigproc.stap_guard_cells' 'Multi-bin STAP: guard cells each side of a block'
'mbTrainCells'   ''    450     20    2000  10    {}  'sigproc' 'GetParams sigproc.stap_train_cells' 'Multi-bin STAP: training cells per block, split either side'
'mbDiagLoad'     ''    1       0     10    0.1   {}  'sigproc' 'GetParams sigproc.stap_diag_load' 'Multi-bin STAP: loading, times the noise power (noise-shaped, shrinkage form)'
'jdlAngBins'     ''    3       1     7     2     {}  'sigproc' 'GetParams sigproc.jdl_num_angle_bins' 'JDL STAP: beams in the localized processing region, centred on each output beam (Blaine 2026-12-07)'
'jdlDopBins'     ''    5       1     9     2     {}  'sigproc' 'GetParams sigproc.jdl_num_dop_bins' 'JDL STAP: Doppler bins in the localized processing region (odd)'
'jdlTrainCells'  ''    60      5     300   1     {}  'sigproc' 'GetParams sigproc.jdl_train_cells' 'JDL STAP: training range cells each side of the cell under test'
'jdlGuardCells'  ''    6       0     20    1     {}  'sigproc' 'Blaine 2026-12-07: 6 (GetParams jdl_guard_cells = 2 self-nulls the target by 7 dB)' 'JDL STAP: guard cells each side of the cell under test (keep the compressed pulse out of the training)'
'jdlDiagLoad'    ''    0.3     0     10    0.05  {}  'sigproc' 'GetParams sigproc.jdl_diag_load' 'JDL STAP: loading, times the noise power (noise-shaped)'
'bfStat'         ''    'AMF'   []    []    []    {'AMF','ACE'} 'display' 'ref MultiBinPostDopSTAP / JdlStap outputs' 'STAP map: adaptive matched filter power or adaptive coherence estimator (0-1)'
'angSpan'        ''    'subarray' [] []    []    {'subarray','full'} 'display' 'Claude 2026-12-07' 'Angle cut: the subarray field of view (between its 3-dB points: no grating lobes) or all of -90...90 deg'
};
S = [core.doppler.paramSchema(); core.scene.schemaTable(C)];
end
