function p = defaultParams()
%DEFAULTPARAMS Default parameters for the Array Pattern Explorer (SI units).
%   Textbook defaults: 8x8 uniform rectangular array, lambda/2 spacing,
%   300 MHz, cosine elements, broadside.
%
%   Coordinate convention (matches the Phased Array System Toolbox with
%   ArrayNormal = 'x'): the array lies in the y-z plane and faces +x.
%   Azimuth is measured from +x toward +y in the x-y plane; elevation is
%   measured up from the x-y plane. Direction unit vector:
%       u = [cos(el)cos(az), cos(el)sin(az), sin(el)]
%   Columns run along y, rows along z.
s = core.array.paramSchema();
p = struct();
for k = 1:numel(s)
    p.(s(k).name) = s(k).default;
end
p.failed = [];          % indices of failed (switched-off) elements
end
