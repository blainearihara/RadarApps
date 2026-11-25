function E = elementPattern(p, U)
%ELEMENTPATTERN Element field response (real, >= 0, peak 1) in directions U.
%   E = core.array.elementPattern(p, U), U is M x 3 unit vectors.
%   Definitions follow the Phased Array System Toolbox, with the element
%   boresight along +x:
%     Isotropic  1 everywhere (0 for x < 0 when backBaffle is on)
%     Cosine     cos(az)^m * cos(el)^n            for |az| <= 90, else 0
%     Sinc       sinc_az(az) * sinc_el(el)         for |az| <= 90, else 0
%                sinc_x(a) = sin(K s)/(K s), s = sin(a)/sin(BW/2), K = 1.39157
%                (K makes the response 1/sqrt(2), i.e. -3 dB, at a = BW/2)
%   These are FIELD (voltage) responses; power is E.^2.
az = atan2(U(:,2), U(:,1));                  % radians, -pi..pi
el = asin(max(min(U(:,3), 1), -1));
front = abs(az) <= pi/2 + 1e-12;
switch p.element
    case 'Isotropic'
        E = ones(size(az));
        if p.backBaffle, E(~front) = 0; end
    case 'Cosine'
        E = zeros(size(az));
        E(front) = cos(az(front)).^p.cosPowAz .* cos(el(front)).^p.cosPowEl;
    case 'Sinc'
        E = zeros(size(az));
        E(front) = sincBw(az(front), p.sincBwAz_deg) .* sincBw(el(front), p.sincBwEl_deg);
end
E = abs(E);
end

function y = sincBw(a, bw_deg)
K = 1.39157;
x = K * sin(a) / sind(bw_deg/2);
y = ones(size(x));
nz = abs(x) > 1e-12;
y(nz) = sin(x(nz)) ./ x(nz);
end
