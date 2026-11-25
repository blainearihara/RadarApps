function [p, der] = validateParams(p)
%VALIDATEPARAMS  Check parameters against core.paramSchema and compute derived quantities.
%   [p, der] = core.validateParams(p) fills missing fields with defaults, canonicalizes choice
%   strings, errors (id 'core:badParam') on bad values, and returns derived quantities in der.
%
%   Sampling model (all modulations): fs = osf*B, dt = 1/fs.
%     N_T   = round(T*fs)       pulse samples (T is snapped to N_T*dt)
%     N_PRI = round(N_T/d)      PRI samples (d is snapped to N_T/N_PRI)
c = 299792458;                       % speed of light (m/s)
S = core.paramSchema();
for k = 1:numel(S)
    nm = S(k).name;
    if ~isfield(p, nm), p.(nm) = S(k).default; end
    v = p.(nm);
    if ~isempty(S(k).choices)
        if ~(ischar(v) || isstring(v)) || ~any(strcmpi(v, S(k).choices))
            error('core:badParam', '%s must be one of: %s', nm, strjoin(S(k).choices, ', '));
        end
        p.(nm) = S(k).choices{find(strcmpi(v, S(k).choices), 1)};
    elseif islogical(S(k).default)
        if ~isscalar(v) || ~(islogical(v) || isnumeric(v))
            error('core:badParam', '%s must be true/false', nm);
        end
        p.(nm) = logical(v);
    else
        if ~isnumeric(v) || ~isscalar(v) || ~isreal(v)
            error('core:badParam', '%s must be a real scalar', nm);
        end
        if isnan(v) && ~strcmp(nm, 'margin_s')
            error('core:badParam', '%s must not be NaN', nm);
        end
        if ~isnan(S(k).min) && v < S(k).min
            error('core:badParam', '%s = %g %s is below the minimum %g', nm, v, S(k).unit, S(k).min);
        end
        if ~isnan(S(k).max) && v > S(k).max
            error('core:badParam', '%s = %g %s is above the maximum %g', nm, v, S(k).unit, S(k).max);
        end
    end
end
if mod(p.osf, 1) ~= 0, error('core:badParam', 'osf must be an integer'); end
if mod(p.codeLen, 1) ~= 0, error('core:badParam', 'codeLen must be an integer'); end

% ---- phase codes: chip width 1/B, so T = N_chips / B (p.pw_s is kept for the other modes) --
pwEff = p.pw_s;
if strcmp(p.modulation, 'PhaseCode')
    core.phaseCode(p.code, p.codeLen);          % validates the code length
    pwEff = p.codeLen / p.bw_hz;
end

% ---- sampling grid -------------------------------------------------------------------------
der.fs_hz  = p.osf * p.bw_hz;               % sample rate (Hz)
der.dt_s   = 1 / der.fs_hz;                  % sample spacing (s)
der.N_T    = round(pwEff * der.fs_hz);       % samples per pulse
if der.N_T < 2, error('core:badParam', 'Pulse is shorter than 2 samples; raise T, B or osf'); end
der.T_s    = der.N_T * der.dt_s;             % snapped pulse width (s)
der.N_PRI  = round(der.N_T / p.duty);        % samples per PRI
der.PRI_s  = der.N_PRI * der.dt_s;           % PRI (s)
der.duty   = der.N_T / der.N_PRI;            % snapped duty cycle
der.prf_hz = 1 / der.PRI_s;

% ---- resolution / gains --------------------------------------------------------------------
% A rectangular (unmodulated) pulse is uncompressed: BT ~ 1, resolution c*T/2.
% For modulated pulses, BT = B*T and range resolution = c/(2B).
if strcmp(p.modulation, 'Rect')
    der.BT = 1;          der.res_m = c * der.T_s / 2;
else
    der.BT = p.bw_hz * der.T_s;  der.res_m = c / (2 * p.bw_hz);
end
der.cg_db    = 10*log10(der.BT);             % compression gain 10*log10(BT) (dB)
der.Runamb_m = c * der.PRI_s / 2;            % unambiguous range c*PRI/2 (m)

% ---- dynamic limits ------------------------------------------------------------------------
if abs(p.fd_hz) > p.bw_hz/2, error('core:badParam', '|fd_hz| must be <= B/2'); end
if p.nlfm_g >= pi/2, error('core:badParam', 'nlfm_g must be < pi/2'); end
if p.trec_s > der.T_s, error('core:badParam', 'trec_s must be <= T'); end
if isnan(p.margin_s), der.margin_s = der.T_s; else, der.margin_s = p.margin_s; end
if der.margin_s > der.PRI_s/2, error('core:badParam', 'margin_s must be <= PRI/2'); end

% ---- eclipsing -----------------------------------------------------------------------------
% Receiver blanked on [0, T + t_rec) of every PRI. Because the scene is periodic, the start of
% the next PRI is the same interval, so echoes running past the PRI end are cut too.
der.N_rec     = round(p.trec_s * der.fs_hz);
der.N_blank   = min(der.N_T + der.N_rec, der.N_PRI);
der.blank_s   = [0, der.N_blank * der.dt_s];
der.blindFull_s    = [0, der.N_rec * der.dt_s];                       % echo fully inside blank
der.blindPartial_s = [der.N_rec*der.dt_s, der.N_blank*der.dt_s; ...   % leading part cut
                      der.PRI_s - der.T_s, der.PRI_s];                % tail wraps into blank

% ---- targets -------------------------------------------------------------------------------
if ~isfield(p, 'targets'), p.targets = core.makeTargets([], [], [], []); end
tf = {'delay_s','amp_db','phase_deg','fd_hz'};
for k = 1:numel(tf)
    if ~isfield(p.targets, tf{k}), [p.targets.(tf{k})] = deal(0); end
end
for k = 1:numel(p.targets)
    t = p.targets(k);
    if ~all(isfinite([t.delay_s t.amp_db t.phase_deg t.fd_hz])) || t.delay_s < 0
        error('core:badParam', 'Target %d has a non-finite value or negative delay', k);
    end
end
end
