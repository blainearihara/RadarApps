function gp = getParamsDefaults()
%GETPARAMSDEFAULTS  Waveform/sigproc values copied from ref/GetParams.m (version of 2026-11-15).
%   GetParams itself cannot be called from this project: it depends on scenario, platform and
%   detection functions (narwal_acc, Platform, Target, calcPdPfa, cf, ...) that are not in ref/.
%   Each field below cites the GetParams field it was copied from. Keep in sync by hand.
gp.prf_hz        = [820 790 760 730 700 670 640 610 580]; % waveform.prf_hz (before CPI quantization)
gp.rf_hz         = (470:10:550) * 1e6;  % waveform.rf_hz  (carrier; not used at baseband)
gp.duty          = 0.15;                % waveform.pulse_duty  -> T = duty/PRF
gp.bw_hz         = 0.5e6;               % waveform.bw_hz
gp.fs_over_bw    = 2;                   % waveform.sample_freq_hz = 2*bw_hz ("as processed")
gp.waveform_type = 'TANNLFM';           % waveform.waveform_type
gp.a_tanfm       = 0.5;                 % waveform.a_tanfm
gp.g_tanfm       = 1.5;                 % waveform.g_tanfm
gp.up_or_down    = 0;                   % waveform.up_or_down (0 = up-chirp)
gp.pc_taper      = 'chebyshev';         % sigproc.pc_taper (pulse-compression taper)
end
