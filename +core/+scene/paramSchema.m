function S = paramSchema()
%PARAMSCHEMA  Scalar parameters of the IQ-datacube scene, shared by the signal-chain apps:
%   carrier, waveform, pulse compression, antenna, ownship kinematics and simulation settings.
%   Targets are a struct array with their own table (core.scene.targetSchema).
%   Columns: see core.scene.schemaTable. Internal units are SI.
%   Defaults: GetParams look 1 (ref/GetParams.m, copied in core.getParamsDefaults) and the ownship
%   (Rxship) of ref/Scenarios/narwal_acc.m. The scene is monostatic: the ownship transmits and
%   receives (Blaine 2026-11-28).
gp = core.getParamsDefaults();
c  = 299792458;
d0 = c / max(gp.rf_hz) / (1 + sind(75));     % GetParams antenna.element_spacing_m = 0.2774 m
wins = {'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'};
C = {
% ---- carrier (top bar)
'fc_hz'        'Hz'    520e6        100e6  12e9   10e6  {}  'carrier'  'Blaine 2026-11-29 (GetParams waveform.rf_hz(1) = 470 MHz)'  'Centre frequency fc; wavelength lambda = c/fc'
% ---- waveform
'prf_hz'       'Hz'    gp.prf_hz(1) 200    50e3   10    {}  'waveform' 'GetParams waveform.prf_hz(1)' 'Pulse repetition frequency; snapped so the PRI holds a whole number of samples'
'cpi_s'        's'     0.2          5e-3   1      5e-3  {}  'waveform' 'GetParams waveform.cpi_s'     'Coherent processing interval; sets the number of pulses N = round(PRF x CPI)'
'duty'         ''      gp.duty      0.01   0.4    0.01  {}  'waveform' 'GetParams waveform.pulse_duty' 'Duty cycle; pulse width T = duty x PRI (phase codes: T = chips/B)'
'bw_hz'        'Hz'    gp.bw_hz     50e3   20e6   50e3  {}  'waveform' 'GetParams waveform.bw_hz'     'Bandwidth B; range resolution c/(2B)'
'osf'          ''      gp.fs_over_bw 1     8      1     {}  'waveform' 'GetParams sample_freq_hz = 2 bw_hz' 'Oversampling fs/B (integer); range bin c/(2 fs)'
'modulation'   ''      'NLFM'       []     []     []    {'Rect','LFM','NLFM','PhaseCode'} 'waveform' 'GetParams waveform_type TANNLFM' 'Modulation on pulse (NLFM = tangent NLFM)'
'chirpDir'     ''      'up'         []     []     []    {'up','down'} 'waveform' 'GetParams up_or_down = 0' 'Chirp direction'
'nlfm_a'       ''      gp.a_tanfm   0      1      0.05  {}  'waveform' 'GetParams a_tanfm'  'Tangent-NLFM mix: 0 = LFM, 1 = pure tangent'
'nlfm_g'       ''      gp.g_tanfm   0.05   1.55   0.05  {}  'waveform' 'GetParams g_tanfm'  'Tangent-NLFM steepness (< pi/2)'
'code'         ''      'Barker'     []     []     []    {'Barker','Frank'} 'waveform' 'spec' 'Phase-code family'
'codeLen'      ''      13           2      64     1     {}  'waveform' 'spec' 'Phase-code length: Barker 2-13, Frank M^2'
% ---- pulse compression
'pcOn'         ''      true         []     []     []    {}  'sigproc'  'spec' 'Apply pulse compression (matched filter along fast time)'
'pcTaper'      ''      'chebyshev'  []     []     []    wins 'sigproc' 'GetParams sigproc.pc_taper' 'Pulse-compression amplitude taper'
'pcTaperPlacement' ''  'tx'         []     []     []    {'rx','tx'} 'sigproc' 'Blaine 2026-11-30: tx, as ref/PulseCompression + WaveformGenerator (was rx, from MFE 2026-11-19)' 'rx: taper the filter only (mismatched); tx: taper the transmitted pulse'
% ---- antenna: uniform linear array along the body right axis, broadside = nose
'numElem'      ''      60           2      256    1     {}  'antenna'  'GetParams antenna.num_tx_elements' 'Array elements (transmit uses all of them)'
'subarrayRatio' ''     4            1      10     1     {}  'antenna'  'Blaine 2026-11-29: 4:1 (GetParams elem_per_subarray = 2)' 'Subarray ratio r:1: consecutive groups of r elements form the receive channels (a partial last group is a channel too). Smaller r = more channels = slower updates.'
'failPct'      '%'     0            0      50     1     {}  'antenna'  'Blaine 2026-11-29 (from APE)' 'Percentage of elements failed at random (they neither transmit nor receive)'
'failSeed'     ''      1            0      1e6    1     {}  'antenna'  'spec' 'Seed of the failed-element draw (the Randomize button draws a new one)'
'elemPattern'  ''      'Cosine'     []     []     []    {'Isotropic','Cosine','Sinc'} 'antenna' 'Blaine 2026-11-29: cosine roll-off (GetParams: isotropic)' 'Element gain pattern (core.array.elementPattern, as in APE)'
'cosPowAz'     ''      1.5          0      10     0.1   {}  'antenna'  'toolbox default (APE)' 'Cosine element: field ~ cos(az)^m'
'cosPowEl'     ''      1.5          0      10     0.1   {}  'antenna'  'toolbox default (APE)' 'Cosine element: field ~ cos(el)^n'
'sincBwAz_deg' 'deg'   60           5      180    1     {}  'antenna'  'APE default' 'Sinc element 3-dB beamwidth in azimuth'
'sincBwEl_deg' 'deg'   60           5      180    1     {}  'antenna'  'APE default' 'Sinc element 3-dB beamwidth in elevation'
'elemSpacing_m' 'm'    d0           0.01   5      0.001 {}  'antenna'  'GetParams antenna.element_spacing_m' 'Element spacing d (fixed in metres, so d/lambda changes with fc)'
'elemPower_w'  'W'     200          1      1e5    1     {}  'antenna'  'Blaine 2026-11-29 (GetParams antenna.peak_power_watts = 114)' 'Peak transmit power per element'
'elemGain_db'  'dB'    -4           -30    30     0.1   {}  'antenna'  'Blaine 2026-11-29 (GetParams antenna.peak_gain_linear = 0.2)' 'Element peak gain (at the element boresight)'
'noiseFigure_db' 'dB'  5            0      20     0.1   {}  'antenna'  'GetParams antenna.noise_figure_db' 'Receiver noise figure'
'sysLoss_db'   'dB'    5            0      30     0.1   {}  'antenna'  'GetParams antenna.system_losses_db' 'System losses'
'atmLoss_dbpkm' 'dB/km' 0.0015      0      0.1    5e-4  {}  'antenna'  'GetParams antenna.atm_loss_per_km_db' 'One-way atmospheric loss per km'
'beamAz_deg'   'deg'   20           -75    75     0.1   {}  'antenna'  'narwal_acc target azimuth (GetParams command.steering_angle_deg)' 'Beam steering azimuth from the nose (positive = right)'
% ---- ownship (narwal_acc Rxship), initial state at t = 0
'ownE_m'       'm'     0            -1e6   1e6    100   {}  'ownship'  'narwal_acc Rxship.startEnu_m' 'Ownship East at t = 0'
'ownN_m'       'm'     0            -1e6   1e6    100   {}  'ownship'  'narwal_acc Rxship.startEnu_m' 'Ownship North at t = 0'
'ownU_m'       'm'     10000        0      3e4    100   {}  'ownship'  'narwal_acc Rxship.startEnu_m' 'Ownship Up (altitude) at t = 0'
'ownVE_mps'    'm/s'   -343         -3000  3000   1     {}  'ownship'  'narwal_acc Rxship.velEnu_mps' 'Ownship velocity East'
'ownVN_mps'    'm/s'   0            -3000  3000   1     {}  'ownship'  'narwal_acc Rxship.velEnu_mps' 'Ownship velocity North'
'ownVU_mps'    'm/s'   0            -1000  1000   1     {}  'ownship'  'narwal_acc Rxship.velEnu_mps' 'Ownship velocity Up'
'ownAE_mps2'   'm/s^2' 0            -100   100    0.5   {}  'ownship'  'narwal_acc Rxship.accEnu_mps2' 'Ownship acceleration East'
'ownAN_mps2'   'm/s^2' 0            -100   100    0.5   {}  'ownship'  'narwal_acc Rxship.accEnu_mps2' 'Ownship acceleration North'
'ownAU_mps2'   'm/s^2' 0            -100   100    0.5   {}  'ownship'  'narwal_acc Rxship.accEnu_mps2' 'Ownship acceleration Up'
'ownHdgE'      ''      -1           -1     1      0.01  {}  'ownship'  'Blaine 2026-11-30 (= velocity direction)' 'Heading East: nose direction at t = 0 (normalized with N, U); the array boresight. Differs from the velocity = crabbing'
'ownHdgN'      ''      0            -1     1      0.01  {}  'ownship'  'Blaine 2026-11-30 (= velocity direction)' 'Heading North (normalized with E, U)'
'ownHdgU'      ''      0            -1     1      0.01  {}  'ownship'  'Blaine 2026-11-30 (= velocity direction)' 'Heading Up (normalized with E, N)'
% ---- simulation
't0_s'         's'     0            0      30     0.2   {}  'sim'      'Blaine 2026-11-28' 'Scene time: objects propagate from their t = 0 states; the CPI starts transmitting at t0'
'noiseOn'      ''      true         []     []     []    {}  'sim'      'GetParams sim.generate_noise' 'Add receiver noise (unit power per complex sample)'
'seed'         ''      1            0      1e6    1     {}  'sim'      'spec' 'Noise random seed'
'rcsSeed'      ''      1            0      1e6    1     {}  'sim'      'Blaine 2026-11-28' 'Seed of the Swerling RCS draws (the Randomize button draws a new one)'
'swerling'     ''      0            0      4      1     {}  'sim'      'spec (GetParams sim.swerling_type = 2)' 'Swerling model 0-4; one RCS draw per CPI (ref/utils/calcPdPfa convention)'
'eclipseOn'    ''      true         []     []     []    {}  'sim'      'ref GenerateDataCube drops samples during transmit' 'Blank the receiver while the pulse is transmitted'
'fastTimeDop'  ''      false        []     []     []    {}  'sim'      'GetParams sim.fast_time_dop_shift' 'Apply the Doppler shift within each pulse too (range-Doppler coupling)'
};
S = core.scene.schemaTable(C);
end
