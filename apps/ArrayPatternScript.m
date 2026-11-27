%% ArrayPatternScript - the math under Array Pattern Explorer, step by step
% Bare-bones companion to ArrayPatternExplorer. Each section computes one idea into
% plainly named variables: set a breakpoint on any line (or run section by section)
% and inspect the data. Defaults match the app's textbook case: 8 x 8 elements, lambda/2
% spacing, 300 MHz, cosine^1.5 elements; here steered to 30 deg azimuth.
% Conventions (Phased Array System Toolbox): array in the y-z plane facing +x;
% azimuth from +x toward +y, elevation up from the x-y plane.
clear; close all;

%% 0. Parameters (change these, then re-run)
c      = 299792458;
fc     = 300e6;                % design frequency (phase shifters are set here)
f      = 300e6;                % operating frequency (f ~= fc shows squint)
nRows  = 8;  nCols = 8;        % elements along z (rows) and y (columns)
dy_lam = 0.5;  dz_lam = 0.5;   % spacing in design wavelengths
cosPow = [1.5 1.5];            % cosine element: E = cos(az)^m cos(el)^n (front half only)
taper  = 'none';               % 'none' or 'taylor' (30 dB, nbar 4, both directions)
steer  = [30 0];               % commanded [az el] (deg)
bits   = 0;                    % phase-shifter bits (0 = ideal)
failed = [];                   % indices of failed (switched-off) elements

%% 1. Wavelength and wavenumber
lam  = c / fc;                 % design wavelength
lamF = c / f;                  % operating wavelength
kc   = 2*pi / lam;             % design wavenumber (sets the phase-shifter phases)
k    = 2*pi / lamF;            % operating wavenumber (how the wave really propagates)

%% 2. Geometry: element positions r_n = [0, y, z], centred on the origin
[col, row] = meshgrid(1:nCols, 1:nRows);
col = col(:);  row = row(:);
y   = (col - (nCols+1)/2) * dy_lam * lam;
z   = (row - (nRows+1)/2) * dz_lam * lam;
r   = [zeros(size(y)) y z];                          % N x 3 (m)
N   = size(r, 1);

%% 3. Directions: unit vector u(az, el) and sine-space coordinates (v, w)
azel2u = @(az, el) [cosd(el).*cosd(az), cosd(el).*sind(az), sind(el)];
u0  = azel2u(steer(1), steer(2));                    % commanded direction
v0  = u0(2);  w0 = u0(3);                            % its point in sine space

%% 4. Amplitude taper a_n (separable: column weights x row weights)
switch taper
    case 'none',   aC = ones(nCols, 1);  aR = ones(nRows, 1);
    case 'taylor', aC = taylorwin(nCols, 4, -30);  aR = taylorwin(nRows, 4, -30);
end
a = aC(col) .* aR(row);  a = a / max(a);
taperEff  = abs(sum(a))^2 / (N * sum(a.^2));         % gain lost to the taper (1 = none)
taperLoss_db = abs(10*log10(taperEff));

%% 5. Steering weights: w_n = a_n e^{-j kc r_n . u0}  (phase shifters, set at fc)
phiS = mod(kc * (r * u0.'), 2*pi);                   % ideal phase of each element
if bits > 0
    q = 2*pi / 2^bits;  phiS = mod(round(phiS/q)*q, 2*pi);   % quantized phase shifters
end
wts = a .* exp(-1j * phiS);
wts(failed) = 0;                                     % failed elements contribute nothing

%% 6. The array factor in ONE direction, by hand: AF(u) = sum_n w_n e^{j k r_n . u}
uTest   = u0;
terms   = wts .* exp(1j * k * (r * uTest.'));        % one phasor per element
AF_test = sum(terms);                                % = sum(a) when steered here at f = fc

%% 7. Element pattern: cosine element, zero behind the array
elemE = @(az, el) (abs(az) <= 90) .* abs(cosd(az)).^cosPow(1) .* abs(cosd(el)).^cosPow(2);

%% 8. Pattern over the whole sphere (1 deg grid): AF, element, total = element x AF
azG = -179.5:1:179.5;  elG = -89.5:1:89.5;          % cell midpoints
[AZ, EL] = meshgrid(azG, elG);
U   = azel2u(AZ(:), EL(:));                          % all directions, M x 3
AF  = exp(1j * k * (U * r.')) * wts;                 % M x N phase matrix times the weights
E   = elemE(AZ(:), EL(:));
F   = E .* AF;                                       % pattern multiplication (dB: E_dB + AF_dB)

%% 9. Directivity: D(u) = 4 pi |F(u)|^2 / integral of |F|^2 over the sphere
dOmega = cosd(EL(:)) * deg2rad(1)^2;                 % solid angle of each 1 deg cell
Prad   = sum(abs(F).^2 .* dOmega);                   % total radiated "power"
D      = 4*pi * abs(F).^2 / Prad;
D_dbi  = reshape(10*log10(D + 1e-30), size(AZ));
[Dpk, iPk] = max(D);  pkAz = AZ(iPk);  pkEl = EL(iPk);
Dfun   = @(uu) 4*pi * abs(elemE(atan2d(uu(:,2), uu(:,1)), asind(uu(:,3))) .* ...
         (exp(1j*k*(uu*r.')) * wts)).^2 / Prad;      % directivity in any direction(s)
Dsteer_dbi = 10*log10(Dfun(u0));                     % at the commanded direction
Dap_dbi    = 10*log10(4*pi * N*dy_lam*dz_lam * cosd(steer(1))*cosd(steer(2)));  % aperture limit 4 pi A cos/lam^2

%% 10. A cut through the beam: half-power beamwidth and sidelobe level
azC   = -90:0.05:90;
Dc_db = 10*log10(Dfun(azel2u(azC(:), pkEl*ones(numel(azC), 1))) + 1e-30);
[pkc, ic] = max(Dc_db);
il = ic; while Dc_db(il-1) > pkc - 3, il = il - 1; end
ir = ic; while Dc_db(ir+1) > pkc - 3, ir = ir + 1; end
hpbw_deg = azC(ir) - azC(il);                        % ~ 0.886 lam/(L cos theta) rad
jl = il; while Dc_db(jl-1) < Dc_db(jl), jl = jl - 1; end   % walk out to the first nulls
jr = ir; while Dc_db(jr+1) < Dc_db(jr), jr = jr + 1; end
sll_db = pkc - max(Dc_db([1:jl-1, jr+1:end]));       % 13.3 dB uniform at broadside; scan + element skew it

%% 11. Scan loss: directivity at the commanded direction vs at broadside
w0b    = a;  w0b(failed) = 0;                        % broadside weights (no phase)
AFb    = exp(1j * k * (U * r.')) * w0b;
Pb     = sum(abs(E .* AFb).^2 .* dOmega);
Dbroad_dbi  = 10*log10(4*pi * abs(sum(w0b) * elemE(0, 0))^2 / Pb);
scanLoss_db = Dbroad_dbi - Dsteer_dbi;               % ~ -10log10(cos theta) up to ~45 deg

%% 12. Grating lobes in sine space: copies of the beam at (v0 + m lam/dy, w0 + n lam/dz)
[mm, nn] = meshgrid(-3:3, -3:3);
glV = v0 + mm(:) * lamF/(dy_lam*lam);
glW = w0 + nn(:) * lamF/(dz_lam*lam);
isMain  = mm(:) == 0 & nn(:) == 0;
visible = ~isMain & glV.^2 + glW.^2 <= 1;            % inside the unit circle = a real direction
nGratingLobes = nnz(visible);
scanFree_deg  = asind(min(1, max(0, lamF/(dy_lam*lam) - 1)));   % lobe-free scan limit (y)

%% 13. Beam squint: phase shifters set at fc point the beam at sin(theta) = (fc/f) sin(theta0)
fSq   = 1.1 * fc;  kSq = 2*pi*fSq/c;
azS   = -90:0.01:90;
uS    = azel2u(azS(:), zeros(numel(azS), 1));
AFsq  = abs(exp(1j * kSq * (uS * r.')) * wts);       % same weights, higher frequency
[~, iS] = max(AFsq);
squintPeak_deg   = azS(iS);
squintTheory_deg = asind(fc/fSq * sind(steer(1)));

%% 14. Phase quantization: rounding the phases to b bits costs ~ (pi^2/3) / 2^(2b)
% (At 30 deg and lambda/2 the ideal phases are multiples of pi/4, so 3 bits would be exact;
% use an "awkward" angle so the rounding errors spread out.)
b3   = 3;  q3 = 2*pi/2^b3;
phiI = mod(kc * (r * azel2u(17, 6).'), 2*pi);        % ideal phases for steering to [17 6]
phi3 = mod(round(phiI/q3)*q3, 2*pi);
err3 = angle(exp(1j*(phi3 - phiI)));                 % phase error per element (rad)
loss3_db     = 10*log10(abs(mean(exp(1j*err3)))^2);  % coherent loss at the beam peak
loss3_theory = 10*log10(1 - (pi^2/3) / 2^(2*b3));

%% 15. Failed elements: switching some off barely moves the peak but lifts sidelobes
wF = wts;  wF([1 10 28 37]) = 0;
AFf = exp(1j * k * (azel2u(azC(:), zeros(numel(azC),1)) * r.')) * wF;
cutF_db = 20*log10(abs(AFf) / max(abs(AFf)) + 1e-12);

%% 16. Check against the app's core
p = core.array.defaultParams();
p.fc_hz = fc;  p.f_hz = f;  p.nRows = nRows;  p.nCols = nCols;  p.dy_lam = dy_lam;  p.dz_lam = dz_lam;
p.cosPowAz = cosPow(1);  p.cosPowEl = cosPow(2);  p.steerAz_deg = steer(1);  p.steerEl_deg = steer(2);
p.phaseBits = bits;  p.failed = failed;
tapNames = struct('none', 'None', 'taylor', 'Taylor');
p.colTaper = tapNames.(taper);  p.rowTaper = p.colTaper;  p.colSll_db = 30;  p.rowSll_db = 30;  p.nbar = 4;
res = core.array.simulate(p);
appErr_db = Dsteer_dbi - res.m.Dsteer_dbi;            % different integration grids: ~0.01 dB

fprintf(['N = %d, lambda = %.3f m | AF at the commanded direction %.3f (= sum a = %.3f)\n' ...
    'peak %.2f dBi at [%.1f %.1f], at commanded %.2f dBi, aperture limit %.2f dBi, broadside %.2f dBi\n' ...
    'scan loss %.2f dB (cos rule %.2f) | HPBW %.2f deg, SLL %.1f dB | taper loss %.2f dB\n' ...
    'grating lobes visible %d, lobe-free scan %.1f deg | squint at f = 1.1 fc: %.2f deg (theory %.2f)\n' ...
    '3-bit loss %.3f dB (approx %.3f) | this script vs app core %.3f dB\n'], N, lam, abs(AF_test), sum(a), ...
    10*log10(Dpk), pkAz, pkEl, Dsteer_dbi, Dap_dbi, Dbroad_dbi, scanLoss_db, -10*log10(cosd(steer(1))), ...
    hpbw_deg, sll_db, taperLoss_db, nGratingLobes, scanFree_deg, squintPeak_deg, squintTheory_deg, ...
    loss3_db, loss3_theory, appErr_db);

%% 17. Minimal plots
figure('Name', 'ArrayPatternScript');
subplot(2,2,1);  scatter(y/lam, z/lam, 30, a, 'filled');  axis equal;  colorbar;
xlabel('y (\lambda)');  ylabel('z (\lambda)');  title('Geometry, coloured by taper a_n');
subplot(2,2,2);  imagesc(azG, elG, D_dbi, [max(D_dbi(:)) - 40, max(D_dbi(:))]);  axis xy;  colorbar;
xlabel('Azimuth (deg)');  ylabel('Elevation (deg)');  title('Directivity (dBi)');
subplot(2,2,3);  plot(azC, Dc_db);  hold on;  plot(azC, cutF_db + max(Dc_db), ':');
xlabel('Azimuth (deg)');  ylabel('dBi');  title('Azimuth cut (dotted: 4 elements failed)');
subplot(2,2,4);  th = linspace(0, 2*pi, 200);  plot(cos(th), sin(th), 'k');  hold on;  axis equal;
plot(v0, w0, 'b+', 'MarkerSize', 12);  plot(glV(~isMain), glW(~isMain), 'o', 'Color', [.6 .6 .6]);
plot(glV(visible), glW(visible), 'r^', 'MarkerFaceColor', 'r');  xlim([-2 2]);  ylim([-2 2]);
xlabel('v');  ylabel('w');  title('Sine space: beam (+), grating lobes (red = visible)');
