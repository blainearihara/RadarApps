function tg = makeTargets(delay_s, amp_db, phase_deg, fd_hz)
%MAKETARGETS  Build a target struct array (one element per echo).
%   tg = core.makeTargets(delay_s, amp_db, phase_deg, fd_hz)
%   delay_s   round-trip delay t_k (s); R_k = c*t_k/2. Delays >= PRI wrap (range ambiguity).
%   amp_db    relative amplitude 20*log10(a_k) (dB)
%   phase_deg phase phi_k (deg)
%   fd_hz     per-target Doppler (Hz), added to the global p.fd_hz
%   Scalars expand to the length of delay_s. Empty delay_s gives an empty array.
n = numel(delay_s);
if n == 0
    tg = struct('delay_s', {}, 'amp_db', {}, 'phase_deg', {}, 'fd_hz', {});
    return
end
tg = struct('delay_s', num2cell(delay_s(:).'), 'amp_db', num2cell(ex(amp_db, n)), ...
            'phase_deg', num2cell(ex(phase_deg, n)), 'fd_hz', num2cell(ex(fd_hz, n)));
end

function v = ex(v, n)
if isscalar(v), v = repmat(v, 1, n); else, v = v(:).'; end
end
