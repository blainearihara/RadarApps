% docNumbers  Numbers quoted in the Array Pattern Explorer walkthrough -> out/docnumbers.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
fid = fopen(fullfile(root, 'out', 'docnumbers.txt'), 'w');
P = @(varargin) mk(varargin{:});
S = @(p) core.array.simulate(p);
d = core.array.defaultParams();
r = S(d); fprintf(fid, 'DEFAULT 8x8 cos1.5 broadside: D %.2f dBi, elem %.2f, HPBW %.2f/%.2f, SLL %.2f/%.2f, FNBW %.2f, Dap %.2f, N*elem %.2f\n', ...
    r.peak.D_dbi, r.m.Delem_dbi, r.m.hpbwAz, r.m.hpbwEl, r.m.sllAz, r.m.sllEl, r.m.fnbwAz, r.m.Dap_dbi, 10*log10(64)+r.m.Delem_dbi);
r = S(P('element','Isotropic','backBaffle',true)); fprintf(fid, 'iso baffled 8x8: D %.2f elem %.2f\n', r.peak.D_dbi, r.m.Delem_dbi);
r = S(P('element','Isotropic','backBaffle',false)); fprintf(fid, 'iso unbaffled 8x8: D %.2f elem %.2f\n', r.peak.D_dbi, r.m.Delem_dbi);
for a = [0 15 30 45 60 75]
    r = S(P('steerAz_deg', a)); fprintf(fid, 'scan %2d: peak %.2f at %.2f, Dsteer %.2f, scanloss %.2f, cos-only %.2f, HPBW az %.2f\n', ...
        a, r.peak.D_dbi, r.peak.az, r.m.Dsteer_dbi, r.m.scanLoss_db, -10*log10(cosd(a)), r.m.hpbwAz);
end
for a = [30 60]
    r = S(P('steerAz_deg', a, 'element','Isotropic','backBaffle',true)); fprintf(fid, 'iso baffled scan %2d: scanloss %.2f peak az %.2f HPBW %.2f\n', a, r.m.scanLoss_db, r.peak.az, r.m.hpbwAz);
end
for dl = [0.5 0.6 0.7 0.8 1.0]
    r = S(P('dy_lam', dl, 'dz_lam', dl)); fprintf(fid, 'spacing %.1f: GLfree %.1f deg, D %.2f\n', dl, r.gl.maxScanFree_deg, r.peak.D_dbi);
end
for a = [10 20 30 45]
    r = S(P('dy_lam',1,'dz_lam',1,'steerAz_deg',a)); 
    if isempty(r.gl.rel_db), s='none'; else, [m,i]=max(r.gl.rel_db); s=sprintf('%.1f dB at az %.1f', m, r.gl.az(i)); end
    fprintf(fid, '1 lambda steer %d: %d visible, strongest %s\n', a, nnz(r.gl.visible), s);
end
r = S(P('lattice','Triangular','nRows',12,'nCols',10,'dy_lam',0.65,'dz_lam',0.65*sqrt(3)/2,'steerAz_deg',35,'steerEl_deg',15));
fprintf(fid, 'triangular preset: GLfree %.1f, N %d, area/elem %.4f lam^2, D %.2f\n', r.gl.maxScanFree_deg, r.g.N, abs(det(r.g.A_m))/r.der.lambda_m^2, r.peak.D_dbi);
r = S(P('nRows',12,'nCols',10,'dy_lam',0.65,'dz_lam',0.65*sqrt(3)/2)); fprintf(fid, 'rect same spacing: GLfree %.1f\n', r.gl.maxScanFree_deg);
r = S(P('lattice','Triangular','dy_lam',2/sqrt(3)*0.5*1.0,'dz_lam',0.5)); fprintf(fid, 'tri dy .577 dz .5: GLfree %.1f\n', r.gl.maxScanFree_deg);
tapers = {'None','Taylor','Chebyshev','Hamming','Hann','Blackman'};
for k = 1:numel(tapers)
    r = S(P('shape','Linear','nCols',32,'element','Isotropic','backBaffle',true,'colTaper',tapers{k}));
    fprintf(fid, 'ULA32 %-9s SLL %.2f HPBW %.2f FNBW %.2f taperloss %.2f D %.2f\n', tapers{k}, r.m.sllAz, r.m.hpbwAz, r.m.fnbwAz, r.m.taperLoss_db, r.peak.D_dbi);
end
r = S(P('shape','Linear','nCols',32,'element','Isotropic','backBaffle',true,'colTaper','Taylor','colSll_db',40)); fprintf(fid, 'Taylor40: SLL %.2f HPBW %.2f loss %.2f\n', r.m.sllAz, r.m.hpbwAz, r.m.taperLoss_db);
for f = [1 1.05 1.1 1.2]
    r1 = S(P('shape','Linear','nCols',32,'element','Isotropic','backBaffle',true,'steerAz_deg',45,'f_hz',300e6*f));
    r2 = S(P('shape','Linear','nCols',32,'element','Isotropic','backBaffle',true,'steerAz_deg',45,'f_hz',300e6*f,'steerMode','True time delay'));
    fprintf(fid, 'squint f/fc %.2f: phase peak %.2f (pred %.2f) Dsteer %.2f ; TTD peak %.2f HPBW %.2f\n', f, r1.peak.az, asind(sind(45)/f), r1.m.Dsteer_dbi - r1.peak.D_dbi, r2.peak.az, r2.m.hpbwAz);
end
for b = [0 6 4 3 2]
    r = S(P('nRows',16,'nCols',16,'colTaper','Taylor','rowTaper','Taylor','colSll_db',40,'rowSll_db',40,'phaseBits',b,'steerAz_deg',23));
    fprintf(fid, 'bits %d: peak %.2f SLLaz %.2f SLLel %.2f\n', b, r.peak.D_dbi, r.m.sllAz, r.m.sllEl);
end
re = S(P('nRows',8,'nCols',16,'steerAz_deg',10)); rs = S(P('nRows',8,'nCols',16,'subCols',4,'subSteer','Subarray','steerAz_deg',10));
cut = rs.cut.az; [~,iq] = min(abs(cut.ang - asind(sind(10)-0.5))); w = iq+(-20:20);
fprintf(fid, 'subarray 1x4 steer10: element peak %.2f, sub peak %.2f at %.2f, qlobe %.2f dB at %.1f (pred %.1f), SLL %.2f vs %.2f\n', re.peak.D_dbi, rs.peak.D_dbi, rs.peak.az, max(cut.tot_db(w)), cut.ang(w(cut.tot_db(w)==max(cut.tot_db(w)))), asind(sind(10)-0.5), rs.m.sllAz, re.m.sllAz);
rng(3); f = sort(randperm(256, 26));
r0 = S(P('nRows',16,'nCols',16,'colTaper','Taylor','rowTaper','Taylor'));
r1 = S(P('nRows',16,'nCols',16,'colTaper','Taylor','rowTaper','Taylor','failed',f));
fprintf(fid, 'fail 10%% of 16x16 Taylor: D %.2f -> %.2f (20log10(230/256)=%.2f), SLL az %.2f -> %.2f, el %.2f -> %.2f\n', r0.peak.D_dbi, r1.peak.D_dbi, 20*log10(230/256), r0.m.sllAz, r1.m.sllAz, r0.m.sllEl, r1.m.sllEl);
[s, ~] = ArrayPatternExplorer.preset('GetParams radar (60-el linear)'); q = d; fn = fieldnames(s); for k=1:numel(fn), q.(fn{k}) = s.(fn{k}); end
for a = [0 60 75]
    q.steerAz_deg = a; r = S(q);
    fprintf(fid, 'GetParams steer %d: D %.2f HPBW %.2f SLL %.2f GLfree %.1f dy %.3f lam span %.2f m\n', a, r.peak.D_dbi, r.m.hpbwAz, r.m.sllAz, r.gl.maxScanFree_deg, q.dy_lam, r.g.span_m(1));
end
r = S(P('shape','Ring','ringN',24,'ringRadius_lam',2,'element','Isotropic','backBaffle',true)); fprintf(fid, 'ring: D %.2f SLL %.2f/%.2f HPBW %.2f\n', r.peak.D_dbi, r.m.sllAz, r.m.sllEl, r.m.hpbwAz);
r = S(P('shape','Circular aperture','nRows',16,'nCols',16)); r2 = S(P('nRows',16,'nCols',16)); fprintf(fid, 'circ16: N %d D %.2f SLL %.2f ; square: N %d D %.2f SLL %.2f\n', r.g.N, r.peak.D_dbi, r.m.sllAz, r2.g.N, r2.peak.D_dbi, r2.m.sllAz);
r = S(P('element','Sinc')); fprintf(fid, 'sinc 60/60 elem D %.2f\n', r.m.Delem_dbi);
fclose(fid);
function p = mk(varargin)
p = core.array.defaultParams();
for k = 1:2:numel(varargin), p.(varargin{k}) = varargin{k+1}; end
end
