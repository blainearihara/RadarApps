classdef ArrayCoreTest < matlab.unittest.TestCase
    %ARRAYCORETEST Checks +core/+array against the Phased Array System Toolbox
    %and against closed-form results.

    methods (TestClassSetup)
        function paths(~)
            here = fileparts(mfilename('fullpath'));
            addpath(fullfile(here, '..'));
        end
    end

    methods (Test)
        function elementPatternsMatchToolbox(tc)
            % A1: element field responses equal the toolbox objects'.
            az = [-170 -90 -60 -20 0 15 45 89 90 120];
            el = [-80 -30 0 10 45 60 -10 0 5 20];
            U = core.array.azel2u(az, el);
            p = core.array.defaultParams();
            cases = {
                'Isotropic', phased.IsotropicAntennaElement('BackBaffled', false), struct('backBaffle', false)
                'Isotropic', phased.IsotropicAntennaElement('BackBaffled', true),  struct('backBaffle', true)
                'Cosine',    phased.CosineAntennaElement('CosinePower', [1.5 2.5]), struct('cosPowAz', 1.5, 'cosPowEl', 2.5)
                'Sinc',      phased.SincAntennaElement('Beamwidth', [40 70]),      struct('sincBwAz_deg', 40, 'sincBwEl_deg', 70)};
            for k = 1:size(cases, 1)
                q = p; q.element = cases{k,1};
                f = fieldnames(cases{k,3});
                for j = 1:numel(f), q.(f{j}) = cases{k,3}.(f{j}); end
                ours = core.array.elementPattern(q, U);
                tb = abs(cases{k,2}(300e6, [az; el]));
                tc.verifyEqual(ours, tb(:), 'AbsTol', 1e-9, sprintf('%s element', cases{k,1}));
            end
        end

        function directivityMatchesToolbox(tc)
            % A2: full 3D directivity equals pattern(...,'Type','directivity')
            % for several geometries, elements, tapers and steering angles.
            c = physconst('LightSpeed');
            cfgs = {
                struct('cosPowAz', 2, 'cosPowEl', 2, 'steerAz_deg', -30)
                struct('lattice', 'Triangular', 'nRows', 6, 'nCols', 7, 'dz_lam', 0.433, ...
                       'element', 'Sinc', 'sincBwAz_deg', 70, 'sincBwEl_deg', 50, ...
                       'colTaper', 'Taylor', 'rowTaper', 'Chebyshev', 'steerAz_deg', 20, 'steerEl_deg', 10)
                struct('shape', 'Linear', 'nCols', 16, 'element', 'Isotropic', 'colTaper', 'Hamming', 'steerAz_deg', 40)
                struct('shape', 'Ring', 'ringN', 12, 'ringRadius_lam', 1, 'element', 'Cosine', 'steerEl_deg', 25)
                struct('shape', 'Circular aperture', 'nRows', 9, 'nCols', 9, 'dy_lam', 0.6, 'dz_lam', 0.6, ...
                       'steerAz_deg', 35, 'steerEl_deg', -20, 'f_hz', 330e6)};
            for k = 1:numel(cfgs)
                p = core.array.defaultParams();
                f = fieldnames(cfgs{k});
                for j = 1:numel(f), p.(f{j}) = cfgs{k}.(f{j}); end
                r = core.array.simulate(p);
                switch p.element
                    case 'Isotropic', el = phased.IsotropicAntennaElement('BackBaffled', p.backBaffle);
                    case 'Cosine',    el = phased.CosineAntennaElement('CosinePower', [p.cosPowAz p.cosPowEl]);
                    case 'Sinc',      el = phased.SincAntennaElement('Beamwidth', [p.sincBwAz_deg p.sincBwEl_deg]);
                end
                arr = phased.ConformalArray('ElementPosition', r.g.pos_m.', ...
                    'ElementNormal', zeros(2, r.g.N), 'Element', el);
                D = pattern(arr, p.f_hz, r.az, r.el', 'Type', 'directivity', ...
                    'Weights', conj(r.w), 'PropagationSpeed', c);
                mask = D > max(D(:)) - 30;
                err = max(abs(r.D_dbi(mask) - D(mask)));
                tc.verifyLessThan(err, 0.05, sprintf('config %d: max error %.3f dB', k, err));
            end
        end

        function powerIntegralExactForIsotropic(tc)
            % A3: quadrature total power equals the closed form for unbaffled
            % isotropic elements: P = 4pi sum_mn w_m w_n* sinc(k|r_m - r_n|)
            p = core.array.defaultParams();
            p.element = 'Isotropic'; p.nRows = 5; p.nCols = 6; p.lattice = 'Triangular';
            p.dy_lam = 0.7; p.steerAz_deg = 25; p.steerEl_deg = -15; p.colTaper = 'Taylor';
            r = core.array.simulate(p);
            R = r.g.pos_m; w = r.w;
            dR = sqrt(sum((permute(R, [1 3 2]) - permute(R, [3 1 2])).^2, 3));
            kd = r.der.k * dR;
            S = ones(size(kd)); nz = kd > 0; S(nz) = sin(kd(nz)) ./ kd(nz);
            Pex = 4*pi * real(w' * S * w);
            tc.verifyEqual(r.P, Pex, 'RelTol', 2e-3);
        end

        function taylorTaperHitsDesignSidelobes(tc)
            % A4: 32-element ULA with a 30 dB Taylor taper: first sidelobes ~ -30 dB.
            p = core.array.defaultParams();
            p.shape = 'Linear'; p.nCols = 32; p.element = 'Isotropic'; p.backBaffle = true;
            p.colTaper = 'Taylor'; p.colSll_db = 30; p.nbar = 4;
            r = core.array.simulate(p);
            tc.verifyEqual(r.m.sllAz, 30, 'AbsTol', 0.6);
            u = core.array.simulate(setfield(p, 'colTaper', 'None')); %#ok<SFLD>
            tc.verifyEqual(u.m.sllAz, 13.26, 'AbsTol', 0.2);   % uniform: -13.26 dB
            tc.verifyGreaterThan(r.m.hpbwAz, u.m.hpbwAz);       % taper widens the beam
            tc.verifyEqual(u.m.taperLoss_db, 0, 'AbsTol', 1e-12);
            tc.verifyGreaterThan(r.m.taperLoss_db, 0.4);
        end

        function phaseShifterSquintTimeDelayDoesNot(tc)
            % A5: steer 30 deg at fc, operate at 1.1 fc.
            p = core.array.defaultParams();
            p.shape = 'Linear'; p.nCols = 32; p.element = 'Isotropic'; p.backBaffle = true;
            p.steerAz_deg = 30; p.f_hz = 1.1 * p.fc_hz;
            r = core.array.simulate(p);
            tc.verifyEqual(r.peak.az, asind(sind(30)/1.1), 'AbsTol', 0.05);
            p.steerMode = 'True time delay';
            r = core.array.simulate(p);
            tc.verifyEqual(r.peak.az, 30, 'AbsTol', 0.05);
        end

        function gratingLobeGeometry(tc)
            % A6: lobe positions, visibility and grating-lobe-free scan limit.
            p = core.array.defaultParams();
            p.shape = 'Linear'; p.nCols = 16; p.element = 'Isotropic'; p.backBaffle = true;
            p.dy_lam = 0.6;
            r = core.array.simulate(p);
            tc.verifyEqual(r.gl.maxScanFree_deg, asind(1/0.6 - 1), 'AbsTol', 1e-9);
            p.dy_lam = 0.8; p.steerAz_deg = 40;
            r = core.array.simulate(p);
            vg = sind(40) - 1/0.8;                     % predicted grating lobe
            [~, i] = min(abs(r.gl.pos(:,1) - vg));
            tc.verifyTrue(r.gl.visible(i));
            azg = asind(vg);
            [~, ia] = min(abs(r.m.azCut.ang - azg));
            tc.verifyGreaterThan(r.m.azCut.D_dbi(ia), r.peak.D_dbi - 3);  % a full-size lobe
            % 2-D rectangular lattice reciprocal check
            q = core.array.defaultParams(); q.dy_lam = 1; q.dz_lam = 0.5;
            r = core.array.simulate(q);
            tc.verifyTrue(any(r.gl.visible & all(abs(r.gl.pos - [1 0]) < 1e-9, 2)));
            tc.verifyEqual(r.gl.maxScanFree_deg, 0);
        end

        function hardwareEffects(tc)
            % A7: phase bits, failed elements, subarray steering.
            p = core.array.defaultParams();
            p.steerAz_deg = 33; p.phaseBits = 3;
            r = core.array.simulate(p);
            q = 2*pi/8;
            tc.verifyEqual(mod(r.winfo.phase_rad/q, 1), zeros(r.g.N,1), 'AbsTol', 1e-9);
            p.phaseBits = 0; p.failed = [1 10 64];
            r = core.array.simulate(p);
            tc.verifyEqual(nnz(r.w == 0), 3);
            tc.verifyEqual(r.m.nOn, 61);
            % subarray steering: 1x4 subarrays (2-lambda phase centres)
            % steered to 10 deg leave a quantization lobe at
            % sin(az) = sin(10) - lambda/(4 d) = sin(10) - 0.5
            p.failed = []; p.steerAz_deg = 10; p.nCols = 16; p.nRows = 4;
            e = core.array.simulate(p);
            p.subCols = 4; p.subSteer = 'Subarray';
            s = core.array.simulate(p);
            azq = asind(sind(10) - 0.5);
            [~, iq] = min(abs(s.m.azCut.ang - azq));
            win = iq + (-40:40);                       % +-2 deg around the prediction
            lobeSub = max(s.m.azCut.D_dbi(win)) - s.peak.D_dbi;
            lobeEl  = max(e.m.azCut.D_dbi(win)) - e.peak.D_dbi;
            tc.verifyGreaterThan(lobeSub, -15);        % a strong quantization lobe ...
            tc.verifyGreaterThan(lobeSub, lobeEl + 10);% ... absent with element steering
            tc.verifyLessThan(s.peak.D_dbi, e.peak.D_dbi);  % and the beam loses gain
            tc.verifyEqual(max(s.winfo.sub), 4*16/4);           % 4 rows x 4 column blocks
        end

        function steeringReusesCache(tc)
            % A8: a steering-only change keeps the expensive bases.
            p = core.array.defaultParams();
            r = core.array.simulate(p);
            p.steerAz_deg = 20; p.colTaper = 'Hann';
            r2 = core.array.simulate(p, r.cache);
            tc.verifyEqual(r2.cache.Bd, r.cache.Bd);
            tc.verifyEqual(r2.cache.Q, r.cache.Q);
            p.nCols = 9;
            r3 = core.array.simulate(p, r2.cache);
            tc.verifyEqual(r3.g.N, 72);
        end

        function badValuesRejected(tc)
            p = core.array.defaultParams(); p.nRows = 0;
            tc.verifyError(@() core.array.validateParams(p), 'arr:badParam');
            p = core.array.defaultParams(); p.element = 'Horn';
            tc.verifyError(@() core.array.validateParams(p), 'arr:badParam');
        end
    end
end
