function u = azel2u(az_deg, el_deg)
%AZEL2U Unit direction vector(s) from azimuth/elevation (degrees).
%   u = [cos(el)cos(az), cos(el)sin(az), sin(el)]; rows for vector inputs.
az = az_deg(:); el = el_deg(:);
u = [cosd(el).*cosd(az), cosd(el).*sind(az), sind(el)];
end
