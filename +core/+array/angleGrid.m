function [az, el, U] = angleGrid(step_deg)
%ANGLEGRID Full-sphere az/el display grid.
%   [az, el, U] = core.array.angleGrid(step) -> az = -180:step:180 (row),
%   el = (-90:step:90)' (column), U = unit vectors for meshgrid(az, el)
%   flattened column-major (Nel*Naz x 3), the same layout as the toolbox's
%   181 x 361 pattern surface at step = 1.
az = -180:step_deg:180;
el = (-90:step_deg:90)';
[A, E] = meshgrid(az, el);
U = core.array.azel2u(A(:), E(:));
end
