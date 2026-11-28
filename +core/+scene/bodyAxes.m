function [right, nose, up] = bodyAxes(heading_deg, pitch_deg)
%BODYAXES  Ownship body axes as ENU unit vectors (rows = times), roll = 0.
%   [right, nose, up] = core.scene.bodyAxes(heading_deg, pitch_deg)
%   Body frame of ref/ClassDefs/Platform (x = right wing, y = nose, z = up). Heading is the
%   compass angle from North, positive toward East; pitch is from the East-North plane.
%     nose  = [sin h cos p, cos h cos p, sin p]
%     right = [cos h, -sin h, 0]
%     up    = right x nose
h = heading_deg(:);  p = pitch_deg(:);
nose  = [sind(h).*cosd(p), cosd(h).*cosd(p), sind(p)];
right = [cosd(h), -sind(h), zeros(size(h))];
up    = cross(right, nose, 2);
end
