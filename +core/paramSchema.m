function S = paramSchema()
%PARAMSCHEMA  Single source of truth for every app parameter.
%   S is a struct array with fields:
%     name, unit, default, min, max, choices, group, source, desc
%   min/max = NaN means "checked dynamically" in core.validateParams (e.g. limits that depend on
%   T, B or the PRI). Internal units are SI; the UI converts for display (us, MHz, km).
gp = core.getParamsDefaults();
T0 = gp.duty / gp.prf_hz(1);           % GetParams look 1: T = duty/PRF = 182.9 us
winList = {'none','hamming','hann','blackman','kaiser','tukey','taylor','chebyshev'};
S = [ ...
 r('modulation','', 'LFM', NaN,NaN, {'Rect','LFM','NLFM','PhaseCode'}, 'waveform', 'spec', 'Pulse modulation (NLFM = tangent NLFM, ref TANNLFM)')
 r('look','', 1, 0, numel(gp.prf_hz), {}, 'waveform', 'GetParams waveform.prf_hz', 'GetParams PRF index; 0 = custom T (core.applyLook sets pw_s)')
 r('pw_s','s', T0, 1e-6, 2e-3, {}, 'waveform', 'GetParams pulse_duty/prf_hz(1)', 'Pulse width T (snapped to whole samples)')
 r('bw_hz','Hz', gp.bw_hz, 1e4, 50e6, {}, 'waveform', 'GetParams waveform.bw_hz', 'Sweep bandwidth B; also sets fs = osf*B')
 r('chirpDir','', 'up', NaN,NaN, {'up','down'}, 'waveform', 'GetParams up_or_down', 'Chirp direction')
 r('nlfm_a','', gp.a_tanfm, 0, 1, {}, 'waveform', 'GetParams a_tanfm', 'Tangent-NLFM mix: 0 = LFM, 1 = pure tangent')
 r('nlfm_g','', gp.g_tanfm, 0.05, 1.55, {}, 'waveform', 'GetParams g_tanfm', 'Tangent-NLFM steepness (< pi/2)')
 r('code','', 'Barker', NaN,NaN, {'Barker','Frank'}, 'waveform', 'spec', 'Phase-code family')
 r('codeLen','', 13, 2, 64, {}, 'waveform', 'spec', 'Phase-code length: Barker 2-13, Frank M^2 (M = 2..8); T = N/B')
 r('duty','', gp.duty, 0.01, 0.5, {}, 'waveform', 'GetParams pulse_duty', 'Duty cycle d; PRI = T/d')
 r('osf','', 8, 1, 256, {}, 'waveform', 'display choice (GetParams uses 2)', 'Oversampling fs/B (integer; UI offers 2-32, passband view uses more internally)')
 r('fd_hz','Hz', 0, NaN,NaN, {}, 'targets', 'spec', 'Global Doppler added to every target (|fd| <= B/2)')
 r('mfWindow','', 'none', NaN,NaN, winList, 'filter', 'ref WindowType; GetParams pc_taper = chebyshev', 'Amplitude window')
 r('windowPlacement','', 'rx', NaN,NaN, {'rx','tx'}, 'filter', 'Blaine 2026-11-19', 'rx: taper the filter only (mismatched); tx: taper the transmit pulse (matched)')
 r('eclipseOn','', false, NaN,NaN, {}, 'receiver', 'spec', 'Blank the receiver during transmit')
 r('trec_s','s', 0, 0, NaN, {}, 'receiver', 'spec', 'Receiver recovery time after transmit (<= T)')
 r('noiseOn','', false, NaN,NaN, {}, 'noise', 'spec', 'Add complex AWGN')
 r('snr_db','dB', 0, -30, 40, {}, 'noise', 'spec', 'Input SNR per sample of a 0 dB target (signal power / noise power in fs)')
 r('seed','', 1, 0, 2^31-1, {}, 'noise', 'spec', 'RNG seed for the noise realization')
 r('margin_s','s', 0, 0, NaN, {}, 'display', 'spec', 'Output-plot time shown before t = 0 (end of previous PRI); NaN = T')
 r('zoom','', 1, 1e-3, 1, {}, 'display', 'spec', 'Visible window [-margin, zoom*PRI]')
 r('view','', 'fixedFilter', NaN,NaN, {'fixedFilter','correlation'}, 'display', 'spec', 'Sliding view')
 r('sigComp','', 'Re', NaN,NaN, {'Re','Im'}, 'display', 'spec', 'Component on the signal plot')
 r('outComp','', 'abs', NaN,NaN, {'Re','Im','abs'}, 'display', 'spec', 'Component on the output plot')
 r('outDb','', true, NaN,NaN, {}, 'display', 'spec', 'dB scale (|y| only)')
 r('axisUnit','', 'time', NaN,NaN, {'time','range'}, 'display', 'spec', 'Output axis in time (us) or range R = c t/2')
 r('distUnit','', 'km', NaN,NaN, {'km','nmi'}, 'display', 'user', 'Unit of every displayed distance: km (m for small ones) or nmi')
 r('ghost','', true, NaN,NaN, {}, 'display', 'spec', 'Show full-output ghost curve')
 r('showH','', true, NaN,NaN, {}, 'display', 'spec', 'Show the filter h(u)')
 r('passband','', false, NaN,NaN, {}, 'display', 'spec', 'Passband (real RF) view with a scaled-down carrier')
 r('fcRatio','', 2, 1, 10, {}, 'display', 'spec', 'Display carrier fc / B for the passband view')
 r('playRate','1/s', 0.125, 1e-3, 2, {}, 'display', 'spec', 'Fraction of the PRI swept per second during Play')
];
end

function s = r(name, unit, def, mn, mx, choices, group, source, desc)
s = struct('name', name, 'unit', unit, 'default', {def}, 'min', mn, 'max', mx, ...
    'choices', {choices}, 'group', group, 'source', source, 'desc', desc);
end
