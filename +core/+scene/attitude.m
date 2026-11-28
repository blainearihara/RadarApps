function [heading_deg, pitch_deg] = attitude(vel, fallbackHeading_deg)
%ATTITUDE  Ownship nose direction: it follows the velocity vector (roll 0).
%   [h, p] = core.scene.attitude(vel, fallbackHeading_deg), vel rows = times (ENU, m/s)
%     h = atan2(vE, vN) (compass, deg),  p = asin(vU/|v|)
%   A stationary ownship (|v| < 1 mm/s) keeps fallbackHeading_deg with zero pitch.
speed = vecnorm(vel, 2, 2);
heading_deg = atan2d(vel(:,1), vel(:,2));
pitch_deg   = asind(vel(:,3) ./ max(speed, eps));
still = speed < 1e-3;
heading_deg(still) = fallbackHeading_deg;
pitch_deg(still)   = 0;
end
