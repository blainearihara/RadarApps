function s = paramSchema()
%PARAMSCHEMA Parameter table for the Array Pattern Explorer.
%   Each entry: name, unit, default, min, max, choices, group, desc.
%   Numeric parameters are validated against [min, max]; char parameters
%   against choices.
tapers = {'None','Taylor','Chebyshev','Hamming','Hann','Blackman'};
S = {
% name            unit     default        min     max     choices                                  group      desc
'fc_hz'           'Hz'     300e6          1e6     100e9   {}                                       'Array'    'Design (centre) frequency; spacing in wavelengths refers to it'
'shape'           ''       'Rectangular'  []      []      {'Rectangular','Linear','Circular aperture','Ring'} 'Array' 'Overall array layout'
'lattice'         ''       'Rectangular'  []      []      {'Rectangular','Triangular'}             'Array'    'Element lattice (triangular offsets every other row by half a column)'
'nRows'           ''       8              1       48      {}                                       'Array'    'Rows (along z)'
'nCols'           ''       8              1       64      {}                                       'Array'    'Columns (along y)'
'dy_lam'          'lambda' 0.5            0.05    3       {}                                       'Array'    'Column spacing along y, in design wavelengths'
'dz_lam'          'lambda' 0.5            0.05    3       {}                                       'Array'    'Row spacing along z, in design wavelengths'
'ringN'           ''       16             3       128     {}                                       'Array'    'Elements on the ring (Ring shape)'
'ringRadius_lam'  'lambda' 1.5            0.1     20      {}                                       'Array'    'Ring radius in design wavelengths (Ring shape)'
'element'         ''       'Cosine'       []      []      {'Isotropic','Cosine','Sinc'}            'Element'  'Element radiation pattern'
'backBaffle'      ''       false          []      []      {}                                       'Element'  'Zero element response behind the array (x < 0); isotropic only, cosine/sinc are always baffled'
'cosPowAz'        ''       1.5            0       10      {}                                       'Element'  'Cosine element: field ~ cos(az)^m'
'cosPowEl'        ''       1.5            0       10      {}                                       'Element'  'Cosine element: field ~ cos(el)^n'
'sincBwAz_deg'    'deg'    60             5       180     {}                                       'Element'  'Sinc element 3-dB beamwidth in azimuth'
'sincBwEl_deg'    'deg'    60             5       180     {}                                       'Element'  'Sinc element 3-dB beamwidth in elevation'
'colTaper'        ''       'None'         []      []      tapers                                   'Taper'    'Amplitude taper across columns (shapes the azimuth pattern)'
'colSll_db'       'dB'     30             10      80      {}                                       'Taper'    'Column taper sidelobe level (Taylor/Chebyshev)'
'rowTaper'        ''       'None'         []      []      tapers                                   'Taper'    'Amplitude taper across rows (shapes the elevation pattern)'
'rowSll_db'       'dB'     30             10      80      {}                                       'Taper'    'Row taper sidelobe level (Taylor/Chebyshev)'
'nbar'            ''       4              1       20      {}                                       'Taper'    'Taylor nbar (number of near-in sidelobes held at the design level)'
'steerAz_deg'     'deg'    0              -90     90      {}                                       'Steering' 'Beam steering azimuth'
'steerEl_deg'     'deg'    0              -90     90      {}                                       'Steering' 'Beam steering elevation'
'steerMode'       ''       'Phase shifters' []    []      {'Phase shifters','True time delay'}     'Steering' 'Phase shifters set phase at fc (beam squints off-frequency); time delays are frequency independent'
'phaseBits'       'bits'   0              0       8       {}                                       'Steering' 'Phase-shifter resolution; 0 = ideal (continuous)'
'f_hz'            'Hz'     300e6          1e6     100e9   {}                                       'Steering' 'Operating frequency (steering is set at fc)'
'subRows'         ''       1              1       16      {}                                       'Subarray' 'Rows per subarray (steering applied per subarray when > 1x1)'
'subCols'         ''       1              1       16      {}                                       'Subarray' 'Columns per subarray'
'subSteer'        ''       'Element'      []      []      {'Element','Subarray'}                   'Subarray' 'Element: every element steered. Subarray: one phase per subarray (cheaper, adds quantization lobes)'
'gridStep_deg'    'deg'    1              0.25    5       {}                                       'Display'  'Angle step of the 3D pattern grid'
'dynRange_db'     'dB'     50             10      100     {}                                       'Display'  'Dynamic range of the 3D pattern (radius and colours)'
'geoColor'        ''       'Amplitude'    []      []      {'Amplitude','Phase'}                    'Display'  'Colour the geometry plot by amplitude weight or applied phase'
};
s = cell2struct(S, {'name','unit','default','min','max','choices','group','desc'}, 2);
end
