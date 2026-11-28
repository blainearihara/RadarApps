function g = timing(p, id)
%TIMING  Sampling grid and pulse timing of the scene (errors on impossible combinations).
%   g = core.scene.timing(p, id)
%     fs = osf*B, dt = 1/fs                         sample rate / spacing
%     N_PRI = round(fs/PRF), PRI = N_PRI dt         PRF snapped to whole samples per PRI
%     N_T = round(duty*N_PRI) (phase code: chips*osf), T = N_T dt
%     N = round(PRF*CPI)                            pulses in the CPI (GetParams: 164 at look 1)
%     CPI = N*PRI                                   the CPI actually simulated (0.2001 s at look 1)
if nargin < 2, id = 'scene:badParam'; end
g.fs_hz = p.osf * p.bw_hz;
g.dt_s  = 1 / g.fs_hz;
g.N_PRI = round(g.fs_hz / p.prf_hz);
g.pri_s = g.N_PRI * g.dt_s;
g.prf_hz = 1 / g.pri_s;
if strcmp(p.modulation, 'PhaseCode')
    g.N_T = p.codeLen * p.osf;            % chip width 1/B, osf samples per chip
else
    g.N_T = round(p.duty * g.N_PRI);
end
g.T_s  = g.N_T * g.dt_s;
g.duty = g.N_T / g.N_PRI;
g.N    = round(p.cpi_s * g.prf_hz);
g.cpi_s = g.N * g.pri_s;
if g.N_T < 2,       error(id, 'The pulse is shorter than 2 samples: raise the duty cycle, B or osf'); end
if g.T_s < 1e-6,    error(id, 'Pulse width %.3g us is below 1 us', g.T_s*1e6); end
if g.T_s > 2e-3,    error(id, 'Pulse width %.3g ms is above 2 ms: raise the PRF or lower the duty', g.T_s*1e3); end
if g.duty > 0.5,    error(id, 'The pulse fills %.0f%% of the PRI (at most 50%%)', 100*g.duty); end
if g.N < 2,         error(id, 'The CPI holds %d pulse(s); lengthen the CPI or raise the PRF', g.N); end
if g.N > 8192,      error(id, 'The CPI holds %d pulses (at most 8192)', g.N); end
end
