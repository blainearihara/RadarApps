function c = phaseCode(type, len)
%PHASECODE  Unit-modulus phase-code chips (column).
%   c = core.phaseCode('Barker', N)  N in {2,3,4,5,7,11,13}: binary +/-1 chips whose aperiodic
%                                    autocorrelation sidelobes are at most 1 (PSLR = 1/N).
%   c = core.phaseCode('Frank', N)   N = M^2, M = 2..8: polyphase, chip n = i*M + k has phase
%                                    phi = 2*pi*i*k/M (i, k = 0..M-1). Its periodic (circular)
%                                    autocorrelation has zero sidelobes.
switch lower(type)
    case 'barker'
        B = {[1 -1], [1 1 -1], [1 1 -1 1], [1 1 1 -1 1], [1 1 1 -1 -1 1 -1], ...
             [1 1 1 -1 -1 -1 1 -1 -1 1 -1], [1 1 1 1 1 -1 -1 1 1 -1 1 -1 1]};
        L = [2 3 4 5 7 11 13];
        k = find(L == len, 1);
        if isempty(k), error('core:badParam', 'Barker length must be one of 2,3,4,5,7,11,13'); end
        c = complex(B{k}(:));
    case 'frank'
        M = round(sqrt(len));
        if M^2 ~= len || M < 2 || M > 8
            error('core:badParam', 'Frank length must be M^2 with M = 2..8');
        end
        n = (0:len-1).';
        i = floor(n / M);  k = mod(n, M);
        c = exp(1j * 2*pi * i .* k / M);
    otherwise
        error('core:badParam', 'Unknown phase code "%s"', type);
end
end
