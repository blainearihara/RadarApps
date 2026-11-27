classdef FFTExplorer < ui.TeachingAppBase
    %FFTEXPLORER Interactive primer on the discrete Fourier transform and the FFT.
    %
    %   app = FFTExplorer();                 % open the window
    %   app = FFTExplorer('Visible','off');  % headless (tests, scripts)
    %
    %   Step by step
    %     1. Signal     tones (Tones tab, Add tone), real or complex, DC, noise
    %     2. Sampling   duration T, sample rate fs and sample interval dt = 1/fs
    %                   (linked: change one and the other follows); N = T fs samples.
    %                   Top plot: the continuous signal and/or its discrete samples.
    %     3. Transform  DFT (filter bank): M correlators at f_m = f_min + m df_bank,
    %                   with spacing and count linked (M = span/spacing + 1); or FFT:
    %                   the fast algorithm for the one bank with spacing fs/N over fs.
    %                   Bottom plot: each filter's (or FFT bin's) output, the DTFT
    %                   behind it, and in DFT mode the FFT bins for comparison.
    %   Layout
    %     left     Controls (sections 1-3, then display options)
    %     top      Time domain: continuous signal, samples, window, windowed samples;
    %              optionally the periodic extension the DFT assumes
    %     middle   tabs: DFT / FFT spectrum | Magnitude & phase | Bin explorer (one
    %              filter as a correlation and a phasor sum) | Window | How the FFT works
    %     row      filter m (DFT) or bin k (FFT) slider, Peak, Reset zoom
    %     bottom   tabs: Tones (table + one frequency slider per tone) | Readout
    %
    %   Public API (besides setParam / setParams / snapshot / close):
    %     app.applyPreset(name)    see FFTExplorer.presetNames
    %     app.showTab(name)        'spectrum' | 'magphase' | 'bin' | 'window' | 'fft' |
    %                              'tones' | 'readout'
    %     app.setBin(k)            filter m (DFT mode) or bin k (FFT mode) in the explorer
    %     app.peakBin()            move it to the largest output
    %     app.matchFftGrid()       DFT bank spacing fs/N over the full band (= the FFT's bins)
    %     app.setTone(i, f_hz)     move tone i (adds tones up to i if needed)
    %     r = app.result()         last core.fft.simulate result

    properties (SetAccess = private)
        C = struct()            % controls
        H = struct()            % plot handles
        D = struct()            % natural axis limits (for keeping the user's zoom)
        LegKey = struct()       % legend contents, to skip needless rebuilds
        Stale = struct('spectrum', true, 'magphase', true, 'bin', true, 'window', true, 'fft', true, 'readout', true)
        DragTone = 0            % tone slider being dragged (0 = none)
    end

    properties (Constant, Access = private)
        colSig   = [0.00 0.45 0.74]
        colIm    = [0.80 0.20 0.55]
        colWin   = [0.85 0.33 0.10]
        colCont  = [0.70 0.70 0.70]
        colDtft  = [0.62 0.62 0.62]
        colTrue  = [0.80 0.00 0.00]
        colSel   = [0.10 0.60 0.20]
        colPer   = [0.55 0.70 0.90]
        colRec   = [1.00 0.93 0.70]
    end

    methods
        function app = FFTExplorer(varargin)
            ip = inputParser;
            ip.addParameter('Visible', 'on');
            ip.parse(varargin{:});
            if isempty(which('core.fft.simulate'))
                run(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'setupPaths.m'));
            end
            app.Headless = strcmpi(ip.Results.Visible, 'off');
            app.P = core.fft.defaultParams();
            app.buildUI(ip.Results.Visible);
            app.applyParams(app.P, {'*'});
            app.C.preset.Value = FFTExplorer.presetNames{1};
        end

        function applyPreset(app, name)
            [s, ok] = FFTExplorer.preset(name);
            if ~ok, error('fft:badPreset', 'Unknown preset "%s"', name); end
            p = core.fft.defaultParams();
            f = fieldnames(s);
            for k = 1:numel(f), p.(f{k}) = s.(f{k}); end
            app.applyParams(p, {'*'});
            app.C.preset.Value = name;
        end

        function showTab(app, name)
            C = app.C;
            switch name
                case 'spectrum', C.tabs.SelectedTab = C.tabSpec;
                case 'magphase', C.tabs.SelectedTab = C.tabMP;
                case 'bin',      C.tabs.SelectedTab = C.tabBin;
                case 'window',   C.tabs.SelectedTab = C.tabWin;
                case 'fft',      C.tabs.SelectedTab = C.tabFft;
                case 'tones',    C.tabsB.SelectedTab = C.tabTones;
                case 'readout',  C.tabsB.SelectedTab = C.tabRead;
            end
            app.refreshVisible();
        end

        function setBin(app, k)
            if app.isBank(), app.setParam('mSel', k); else, app.setParam('kSel', k); end
        end

        function peakBin(app)
            s = app.Cache.sim;
            if app.isBank()
                [~, i] = max(abs(s.bank.Y));
                app.setParam('mSel', i - 1);
            else
                X = s.X;
                if ~s.p.complexSig, X(floor(s.der.NFFT/2) + 2:end) = 0; end   % positive half for real signals
                [~, i] = max(abs(X));
                app.setParam('kSel', i - 1);
            end
        end

        function matchFftGrid(app)
            % Bank spacing fs/N over the full band: the bank then computes exactly the FFT's bins.
            p = app.P;  df = p.fs_hz / p.N;
            [lo, hi] = FFTExplorer.fullBand(p.fs_hz, df, p.complexSig);
            app.setParams(struct('bankMin_hz', lo, 'bankMax_hz', hi, 'bankStep_hz', df));
            app.C.preset.Value = '(custom)';
        end

        function setTone(app, i, f_hz)
            tn = app.P.tones;
            while numel(tn) < i, tn(end+1) = core.fft.makeTones(0, 1, 0); end %#ok<AGROW>
            tn(i).freq_hz = f_hz;
            app.setParam('tones', tn);
        end

        function r = result(app)
            r = app.Cache.sim;
        end
    end

    methods (Static)
        function names = presetNames()
            names = {'Tone on a bin (bin 8)', 'DFT bank on the FFT grid', 'Finer bank = zero padding', ...
                'Coarse bank: filters miss the tone', 'Zoom: narrow band, fine spacing', ...
                'Tone between bins: leakage', 'Leakage tamed by a Hann window', 'Two close tones: resolution', ...
                'Strong + weak tone: dynamic range', 'FFT zero padding: finer grid, same resolution', ...
                'Aliasing: 700 Hz sampled at 1 kHz', 'Square wave: odd harmonics', ...
                'Complex exponentials: no mirror image', 'Real tone: mirror image at -f', ...
                'Weak tone in noise: processing gain', 'Phase of a tone (60 deg)', 'DC offset: bin 0'};
        end

        function [s, ok] = preset(name)
            % Every preset starts from core.fft.defaultParams: fs = 1 kHz, T = 64 ms, so
            % N = 64, a bin is fs/N = 15.625 Hz and bin 8 is 125 Hz. The default DFT bank
            % sits on the FFT grid: 0 ... 500 Hz in steps of 15.625 Hz (33 filters).
            ok = true;
            bin = 1000/64;
            T = @(f, a, ph) core.fft.makeTones(f, a, ph);
            switch name
                case 'Tone on a bin (bin 8)'
                    s = struct();
                case 'DFT bank on the FFT grid'
                    s = struct('tones', T(8.5*bin, 1, 0), 'magDb', true, 'bankMin_hz', 0, ...
                        'bankMax_hz', 1000 - bin, 'showFftBins', true);
                case 'Finer bank = zero padding'
                    s = struct('tones', T(8.5*bin, 1, 0), 'bankStep_hz', bin/4, 'showFftBins', true);
                case 'Coarse bank: filters miss the tone'
                    s = struct('tones', T(9*bin, 1, 0), 'bankStep_hz', 2*bin, 'showBankResp', true, ...
                        'showFftBins', false);
                case 'Zoom: narrow band, fine spacing'
                    s = struct('tones', T(8.5*bin, 1, 0), 'bankMin_hz', 80, 'bankMax_hz', 180, ...
                        'bankStep_hz', 0.5, 'magDb', true, 'showFftBins', true);
                case 'Tone between bins: leakage'
                    s = struct('tones', T(8.5*bin, 1, 0), 'magDb', true);
                case 'Leakage tamed by a Hann window'
                    s = struct('tones', T(8.5*bin, 1, 0), 'magDb', true, 'window', 'Hann');
                case 'Two close tones: resolution'
                    s = struct('tones', T([8 9.5]*bin, [1 1], [0 0]));
                case 'Strong + weak tone: dynamic range'
                    s = struct('tones', T([8.5 20.5]*bin, [1 1e-3], [0 0]), 'magDb', true, 'floor_db', 140);
                case 'FFT zero padding: finer grid, same resolution'
                    s = struct('method', 'FFT', 'tones', T(8.5*bin, 1, 0), 'padFactor', 8);
                case 'Aliasing: 700 Hz sampled at 1 kHz'
                    % T = 40 ms: N = 40, bins of 25 Hz, so the 300 Hz alias is bin 12 exactly.
                    % The bank runs to fs: it sees the 300 Hz alias and its image at 700 Hz.
                    s = struct('tones', T(700, 1, 0), 'T_s', 0.040, 'bankMax_hz', 1000, 'bankStep_hz', 25);
                case 'Square wave: odd harmonics'
                    % square wave = (4/pi) sum sin(2 pi n f0 t)/n, n odd; sin = cos(. - 90 deg)
                    h = 1:2:13;
                    s = struct('tones', T(2*bin*h, 4./(pi*h), -90*ones(size(h))));
                case 'Complex exponentials: no mirror image'
                    s = struct('complexSig', true, 'tones', T([125 -250], [1 0.5], [0 0]), 'bankMin_hz', -500);
                case 'Real tone: mirror image at -f'
                    s = struct('sides', 'Two-sided (centred)', 'bankMin_hz', -500);
                case 'Weak tone in noise: processing gain'
                    s = struct('T_s', 1.024, 'bankStep_hz', 1000/1024, 'tones', T(125, 0.1, 0), 'noiseOn', true, ...
                        'snr_db', 10, 'window', 'Hann', 'specView', 'Power spectrum', 'kSel', 128, 'mSel', 128);
                case 'Phase of a tone (60 deg)'
                    s = struct('tones', T(125, 1, 60), 'specView', 'Phase');
                case 'DC offset: bin 0'
                    s = struct('dc', 0.5);
                otherwise
                    s = struct(); ok = false;
            end
        end
    end

    % =====================================================================================
    methods (Access = protected)
        function applyParams(app, newP, changed) %#ok<INUSD>
            try
                sim = core.fft.simulate(newP);
            catch ME
                if isfield(app.Cache, 'sim'), app.syncControls(); end
                app.reportError(ME);
                return
            end
            app.P = sim.p;
            app.Cache.sim = sim;
            app.redraw();
            app.syncControls();
        end

        function updateLag(~)
        end

        function lag = clampLag(~, lag)
        end
    end

    % =====================================================================================
    methods (Access = private)
        % ------------------------------------------------------------------ drawing
        function redraw(app)
            app.drawTime();
            f = fieldnames(app.Stale);
            for k = 1:numel(f), app.Stale.(f{k}) = true; end
            app.refreshVisible();
        end

        function refreshVisible(app)
            C = app.C;
            sel = C.tabs.SelectedTab;
            if app.Stale.spectrum && sel == C.tabSpec, app.drawSpectrum(); app.Stale.spectrum = false; end
            if app.Stale.magphase && sel == C.tabMP,   app.drawMagPhase(); app.Stale.magphase = false; end
            if app.Stale.bin      && sel == C.tabBin,  app.drawBin();      app.Stale.bin = false;      end
            if app.Stale.window   && sel == C.tabWin,  app.drawWindow();   app.Stale.window = false;   end
            if app.Stale.fft      && sel == C.tabFft,  app.drawFft();      app.Stale.fft = false;      end
            if app.Stale.readout && app.DragTone == 0, app.drawReadout(); app.Stale.readout = false; end
            app.drawBinRow();
        end

        function [sc, lab] = timeScale(app)
            % Time axis: seconds-based when the frequency axis is in Hz, samples otherwise.
            s = app.Cache.sim;
            if ~strcmp(app.P.freqAxis, 'Hz')
                sc = s.p.fs_hz;  lab = 'Sample index n';  return
            end
            T = s.der.T;
            if T < 2e-3,     sc = 1e6; lab = 'Time t (\mus)';
            elseif T < 2,    sc = 1e3; lab = 'Time t (ms)';
            else,            sc = 1;   lab = 'Time t (s)';
            end
        end

        function drawTime(app)
            s = app.Cache.sim;  p = s.p;  H = app.H;  N = s.der.N;  T = s.der.T;
            [sc, xlab] = app.timeScale();
            xs = s.t * sc;
            onoff = @(b) matlab.lang.OnOffSwitchState(b);
            isRect = strcmp(p.window, 'Rectangular');
            showW = p.showWindow && ~isRect;
            % continuous signal
            FFTExplorer.sset(H.tCont, 'XData', s.cont.t * sc, 'YData', real(s.cont.x), 'Visible', onoff(p.showCont));
            FFTExplorer.sset(H.tContIm, 'XData', s.cont.t * sc, 'YData', imag(s.cont.x), ...
                'Visible', onoff(p.showCont && p.complexSig));
            % samples: stems + markers (stems only while they stay readable)
            stems = N <= 256;
            smp = p.showSamples;
            [X, Y] = FFTExplorer.stemXY(xs, real(s.x), 0, stems);
            FFTExplorer.sset(H.tStem, 'XData', X, 'YData', Y, 'Visible', onoff(smp));
            FFTExplorer.sset(H.tDot, 'XData', xs, 'YData', real(s.x), 'Marker', FFTExplorer.mark(N), 'Visible', onoff(smp));
            [X, Y] = FFTExplorer.stemXY(xs, imag(s.x), 0, stems);
            FFTExplorer.sset(H.tStemIm, 'XData', X, 'YData', Y, 'Visible', onoff(smp && p.complexSig));
            FFTExplorer.sset(H.tDotIm, 'XData', xs, 'YData', imag(s.x), 'Visible', onoff(smp && p.complexSig), ...
                'Marker', FFTExplorer.mark(N));
            % window and windowed samples
            A = max([abs(s.x); 1e-12]);
            FFTExplorer.sset(H.tWin, 'XData', [xs; NaN; xs], 'YData', [A*s.w; NaN; -A*s.w], 'Visible', onoff(showW));
            FFTExplorer.sset(H.tXw, 'XData', xs, 'YData', real(s.xw), 'Visible', onoff(showW && smp), 'Marker', FFTExplorer.mark(N));
            % periodic extension of what the FFT sees (windowed record), and the record
            per = p.showPeriodic;
            xp = [xs - T*sc; NaN; xs + T*sc];
            yp = [real(s.xw); NaN; real(s.xw)];
            FFTExplorer.sset(H.tPer, 'XData', xp, 'YData', yp, 'Visible', onoff(per));
            yTop = 1.2 * max([abs(s.x); abs(s.cont.x(:)); 1e-12]);
            [V, F] = ui.TeachingAppBase.rectPatch(-0.5/p.fs_hz*sc, (N - 0.5)/p.fs_hz*sc, -yTop, yTop);
            FFTExplorer.sset(H.tRec, 'Faces', F, 'Vertices', V, 'Visible', onoff(per));
            % limits
            if per, xl = [-0.5*T, 1.5*T] * sc; else, xl = [-0.5/p.fs_hz, T - 0.5/p.fs_hz] * sc; end
            app.keepOrSetLimits(H.axT, 'T', xl, [-yTop yTop]);
            H.axT.XLabel.String = xlab;
            H.axT.Title.String = sprintf(['Time domain: duration T = %s sampled at f_s = %s  ' ...
                '(\\Deltat = 1/f_s = %s)  \\rightarrow  N = T f_s = %d samples'], FFTExplorer.sec(T), ...
                FFTExplorer.hz(p.fs_hz), FFTExplorer.sec(1/p.fs_hz), N);
            if p.complexSig, sigName = 'Re x[n]'; else, sigName = 'samples x[n]'; end
            H.tDot.DisplayName = sigName;
            lh = [];
            if p.showCont, lh = [lh H.tCont]; end
            if smp, lh = [lh H.tDot]; end
            if smp && p.complexSig, lh = [lh H.tDotIm]; end
            if showW, lh = [lh H.tWin]; end
            if showW && smp, lh = [lh H.tXw]; end
            if per, lh = [lh H.tRec H.tPer]; end
            if isempty(lh), lh = H.tCont; end
            app.setLegend(H.axT, lh, 'T');
        end

        function drawSpectrum(app)
            s = app.Cache.sim;  p = s.p;  H = app.H;  d = s.der;
            v = core.fft.spectrumView(s);
            app.drawSpecAxes(H.axS, H.s, v, s, true);
            hz = @FFTExplorer.hz;
            if app.isBank()
                H.axS.Title.String = {sprintf('%s: DFT as a bank of M = %d filters, f_m = %s ... %s every %s', ...
                    v.title, d.M, hz(p.bankMin_hz), hz(d.bankF(end)), hz(p.bankStep_hz)), ...
                    sprintf(['Y(f_m) = \\Sigma_n x[n]w[n] e^{-j2\\pi f_m n/f_s}: a stem per filter, tall where a filter ' ...
                    'matches a tone   (record bins f_s/N = %s, %s window)'], hz(d.df), lower(p.window))};
            else
                H.axS.Title.String = {[v.title ': FFT'], sprintf(['N = %d, N_{FFT} = %d: bins every f_s/N_{FFT} = %s ' ...
                    '(resolution f_s/N = %s), %s window'], d.N, d.NFFT, hz(d.dfDisp), hz(d.df), lower(p.window))};
                if d.sidesForced
                    H.axS.Title.String{2} = [H.axS.Title.String{2} '   (complex signal: two-sided)'];
                end
            end
        end

        function drawMagPhase(app)
            s = app.Cache.sim;  H = app.H;
            s2 = s;  s2.p.magDb = true;
            v1 = core.fft.spectrumView(s2, 'Magnitude');
            v2 = core.fft.spectrumView(s, 'Phase');
            app.drawSpecAxes(H.axM1, H.m1, v1, s, true);
            app.drawSpecAxes(H.axM2, H.m2, v2, s, true);
            H.axM1.Title.String = 'Magnitude |X[k]| (dB)';
            H.axM2.Title.String = sprintf('Phase \\angleX[k] (bins more than %g dB below the peak hidden)', s.p.phaseMask_db);
            H.axM1.XLabel.String = '';
        end

        function drawSpecAxes(app, ax, h, v, s, withSel)
            % One spectrum plot: DTFT line, bank outputs / FFT bins as stems, the FFT bins
            % for comparison (bank mode), filter responses, true tone frequencies, the
            % selected filter / bin and the Nyquist markers.
            p = s.p;  onoff = @(b) matlab.lang.OnOffSwitchState(b);
            bank = strcmp(v.mode, 'bank');
            base = 0;
            if v.isDb, base = v.ylim(1); end
            nb = numel(v.xb);
            stems = nb <= 256;                        % beyond that, stems merge into a solid wall
            FFTExplorer.sset(h.dtft, 'XData', v.xd, 'YData', v.yd, 'Visible', onoff(p.showDtft));
            [X, Y] = FFTExplorer.stemXY(v.xb, v.yb, base, stems);
            FFTExplorer.sset(h.stem, 'XData', X, 'YData', Y);
            if nb > 8192, mk = 'none'; ls = '-'; else, mk = FFTExplorer.mark(nb); ls = 'none'; end
            FFTExplorer.sset(h.dot, 'XData', v.xb, 'YData', v.yb, 'Marker', mk, 'LineStyle', ls);
            two = ~isempty(v.yb2);
            if two
                [X, Y] = FFTExplorer.stemXY(v.xb, v.yb2, 0, stems);
                FFTExplorer.sset(h.stem2, 'XData', X, 'YData', Y, 'Visible', 'on');
                FFTExplorer.sset(h.dot2, 'XData', v.xb, 'YData', v.yb2, 'Visible', 'on', 'Marker', mk, 'LineStyle', ls);
                FFTExplorer.sset(h.dtft2, 'XData', v.xd, 'YData', v.yd2, 'Visible', onoff(p.showDtft));
            else
                FFTExplorer.sset(h.stem2, 'Visible', 'off');  FFTExplorer.sset(h.dot2, 'Visible', 'off');
                FFTExplorer.sset(h.dtft2, 'Visible', 'off');
            end
            if bank, nm = 'DFT bank outputs Y(f_m)'; else, nm = 'FFT bins X[k]'; end
            if two, nm = ['Re ' nm]; end
            h.dot.DisplayName = nm;
            % FFT bins for comparison (bank mode)
            showF = bank && p.showFftBins && ~isempty(v.xf);
            FFTExplorer.sset(h.fft, 'XData', v.xf, 'YData', v.yf, 'Visible', onoff(showF));
            % each filter's response (bank mode, magnitude / power views)
            [xr, yr] = app.bankResponses(s, v);
            FFTExplorer.sset(h.resp, 'XData', xr, 'YData', yr, 'Visible', onoff(~isempty(xr)));
            % true tone frequencies (incl. aliases / images inside the range)
            xt = app.trueX(s);
            [X, Y] = FFTExplorer.vlines(xt, v.ylim);
            FFTExplorer.sset(h.tru, 'XData', X, 'YData', Y, 'Visible', onoff(p.showTrue && ~isempty(xt)));
            % selected filter / bin (bin explorer)
            if bank, xs = FFTExplorer.fmap(s, s.bank.f(p.mSel + 1)); else, xs = FFTExplorer.binX(s, p.kSel); end
            [X, Y] = FFTExplorer.vlines(xs, v.ylim);
            FFTExplorer.sset(h.sel, 'XData', X, 'YData', Y, 'Visible', onoff(withSel && ~isempty(xs)));
            if bank, h.sel.DisplayName = 'filter m (explorer)'; else, h.sel.DisplayName = 'bin k (explorer)'; end
            % Nyquist frequencies: fs/2 (+ q fs inside a DFT bank's range)
            fsN = p.fs_hz;
            if bank
                q = ceil((p.bankMin_hz - fsN/2) / fsN) : floor((p.bankMax_hz - fsN/2) / fsN);
                fn = fsN/2 + fsN * q;
            elseif strcmp(p.sides, 'Two-sided (centred)')
                fn = [-fsN/2, fsN/2];
            else
                fn = fsN/2;
            end
            [X, Y] = FFTExplorer.vlines(FFTExplorer.fmap(s, fn), v.ylim);
            FFTExplorer.sset(h.nyq, 'XData', X, 'YData', Y);
            % limits and labels
            xl = v.xlim;  pad = 0.01 * diff(xl);
            app.keepOrSetLimits(ax, ax.Tag, xl + [-pad pad], v.ylim);
            ax.XLabel.String = v.xlab;  ax.YLabel.String = v.ylab;
            lh = h.dot;
            if two, lh = [lh h.dot2]; end
            if showF, lh = [lh h.fft]; end
            if ~isempty(xr), lh = [lh h.resp]; end
            if p.showDtft, lh = [lh h.dtft]; end
            if p.showTrue && ~isempty(xt), lh = [lh h.tru]; end
            if withSel && ~isempty(xs), lh = [lh h.sel]; end
            if ~isempty(fn), lh = [lh h.nyq]; end
            app.setLegend(ax, lh, ax.Tag);
        end

        function [xr, yr] = bankResponses(app, s, v)
            % Each bank filter's response to a unit-amplitude tone, over +-3.5 record bins
            % around its centre: the shape of the window's spectrum, shifted to f_m.
            xr = [];  yr = [];
            p = s.p;
            if ~(app.isBank() && p.showBankResp && s.der.M <= 256), return, end
            if ~any(strcmp(v.view, {'Magnitude', 'Power spectrum'})), return, end
            u = s.win.u;  Wdb = s.win.Wdb;
            sel = abs(u) <= 3.5;
            u = u(sel);  Wdb = Wdb(sel);
            st = max(1, floor(numel(u) / 140));
            u = u(1:st:end);  Wdb = Wdb(1:st:end);
            if strcmp(p.ampScale, 'Raw |X[k]|'), pk = s.S1 * (1 - 0.5 * ~p.complexSig); else, pk = 1; end
            if v.isDb
                if strcmp(v.view, 'Power spectrum') && ~strcmp(p.ampScale, 'Raw |X[k]|')
                    y = 10*log10(0.5 + 0.5*p.complexSig) + Wdb;     % a unit tone reads 1/2 (real) in power
                else
                    y = 20*log10(pk) + Wdb;
                end
            else
                y = pk * 10.^(Wdb/20);
            end
            f = s.bank.f(:).';  M = numel(f);  L = numel(u);
            xr = reshape([FFTExplorer.fmap(s, f + u * s.der.df); nan(1, M)], [], 1);
            yr = reshape([repmat(y, 1, M); nan(1, M)], [], 1);
            if L == 0, xr = []; yr = []; end
        end

        function xt = trueX(app, s)
            % Plot positions of every true tone frequency the plot can show: in FFT mode the
            % aliased frequency (and a real tone's -f image in two-sided views); in DFT mode
            % every alias and image f + q fs inside the bank's range.
            p = s.p;  fs = p.fs_hz;  xt = [];
            for k = 1:numel(p.tones)
                if ~p.tones(k).on, continue, end
                fa = s.tones(k).alias_hz;
                if app.isBank()
                    q = floor(p.bankMin_hz/fs) - 1 : ceil(p.bankMax_hz/fs) + 1;
                    if p.complexSig, f = fa + fs*q; else, f = [fa + fs*q, -fa + fs*q]; end
                    f = f(f >= p.bankMin_hz - 1e-9*fs & f <= p.bankMax_hz + 1e-9*fs);
                else
                    switch p.sides
                        case 'One-sided',           f = fa;
                        case 'Two-sided (centred)'
                            if p.complexSig, f = fa; else, f = [fa -fa]; end
                        otherwise
                            if p.complexSig, f = mod(fa, fs); else, f = [fa fs - fa]; end
                    end
                end
                xt = [xt FFTExplorer.fmap(s, f)]; %#ok<AGROW>
            end
            xt = unique(xt);
        end

        function drawBin(app)
            s = app.Cache.sim;  p = s.p;  H = app.H;
            bank = app.isBank();
            if bank
                m = p.mSel;  fk = s.bank.f(m + 1);  L = s.der.N;  fcyc = fk / p.fs_hz;
            else
                k = p.kSel;  L = s.der.NFFT;  fcyc = k / L;  fk = k * s.der.dfDisp;
            end
            NFFT = L;
            b = core.fft.dftBin(s.xw, fcyc, L);
            n = b.n;
            stems = NFFT <= 512;
            A = max([abs(b.x); 1e-12]);
            [X, Y] = FFTExplorer.stemXY(n, real(b.x), 0, stems);
            FFTExplorer.sset(H.bStem, 'XData', X, 'YData', Y);
            FFTExplorer.sset(H.bDot, 'XData', n, 'YData', real(b.x), 'Marker', FFTExplorer.mark(NFFT));
            nf = linspace(0, NFFT - 1, min(20000, max(400, 16*NFFT))).';
            FFTExplorer.sset(H.bCos, 'XData', nf, 'YData', A * cos(2*pi*fcyc*nf));
            FFTExplorer.sset(H.bSin, 'XData', nf, 'YData', -A * sin(2*pi*fcyc*nf));
            % products Re{x[n] e^{-j2pi kn/N}} as bars: their sum is Re X[k]
            pr = real(b.terms);
            [V, F] = FFTExplorer.bars(n, pr, 0.8);
            FFTExplorer.sset(H.bProd, 'Faces', F, 'Vertices', V);
            if ~bank && N_pad(s), FFTExplorer.sset(H.bPad, 'Faces', [1 2 3 4], 'Vertices', ...
                    [s.der.N - 0.5, -1.25*A; NFFT - 0.5, -1.25*A; NFFT - 0.5, 1.25*A; s.der.N - 0.5, 1.25*A], 'Visible', 'on');
            else, FFTExplorer.sset(H.bPad, 'Visible', 'off'); end
            app.keepOrSetLimits(H.axB1, 'B1', [-0.5, NFFT - 0.5], [-1.25*A, 1.25*A]);
            if bank
                l1 = sprintf(['Filter m = %d of %d:  f_m = %s = %.3f cycles per record (f_m T), %.4g cycles/sample.  ' ...
                    'Multiply x[n]w[n] by e^{-j2\\pi f_m n/f_s} and add'], m, s.der.M, FFTExplorer.hz(fk), fk * s.der.T, fcyc);
                nm = sprintf('Y(f_{%d})', m);
            else
                l1 = sprintf(['FFT bin k = %d:  f_k = k f_s/N_{FFT} = %s, %.4g cycles/sample.  ' ...
                    'Multiply x[n]w[n] by e^{-j2\\pik n/N_{FFT}} and add'], k, FFTExplorer.hz(fk), fcyc);
                nm = sprintf('X[%d]', k);
            end
            H.axB1.Title.String = {l1, sprintf('%s = %.4g %+.4gj   (|.| = %.4g, \\angle = %.1f\\circ;  green bars sum to the real part, %.4g)', ...
                nm, real(b.X), imag(b.X), abs(b.X), angle(b.X)*180/pi, real(b.X))};
            % phasor walk
            cs = b.csum;
            FFTExplorer.sset(H.bWalk, 'XData', real(cs), 'YData', imag(cs), 'Marker', FFTExplorer.mark(NFFT, true));
            FFTExplorer.sset(H.bRes, 'XData', [0 real(b.X)], 'YData', [0 imag(b.X)]);
            FFTExplorer.sset(H.bTip, 'XData', real(b.X), 'YData', imag(b.X));
            r = max([abs(real(cs)); abs(imag(cs)); 1e-12]) * 1.15;
            H.axB2.XLim = [-r r];  H.axB2.YLim = [-r r];
            H.axB2.Title.String = {'Phasor sum: one arrow per sample', ...
                sprintf('in step: arrows line up (|X| = %.3g)', abs(b.X))};
            if abs(b.X) < 0.05 * sum(abs(b.terms)) + eps
                H.axB2.Title.String{2} = sprintf('out of step: arrows curl back (|X| = %.3g)', abs(b.X));
            end
        end

        function drawWindow(app)
            s = app.Cache.sim;  p = s.p;  H = app.H;  m = s.win;  N = s.der.N;
            n = (0:N-1).';
            [X, Y] = FFTExplorer.stemXY(n, s.w, 0, N <= 256);
            FFTExplorer.sset(H.wStem, 'XData', X, 'YData', Y);
            FFTExplorer.sset(H.wLine, 'XData', n, 'YData', s.w, 'Marker', FFTExplorer.mark(N));
            H.axW1.XLim = [-0.5, N - 0.5];  H.axW1.YLim = [0 1.1];
            H.axW1.Title.String = sprintf('%s window, N = %d', p.window, N);
            % spectrum near the mainlobe, and the rectangular window for reference
            if ~isfield(app.Cache, 'rect') || app.Cache.rect.N ~= N
                mr = core.fft.windowMetrics(ones(N, 1));
                app.Cache.rect = struct('N', N, 'm', mr);
            end
            mr = app.Cache.rect.m;
            U = 12;
            sel = abs(m.u) <= U;  selr = abs(mr.u) <= U;
            FFTExplorer.sset(H.wSpec, 'XData', m.u(sel), 'YData', m.Wdb(sel));
            FFTExplorer.sset(H.wRect, 'XData', mr.u(selr), 'YData', mr.Wdb(selr), ...
                'Visible', matlab.lang.OnOffSwitchState(~strcmp(p.window, 'Rectangular')));
            FFTExplorer.sset(H.wScal, 'XData', [-0.5 0.5], 'YData', [m.scallop_db m.scallop_db]);
            FFTExplorer.sset(H.wPsl, 'XData', [-U U], 'YData', [m.psll_db m.psll_db]);
            FFTExplorer.sset(H.w3, 'XData', [-U U], 'YData', [-3 -3]);
            yl = [max(-160, min(-60, 10*floor((m.psll_db - 30)/10))), 5];
            app.keepOrSetLimits(H.axW2, 'W2', [-U U], yl);
            H.axW2.Title.String = {sprintf('Window spectrum |W| (dB re peak): ENBW %.2f bins, scalloping %.2f dB, peak sidelobe %.1f dB', ...
                m.enbw, m.scallop_db, m.psll_db), sprintf(['mainlobe to first null \\pm%.2f bins, -6 dB width %.2f bins, ' ...
                'coherent gain %.3f (%.2f dB)'], m.null_bins, m.w6_bins, m.cg, m.cg_db)};
        end

        function drawFft(app)
            s = app.Cache.sim;  p = s.p;  H = app.H;  ax = H.axF1;
            delete(H.fTxt(isgraphics(H.fTxt)));
            x8 = zeros(8, 1);  m8 = min(8, numel(s.xw));  x8(1:m8) = s.xw(1:m8);
            st = core.fft.radix2(x8);
            stg = p.fftStage;
            % base network (grey) and the highlighted stage (colour)
            Xg = [];  Yg = [];  Xh = [];  Yh = [];
            yrow = @(r) 9 - r;                       % row 1 at the top (y = 8) ... row 8 at y = 1
            for sgi = 1:3
                P = st.pairs{sgi};
                for q = 1:size(P, 1)
                    a = P(q, 1);  b = P(q, 2);
                    segX = [sgi-1 sgi NaN sgi-1 sgi NaN sgi-1 sgi NaN sgi-1 sgi NaN];
                    segY = [yrow(a) yrow(a) NaN yrow(b) yrow(a) NaN yrow(a) yrow(b) NaN yrow(b) yrow(b) NaN];
                    if sgi == stg, Xh = [Xh segX]; Yh = [Yh segY]; %#ok<AGROW>
                    else, Xg = [Xg segX]; Yg = [Yg segY]; end %#ok<AGROW>
                end
            end
            FFTExplorer.sset(H.fBase, 'XData', Xg, 'YData', Yg);
            FFTExplorer.sset(H.fHi, 'XData', Xh, 'YData', Yh);
            [cx, cy] = meshgrid(0:3, 1:8);
            FFTExplorer.sset(H.fNode, 'XData', cx(:), 'YData', yrow(cy(:)));
            if stg == 0
                FFTExplorer.sset(H.fNodeHi, 'XData', zeros(8, 1), 'YData', yrow((1:8).'));
            else
                FFTExplorer.sset(H.fNodeHi, 'XData', stg * ones(8, 1), 'YData', yrow((1:8).'));
            end
            t = gobjects(0);
            for r = 1:8
                t(end+1) = text(ax, -0.12, yrow(r), sprintf('x[%d] = %.3g', st.order(r), real(x8(st.order(r)+1))), ...
                    'HorizontalAlignment', 'right', 'FontSize', 10); %#ok<AGROW>
                t(end+1) = text(ax, 3.12, yrow(r), sprintf('X[%d]  |X| = %.3g', r-1, abs(st.X(r))), ...
                    'HorizontalAlignment', 'left', 'FontSize', 10); %#ok<AGROW>
            end
            if stg >= 1
                P = st.pairs{stg};  E = st.tw{stg};
                for q = 1:size(P, 1)
                    % the twiddle multiplies the bottom input b of each butterfly
                    t(end+1) = text(ax, stg - 0.93, yrow(P(q, 2)) + 0.28, sprintf('\\times W_8^{%d}', E(q)), ...
                        'Color', app.colWin, 'FontSize', 9, 'HorizontalAlignment', 'left', 'FontWeight', 'bold'); %#ok<AGROW>
                end
            end
            for sgi = 1:3
                t(end+1) = text(ax, sgi - 0.5, 8.75, sprintf('stage %d: %d-pt DFTs', sgi, 2^sgi), ...
                    'HorizontalAlignment', 'center', 'FontSize', 9, 'Color', [0.35 0.35 0.35]); %#ok<AGROW>
            end
            H.fTxt = t;  app.H = H;
            ax.XLim = [-1.25 4.3];  ax.YLim = [0.5 9.1];
            ax.Title.String = {'Radix-2 decimation-in-time FFT, N = 8 (first 8 samples of x[n]w[n])', ...
                'each butterfly: top = a + W_8^p b,  bottom = a - W_8^p b'};
            switch stg
                case 0
                    txt = ['Input reordered in bit-reversed index order (x[0], x[4], x[2], x[6], x[1], x[5], x[3], x[7]): ' ...
                        'the even/odd split, applied log\x2082 8 = 3 times, leaves eight 1-point DFTs (a 1-point DFT is the sample itself).'];
                case 1
                    txt = 'Stage 1: 4 butterflies combine pairs of 1-point DFTs into four 2-point DFTs. Twiddle W\x2088\x2070 = 1 only: just sums and differences.';
                case 2
                    txt = 'Stage 2: 4 butterflies combine the 2-point DFTs into two 4-point DFTs, with twiddles W\x2088\x2070 = 1 and W\x2088\x00B2 = -j.';
                otherwise
                    txt = 'Stage 3: 4 butterflies combine the two 4-point DFTs (even and odd samples) into the 8-point DFT X[k], with twiddles W\x2088\x2070 ... W\x2088\x00B3 (W\x2088 = e^-j2\x03C0/8).';
            end
            app.C.fStageTxt.Text = sprintf(strrep(txt, '%', '%%'));
            % operation counts
            Nn = 2.^(1:16);
            FFTExplorer.sset(H.fOpsDft, 'XData', Nn, 'YData', Nn.^2);
            FFTExplorer.sset(H.fOpsFft, 'XData', Nn, 'YData', Nn/2 .* log2(Nn));
            Nc = s.der.NFFT;
            FFTExplorer.sset(H.fOpsBank, 'XData', s.der.N, 'YData', s.ops.bank, ...
                'Visible', matlab.lang.OnOffSwitchState(app.isBank()));
            H.fOpsBank.DisplayName = sprintf('your DFT bank: M N = %d x %d', s.der.M, s.der.N);
            if app.isBank()
                app.setLegend(H.axF2, [H.fOpsDft H.fOpsFft H.fOpsNow H.fOpsBank], 'F2');
            else
                app.setLegend(H.axF2, [H.fOpsDft H.fOpsFft H.fOpsNow], 'F2');
            end
            if s.ops.pow2
                FFTExplorer.sset(H.fOpsNow, 'XData', [Nc Nc], 'YData', [Nc^2, Nc/2*log2(Nc)], 'Visible', 'on');
                H.axF2.Title.String = {'Complex multiplies', sprintf('N_{FFT} = %d: DFT %s, FFT %s (%.0fx fewer)', ...
                    Nc, FFTExplorer.big(Nc^2), FFTExplorer.big(Nc/2*log2(Nc)), Nc^2/(Nc/2*log2(Nc)))};
            else
                FFTExplorer.sset(H.fOpsNow, 'XData', Nc, 'YData', Nc^2, 'Visible', 'on');
                H.axF2.Title.String = {'Complex multiplies', sprintf(['N_{FFT} = %d is not a power of 2: MATLAB''s fft ' ...
                    'uses mixed radices (still ~N log N)'], Nc)};
            end
        end

        function drawReadout(app)
            s = app.Cache.sim;  p = s.p;  d = s.der;  m = s.win;
            hz = @FFTExplorer.hz;
            if s.bank.onFftGrid
                grid = sprintf('yes: max |bank - FFT| = %.1e (the same numbers)', s.bank.fftDiff);
            else
                grid = 'no: the FFT only gives multiples of f_s/N_FFT';
            end
            rows = {
                'Duration T / samples N = T f_s',        sprintf('%s / %d  (T used: N/f_s = %s)', FFTExplorer.sec(p.T_s), d.N, FFTExplorer.sec(d.T))
                'Sample rate f_s / interval dt = 1/f_s', sprintf('%s / %s', hz(p.fs_hz), FFTExplorer.sec(d.dt))
                'Transform',                             p.method
                'DFT bank: filters M',                   sprintf('%d, from %s to %s', d.M, hz(p.bankMin_hz), hz(d.bankF(end)))
                'DFT bank spacing',                      sprintf('%s = %.4g x the record bin f_s/N', hz(p.bankStep_hz), p.bankStep_hz / d.df)
                'Bank on the FFT grid?',                 grid
                'Multiplies: bank M N / FFT (N/2)log2 N', sprintf('%s / %s', FFTExplorer.big(s.ops.bank), FFTExplorer.opsText(s))
                'Nyquist frequency f_s/2',               hz(d.nyq)
                'Bin spacing df = f_s/N = 1/T',          hz(d.df)
                'FFT length N_FFT (zero padding)',       sprintf('%d  (%dx)', d.NFFT, p.padFactor)
                'FFT point spacing f_s/N_FFT',           hz(d.dfDisp)
                'Window',                                p.window
                'Coherent gain sum(w)/N',                sprintf('%.4f (%.2f dB)', m.cg, m.cg_db)
                'Equivalent noise bandwidth',            sprintf('%.3f bins = %s', m.enbw, hz(m.enbw*d.df))
                'Scalloping loss (half-bin tone)',       sprintf('%.2f dB', m.scallop_db)
                'Worst-case processing loss',            sprintf('%.2f dB', m.worstLoss_db)
                'Peak sidelobe level',                   sprintf('%.1f dB', m.psll_db)
                'Mainlobe half-width to first null',     sprintf('%.2f bins = %s', m.null_bins, hz(m.null_bins*d.df))
                'Resolution (-6 dB width)',              sprintf('%.2f bins = %s', m.w6_bins, hz(m.w6_bins*d.df))
                'FFT processing gain 10log10(N/ENBW)',   sprintf('%.1f dB', s.noiseFloor.procGain_db)
                'Parseval: sum|xw|^2 = sum|X|^2/N_FFT',  sprintf('%.6g = %.6g', s.parseval.time, s.parseval.freq)
                };
            if p.noiseOn
                rows(end+1, :) = {'Noise variance sigma^2', sprintf('%.4g (SNR %.1f dB per sample, A = 1 tone)', s.sigma2, p.snr_db)};
                rows(end+1, :) = {'Expected noise floor: power / PSD', sprintf('%.1f dB per bin / %.1f dB/Hz', ...
                    s.noiseFloor.power_db, s.noiseFloor.psd_dbHz)};
            end
            FFTExplorer.sset(app.C.readout, 'Data', rows);
            T = s.tones;  K = numel(T);
            c = cell(K, 9);
            bank = app.isBank();
            for k = 1:K
                if ~p.tones(k).on, c(k, :) = {k, sprintf('%.4g', T(k).freq_hz), 'off', '', '', '', '', '', ''}; continue, end
                al = sprintf('%.4g', T(k).alias_hz);
                if T(k).aliased, al = [al ' (alias)']; end
                if bank
                    near = sprintf('m %d (%.4g Hz)', T(k).mNear, T(k).fBank_hz);
                    rd = {sprintf('%.4g', T(k).ampBank), sprintf('%.2f', T(k).lossBank_db), sprintf('%.1f', T(k).phaseBank_deg)};
                else
                    near = sprintf('k %d (%.4g Hz)', T(k).kNear, T(k).fNear_hz);
                    rd = {sprintf('%.4g', T(k).ampNear), sprintf('%.2f', T(k).lossNear_db), sprintf('%.1f', T(k).phaseNear_deg)};
                end
                c(k, :) = [{k, sprintf('%.4g', T(k).freq_hz), al, sprintf('%.3f', T(k).binRes), near}, rd, ...
                    {sprintf('%.4g @ %.4g Hz', T(k).ampPeak, T(k).fPeak_hz)}];
            end
            FFTExplorer.sset(app.C.toneInfo, 'Data', c);
        end

        function drawBinRow(app)
            s = app.Cache.sim;  C = app.C;
            if app.isBank(), n = s.der.M; sel = s.p.mSel; else, n = s.der.NFFT; sel = s.p.kSel; end
            lim = [0, max(1, n - 1)];
            if ~isequal(C.binSl.Limits, lim)
                C.binSl.Limits = lim;
                tk = unique(round(linspace(0, lim(2), min(9, lim(2) + 1))));
                C.binSl.MajorTicks = tk;
                C.binSl.MajorTickLabels = arrayfun(@num2str, tk, 'UniformOutput', false);
            end
            FFTExplorer.sset(C.binSl, 'Value', min(sel, lim(2)));
            FFTExplorer.sset(C.binEd, 'Value', sel);
            if app.isBank()
                C.binLbl.Text = sprintf('Bin explorer: DFT filter m = %d of %d\nf_m = %s', sel, s.der.M, ...
                    FFTExplorer.hz(s.bank.f(sel + 1)));
            else
                fk = sel * s.der.dfDisp;
                if sel > s.der.NFFT/2, fneg = sprintf(' = %s', FFTExplorer.hz(fk - s.p.fs_hz)); else, fneg = ''; end
                C.binLbl.Text = sprintf('Bin explorer: FFT bin k = %d\nf_k = %s%s', sel, FFTExplorer.hz(fk), fneg);
            end
        end

        function tf = isBank(app)
            tf = strcmp(app.P.method, 'DFT (filter bank)');
        end

        function onSel(app, v)
            if app.isBank(), app.setParam('mSel', round(v)); else, app.setParam('kSel', round(v)); end
        end

        function syncControls(app)
            p = app.P;  C = app.C;  sset = @FFTExplorer.sset;
            d = app.Cache.sim.der;
            clamp = @(v, sl) min(max(v, sl.Limits(1)), sl.Limits(2));
            sset(C.T, 'Value', p.T_s * 1e3);         sset(C.TSl, 'Value', clamp(p.T_s * 1e3, C.TSl));
            sset(C.fs, 'Value', p.fs_hz);            sset(C.fsSl, 'Value', clamp(p.fs_hz, C.fsSl));
            sset(C.dt, 'Value', 1e3 / p.fs_hz);      sset(C.dtSl, 'Value', clamp(1e3 / p.fs_hz, C.dtSl));
            sset(C.NLbl, 'Text', sprintf('%d   (bins f_s/N = 1/T = %s)', p.N, FFTExplorer.hz(d.df)));
            sset(C.showSamples, 'Value', p.showSamples);
            sset(C.method, 'Value', p.method);
            sset(C.bankMin, 'Value', p.bankMin_hz);  sset(C.bankMax, 'Value', p.bankMax_hz);
            span = p.bankMax_hz - p.bankMin_hz;
            lim = [span / 512, span / 2];
            if ~isequal(C.stepSl.Limits, lim)
                C.stepSl.Limits = lim;  C.stepSl.MajorTicks = lim;
                C.stepSl.MajorTickLabels = arrayfun(@(v) sprintf('%.3g', v), lim, 'UniformOutput', false);
            end
            sset(C.step, 'Value', p.bankStep_hz);    sset(C.stepSl, 'Value', clamp(p.bankStep_hz, C.stepSl));
            sset(C.count, 'Value', d.M);             sset(C.countSl, 'Value', clamp(d.M, C.countSl));
            sset(C.showFftBins, 'Value', p.showFftBins);
            sset(C.showBankResp, 'Value', p.showBankResp);
            sset(C.sigType, 'Value', p.complexSig);
            sset(C.dc, 'Value', p.dc);
            sset(C.noiseOn, 'Value', p.noiseOn);
            sset(C.snr, 'Value', p.snr_db);
            sset(C.snrSl, 'Value', min(max(p.snr_db, C.snrSl.Limits(1)), C.snrSl.Limits(2)));
            sset(C.window, 'Value', p.window);
            sset(C.kaiserBeta, 'Value', p.kaiserBeta);
            sset(C.chebSll, 'Value', p.chebSll_db);
            if ~ismember(p.padFactor, C.pad.ItemsData)
                C.pad.Items{end+1} = sprintf('%dx', p.padFactor);  C.pad.ItemsData(end+1) = p.padFactor;
            end
            sset(C.pad, 'Value', p.padFactor);
            sset(C.specView, 'Value', p.specView);
            sset(C.magDb, 'Value', p.magDb);
            sset(C.ampScale, 'Value', p.ampScale);
            sset(C.sides, 'Value', p.sides);
            sset(C.freqAxis, 'Value', p.freqAxis);
            for n = {'showDtft', 'showTrue', 'showCont', 'showPeriodic', 'showWindow'}
                sset(C.(n{1}), 'Value', p.(n{1}));
            end
            sset(C.phaseMask, 'Value', p.phaseMask_db);
            sset(C.floor, 'Value', p.floor_db);
            sset(C.fStage, 'Value', p.fftStage);
            en = @(h, tf) sset(h, 'Enable', matlab.lang.OnOffSwitchState(tf));
            en(C.kaiserBeta, strcmp(p.window, 'Kaiser'));
            en(C.chebSll, strcmp(p.window, 'Chebyshev'));
            en(C.snr, p.noiseOn);  en(C.snrSl, p.noiseOn);  en(C.newNoise, p.noiseOn);
            bank = strcmp(p.method, 'DFT (filter bank)');
            for h = [C.bankMin C.bankMax C.step C.stepSl C.count C.countSl C.matchBtn C.fullBtn C.showFftBins C.showBankResp]
                en(h, bank);
            end
            en(C.pad, ~bank);  en(C.sides, ~bank);
            en(C.addTone, numel(p.tones) < 8);
            en(C.magDb, strcmp(p.specView, 'Magnitude'));
            en(C.ampScale, ~any(strcmp(p.specView, {'PSD', 'Phase'})));
            en(C.phaseMask, strcmp(p.specView, 'Phase'));
            % tones table and sliders
            tn = p.tones;
            if isempty(tn)
                sset(C.toneTbl, 'Data', cell(0, 4));
            else
                sset(C.toneTbl, 'Data', [num2cell([tn.on].'), num2cell([tn.freq_hz].'), ...
                    num2cell([tn.amp].'), num2cell([tn.phase_deg].')]);
            end
            app.syncToneSliders();
        end

        function syncToneSliders(app)
            p = app.P;  C = app.C;  K = numel(p.tones);  s = app.Cache.sim;
            if numel(C.toneSl) ~= K || ~all(isgraphics(C.toneSl))
                delete(C.toneSL.Children);
                C.toneSl = gobjects(1, K);  C.toneEd = gobjects(1, K);
                C.toneSL.RowHeight = repmat({38}, 1, max(K, 1));
                for k = 1:K
                    lb = uilabel(C.toneSL, 'Text', sprintf('f%d', k), 'FontWeight', 'bold');
                    lb.Layout.Row = k;  lb.Layout.Column = 1;
                    C.toneSl(k) = uislider(C.toneSL, 'MinorTicks', [], 'Interruptible', 'off', ...
                        'BusyAction', 'cancel', 'ValueChangingFcn', @(~,e) app.onToneSlider(k, e.Value, true), ...
                        'ValueChangedFcn', @(sl,~) app.onToneSlider(k, sl.Value, false), ...
                        'Tooltip', 'Drag to sweep the tone across the bins (steps of 1/20 bin)');
                    C.toneSl(k).Layout.Row = k;  C.toneSl(k).Layout.Column = 2;
                    C.toneEd(k) = uieditfield(C.toneSL, 'numeric', 'ValueDisplayFormat', '%.4g Hz', ...
                        'ValueChangedFcn', @(e,~) app.onToneSlider(k, e.Value, false));
                    C.toneEd(k).Layout.Row = k;  C.toneEd(k).Layout.Column = 3;
                end
                app.C = C;
            end
            fs = p.fs_hz;
            if p.complexSig, lim = [-fs fs]; else, lim = [0 fs]; end
            step = s.der.df / 20;
            for k = 1:K
                sl = C.toneSl(k);
                key = {lim, step};
                if ~isequal(sl.UserData, key)
                    sl.Limits = lim;
                    if isprop(sl, 'Step'), sl.Step = step; end
                    tk = linspace(lim(1), lim(2), 5);
                    sl.MajorTicks = tk;
                    sl.MajorTickLabels = arrayfun(@(v) sprintf('%g', v), tk, 'UniformOutput', false);
                    sl.UserData = key;
                end
                f = p.tones(k).freq_hz;
                if k ~= app.DragTone, FFTExplorer.sset(sl, 'Value', min(max(f, lim(1)), lim(2))); end
                FFTExplorer.sset(C.toneEd(k), 'Value', f);
            end
        end

        function onT(app, ms)
            app.setLinked(app.P.fs_hz, ms / 1e3);
        end

        function onFs(app, fs)
            app.setLinked(fs, app.P.T_s);
        end

        function onDt(app, ms)
            % sample interval and sample rate are reciprocal: change one, the other follows
            app.setLinked(1 / (ms / 1e3), app.P.T_s);
        end

        function setLinked(app, fs, T)
            % New fs and/or T. A bank that covered the full band, or sat on the FFT grid
            % (spacing fs/N), keeps doing so; otherwise its frequencies stay as set.
            p = app.P;  s = struct('fs_hz', fs, 'T_s', T);
            dfOld = p.fs_hz / p.N;
            dfNew = fs / max(1, round(T * fs));
            [lo, hi] = FFTExplorer.fullBand(p.fs_hz, dfOld, p.complexSig);
            tol = 1e-9 * p.fs_hz;
            if abs(p.bankMin_hz - lo) < tol && abs(p.bankMax_hz - hi) < tol
                [s.bankMin_hz, s.bankMax_hz] = FFTExplorer.fullBand(fs, dfNew, p.complexSig);
            end
            if abs(p.bankStep_hz - dfOld) < 1e-9 * dfOld, s.bankStep_hz = dfNew; end
            app.setParams(s);
            app.C.preset.Value = '(custom)';
        end

        function onBankBounds(app, lo, hi)
            app.setParams(struct('bankMin_hz', lo, 'bankMax_hz', hi));
            app.C.preset.Value = '(custom)';
        end

        function onCount(app, M)
            % M filters across the span: spacing = span / (M - 1)
            p = app.P;
            app.onCtl('bankStep_hz', (p.bankMax_hz - p.bankMin_hz) / max(1, round(M) - 1));
        end

        function onFullBand(app)
            p = app.P;
            [lo, hi] = FFTExplorer.fullBand(p.fs_hz, p.fs_hz / p.N, p.complexSig);
            app.onBankBounds(lo, hi);
        end

        function onCtl(app, name, value)
            app.setParam(name, value);
            app.C.preset.Value = '(custom)';
        end

        function onPreset(app, name)
            if strcmp(name, '(custom)'), return, end
            app.applyPreset(name);
        end

        function onToneEdit(app, evt)
            tn = app.P.tones;
            r = evt.Indices(1);  v = evt.NewData;
            switch evt.Indices(2)
                case 1, tn(r).on = logical(v);
                case 2, tn(r).freq_hz = v;
                case 3, tn(r).amp = v;
                case 4, tn(r).phase_deg = v;
            end
            app.onCtl('tones', tn);
        end

        function onToneSlider(app, k, f, dragging)
            % The drag flag lives only for this one update (it keeps the slider under the
            % mouse from being moved and defers the readout table). It is cleared on the
            % way out even if the update errors, so a lost "drag finished" event can never
            % leave a slider or the readout stuck.
            step = app.Cache.sim.der.df / 20;
            if dragging
                f = round(f / step) * step;               % snap to 1/20 bin while dragging
                if abs(f - app.P.tones(k).freq_hz) < 1e-9 * max(1, abs(f)), return, end   % no change: skip the recompute
                app.DragTone = k;
            end
            cleanup = onCleanup(@() app.clearDrag()); %#ok<NASGU>
            tn = app.P.tones;
            tn(k).freq_hz = f;
            app.onCtl('tones', tn);
        end

        function clearDrag(app)
            if isvalid(app), app.DragTone = 0; end
        end

        function onAddTone(app)
            tn = app.P.tones;
            if numel(tn) >= 8, return, end
            new = core.fft.makeTones(0.25 * app.P.fs_hz, 0.5, 0);
            if isempty(tn), tn = new; else, tn(end+1) = new; end
            app.onCtl('tones', tn);
        end

        function onRemoveTone(app)
            tn = app.P.tones;
            if isempty(tn), return, end
            sel = app.C.toneTbl.Selection;
            if isempty(sel), r = numel(tn); else, r = sel(1, 1); end
            tn(r) = [];
            app.onCtl('tones', tn);
        end

        function resetZoom(app)
            f = fieldnames(app.D);
            for k = 1:numel(f)
                nat = app.D.(f{k});
                nat.ax.XLim = nat.x;  nat.ax.YLim = nat.y;
            end
        end

        function keepOrSetLimits(app, ax, key, natX, natY)
            % Keep the user's zoom while the natural window is unchanged; otherwise show
            % the new natural window.
            zoomed = false;
            if isfield(app.D, key)
                old = app.D.(key);
                if isequal(old.x, natX) && isequal(old.y, natY)
                    zoomed = any(abs(ax.XLim - natX) > 1e-9 * max(1, max(abs(natX)))) || ...
                        any(abs(ax.YLim - natY) > 1e-9 * max(1, max(abs(natY))));
                end
            end
            if ~zoomed
                ax.XLim = natX;  ax.YLim = natY;
            end
            app.D.(key) = struct('ax', ax, 'x', natX, 'y', natY);
        end

        function setLegend(app, ax, h, key)
            k = strjoin(arrayfun(@(x) get(x, 'DisplayName'), h, 'UniformOutput', false), '|');
            if ~isfield(app.LegKey, key) || ~strcmp(app.LegKey.(key), k)
                if strcmp(key, 'F2'), loc = 'northwest'; else, loc = 'eastoutside'; end
                legend(ax, h, 'Location', loc, 'AutoUpdate', 'off');
                app.LegKey.(key) = k;
            end
        end

        % ------------------------------------------------------------------ UI build
        function buildUI(app, vis)
            fig = uifigure('Name', 'FFT Explorer (discrete Fourier transform)', ...
                'Position', [40 40 1600 1000], 'Visible', vis);
            app.Figure = fig;
            G = uigridlayout(fig, [1 2], 'ColumnWidth', {330, '1x'}, 'Padding', [6 6 6 6]);

            % ================= controls panel =================
            pnl = uipanel(G, 'Title', 'Controls');
            nR = 70;
            L = uigridlayout(pnl, [nR 3], 'ColumnWidth', {118, '1x', 62}, ...
                'RowHeight', repmat({24}, 1, nR), 'RowSpacing', 4, 'Scrollable', 'on');
            S = core.fft.paramSchema();
            tip = @(n) S(strcmp({S.name}, n)).desc;
            r = 1;  tall = [];
            C.preset = uidropdown(L, 'Items', [{'(custom)'}, FFTExplorer.presetNames()], ...
                'ValueChangedFcn', @(s,~) app.onPreset(s.Value), 'Tooltip', 'Load a teaching case (replaces every setting)');
            r = FFTExplorer.row(L, r, 'Preset', C.preset);

            r = FFTExplorer.head(L, r, '1. Signal');
            C.sigType = uidropdown(L, 'Items', {'Real (cosines)', 'Complex (exponentials)'}, 'ItemsData', {false, true}, ...
                'ValueChangedFcn', @(s,~) app.onCtl('complexSig', s.Value), 'Tooltip', tip('complexSig'));
            r = FFTExplorer.row(L, r, 'Signal type', C.sigType);
            C.addTone = uibutton(L, 'Text', 'Add a tone (edit tones in the Tones tab)', 'ButtonPushedFcn', @(~,~) app.onAddTone(), ...
                'Tooltip', 'Add another frequency to the signal (up to 8); set its frequency, amplitude and phase in the Tones tab');
            r = FFTExplorer.row(L, r, '', C.addTone);
            C.dc = uieditfield(L, 'numeric', 'Limits', [-10 10], 'ValueDisplayFormat', '%.3g', ...
                'ValueChangedFcn', @(s,~) app.onCtl('dc', s.Value), 'Tooltip', tip('dc'));
            r = FFTExplorer.row(L, r, 'DC offset', C.dc);
            C.noiseOn = uicheckbox(L, 'Text', 'Add white noise', 'ValueChangedFcn', @(s,~) app.onCtl('noiseOn', s.Value), ...
                'Tooltip', tip('noiseOn'));
            r = FFTExplorer.row(L, r, 'Noise', C.noiseOn);
            [C.snrSl, C.snr, gS] = FFTExplorer.sliderPair(L, [-20 60], '%.0f', [-40 80], @(v) app.onCtl('snr_db', v), 1);
            C.snrSl.Tooltip = tip('snr_db');  C.snr.Tooltip = tip('snr_db');
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'SNR per sample, unit tone (dB)', gS);
            C.newNoise = uibutton(L, 'Text', 'New noise realization', 'ButtonPushedFcn', @(~,~) app.onCtl('seed', app.P.seed + 1));
            r = FFTExplorer.row(L, r, '', C.newNoise);

            r = FFTExplorer.head(L, r, '2. Sampling (time domain)');
            [C.TSl, C.T, gS] = FFTExplorer.sliderPair(L, [4 500], '%.0f', [1e-3 1e7], @(v) app.onT(v), 1);
            C.T.ValueDisplayFormat = '%.5g';
            C.TSl.Tooltip = 'Signal duration T (1 ms steps); the box takes any value. N = T fs samples.';
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'Duration T (ms)', gS);
            [C.fsSl, C.fs, gS] = FFTExplorer.sliderPair(L, [50 5000], '%.0f', [1 1e7], @(v) app.onFs(v), 10);
            C.fs.ValueDisplayFormat = '%.6g';
            C.fsSl.Tooltip = 'Samples per second (10 Hz steps); the sample interval dt = 1/fs follows';
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'Sample rate f_s (samples per second, Hz)', gS);
            [C.dtSl, C.dt, gS] = FFTExplorer.sliderPair(L, [0.2 20], '%.1f', [1e-7 1e6], @(v) app.onDt(v), 0.1);
            C.dt.ValueDisplayFormat = '%.5g';
            C.dtSl.Tooltip = 'Time between samples (0.1 ms steps); the sample rate fs = 1/dt follows';
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'Sample interval Δt = 1/f_s (ms)', gS);
            C.NLbl = uilabel(L, 'Text', '', 'FontWeight', 'bold', 'FontSize', 11);
            r = FFTExplorer.row(L, r, 'Samples N = T f_s', C.NLbl);
            C.showCont = uicheckbox(L, 'Text', 'Continuous signal x(t)', 'ValueChangedFcn', @(s,~) app.onCtl('showCont', s.Value), ...
                'Tooltip', tip('showCont'));
            r = FFTExplorer.row(L, r, 'Show', C.showCont);
            C.showSamples = uicheckbox(L, 'Text', 'Discrete samples x[n] = x(n Δt)', ...
                'ValueChangedFcn', @(s,~) app.onCtl('showSamples', s.Value), 'Tooltip', tip('showSamples'));
            r = FFTExplorer.row(L, r, '', C.showSamples);
            C.showSamples.Layout.Column = [2 3];

            r = FFTExplorer.head(L, r, '3. Transform (frequency domain)');
            C.method = uidropdown(L, 'Items', S(strcmp({S.name}, 'method')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('method', s.Value), 'Tooltip', tip('method'));
            r = FFTExplorer.row(L, r, 'Method', C.method);
            gB = uigridlayout(L, [1 3], 'ColumnWidth', {'1x', 18, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 2);
            C.bankMin = uieditfield(gB, 'numeric', 'ValueDisplayFormat', '%.6g', ...
                'ValueChangedFcn', @(s,~) app.onBankBounds(s.Value, app.P.bankMax_hz), 'Tooltip', tip('bankMin_hz'));
            uilabel(gB, 'Text', 'to', 'HorizontalAlignment', 'center', 'FontSize', 11);
            C.bankMax = uieditfield(gB, 'numeric', 'ValueDisplayFormat', '%.6g', ...
                'ValueChangedFcn', @(s,~) app.onBankBounds(app.P.bankMin_hz, s.Value), 'Tooltip', tip('bankMax_hz'));
            C.bankBounds = gB;
            r = FFTExplorer.row(L, r, 'DFT bank from (Hz)', gB);
            [C.stepSl, C.step, gS] = FFTExplorer.sliderPair(L, [1 250], '%.3g', [1e-9 1e9], @(v) app.onCtl('bankStep_hz', v), []);
            C.step.ValueDisplayFormat = '%.5g';
            C.stepSl.Tooltip = 'Spacing between neighbouring filters; the number of filters follows';
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'Filter spacing Δf (Hz)', gS);
            [C.countSl, C.count, gS] = FFTExplorer.sliderPair(L, [2 257], '%.0f', [2 8192], @(v) app.onCount(v), 1);
            C.countSl.Tooltip = 'Number of filters M across the range; the spacing follows';
            tall(end+1) = r + 1;
            r = FFTExplorer.row3(L, r, 'Number of filters M = span / spacing + 1', gS);
            gb2 = uigridlayout(L, [1 2], 'ColumnWidth', {'1x', '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
            C.matchBtn = uibutton(gb2, 'Text', 'Match FFT grid', 'ButtonPushedFcn', @(~,~) app.matchFftGrid(), ...
                'Tooltip', 'Spacing fs/N over the full band: the bank then computes exactly the FFT bins');
            C.fullBtn = uibutton(gb2, 'Text', 'Full band', 'ButtonPushedFcn', @(~,~) app.onFullBand(), ...
                'Tooltip', 'Range 0 to fs/2 (real signal) or -fs/2 to fs/2 (complex), spacing unchanged');
            r = FFTExplorer.row(L, r, '', gb2);
            C.showFftBins = uicheckbox(L, 'Text', 'Overlay the FFT bins', 'ValueChangedFcn', @(s,~) app.onCtl('showFftBins', s.Value), ...
                'Tooltip', tip('showFftBins'));
            r = FFTExplorer.row(L, r, 'Compare', C.showFftBins);
            C.showBankResp = uicheckbox(L, 'Text', 'Each filter''s response (passband)', ...
                'ValueChangedFcn', @(s,~) app.onCtl('showBankResp', s.Value), 'Tooltip', tip('showBankResp'));
            r = FFTExplorer.row(L, r, '', C.showBankResp);
            C.pad = uidropdown(L, 'Items', {'None (N_FFT = N)', '2x', '4x', '8x', '16x', '32x'}, ...
                'ItemsData', [1 2 4 8 16 32], 'ValueChangedFcn', @(s,~) app.onCtl('padFactor', s.Value), ...
                'Tooltip', tip('padFactor'));
            r = FFTExplorer.row(L, r, 'FFT zero padding', C.pad);
            C.window = uidropdown(L, 'Items', S(strcmp({S.name}, 'window')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('window', s.Value), 'Tooltip', tip('window'));
            r = FFTExplorer.row(L, r, 'Window (both)', C.window);
            C.kaiserBeta = uieditfield(L, 'numeric', 'Limits', [0 20], 'ValueDisplayFormat', '%.3g', ...
                'ValueChangedFcn', @(s,~) app.onCtl('kaiserBeta', s.Value), 'Tooltip', tip('kaiserBeta'));
            r = FFTExplorer.row(L, r, ['Kaiser ' char(946)], C.kaiserBeta);
            C.chebSll = uieditfield(L, 'numeric', 'Limits', [20 150], 'ValueDisplayFormat', '%.0f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('chebSll_db', s.Value), 'Tooltip', tip('chebSll_db'));
            r = FFTExplorer.row(L, r, 'Cheb. sidelobes (dB)', C.chebSll);

            r = FFTExplorer.head(L, r, 'Display');
            C.specView = uidropdown(L, 'Items', S(strcmp({S.name}, 'specView')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('specView', s.Value), 'Tooltip', tip('specView'));
            r = FFTExplorer.row(L, r, 'Spectrum view', C.specView);
            C.magDb = uicheckbox(L, 'Text', 'Magnitude in dB', 'ValueChangedFcn', @(s,~) app.onCtl('magDb', s.Value), ...
                'Tooltip', tip('magDb'));
            r = FFTExplorer.row(L, r, 'Scale', C.magDb);
            C.ampScale = uidropdown(L, 'Items', S(strcmp({S.name}, 'ampScale')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('ampScale', s.Value), 'Tooltip', tip('ampScale'));
            r = FFTExplorer.row(L, r, 'Amplitude scaling', C.ampScale);
            C.sides = uidropdown(L, 'Items', S(strcmp({S.name}, 'sides')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('sides', s.Value), 'Tooltip', tip('sides'));
            r = FFTExplorer.row(L, r, 'FFT frequency range', C.sides);
            C.freqAxis = uidropdown(L, 'Items', S(strcmp({S.name}, 'freqAxis')).choices, ...
                'ValueChangedFcn', @(s,~) app.onCtl('freqAxis', s.Value), 'Tooltip', tip('freqAxis'));
            r = FFTExplorer.row(L, r, 'Frequency axis', C.freqAxis);
            labs = {'showDtft', 'DTFT behind the bins'; 'showTrue', 'True tone frequencies'; ...
                'showWindow', 'Window and windowed samples'; ...
                'showPeriodic', 'Periodic extension (what the DFT assumes)'};
            for k = 1:size(labs, 1)
                n = labs{k, 1};
                C.(n) = uicheckbox(L, 'Text', labs{k, 2}, 'ValueChangedFcn', @(s,~) app.onCtl(n, s.Value), 'Tooltip', tip(n));
                if k == 1, lbl = 'Show'; else, lbl = ''; end
                r = FFTExplorer.row(L, r, lbl, C.(n));
                if k > 1, C.(n).Layout.Column = [2 3]; end
            end
            C.phaseMask = uieditfield(L, 'numeric', 'Limits', [0 400], 'ValueDisplayFormat', '%.0f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('phaseMask_db', s.Value), 'Tooltip', tip('phaseMask_db'));
            r = FFTExplorer.row(L, r, 'Phase: hide below (dB)', C.phaseMask);
            C.floor = uieditfield(L, 'numeric', 'Limits', [10 300], 'ValueDisplayFormat', '%.0f', ...
                'ValueChangedFcn', @(s,~) app.onCtl('floor_db', s.Value), 'Tooltip', tip('floor_db'));
            r = FFTExplorer.row(L, r, 'dB range below peak', C.floor);
            hts = repmat({24}, 1, r-1);  hts(tall) = {40};
            L.RowHeight = [hts, {'1x'}];

            % ================= right side =================
            R = uigridlayout(G, [4 1], 'RowHeight', {'1x', '1.35x', 46, 205}, 'Padding', [0 0 0 0], 'RowSpacing', 4);
            % time domain
            pt = uipanel(R, 'BorderType', 'none', 'BackgroundColor', 'w');
            tl = tiledlayout(pt, 1, 1, 'Padding', 'compact');
            ax = FFTExplorer.styleAxes(nexttile(tl));  H.axT = ax;
            H.tRec = patch(ax, 'Faces', zeros(0, 4), 'Vertices', zeros(0, 2), 'FaceColor', app.colRec, 'FaceAlpha', 0.45, ...
                'EdgeColor', [0.85 0.65 0.2], 'DisplayName', 'the N samples the FFT sees', 'Visible', 'off');
            H.tCont = plot(ax, NaN, NaN, '-', 'Color', app.colCont, 'LineWidth', 1, 'DisplayName', 'continuous signal');
            H.tContIm = plot(ax, NaN, NaN, ':', 'Color', app.colCont, 'LineWidth', 1, 'HandleVisibility', 'off');
            H.tPer = plot(ax, NaN, NaN, 'o-', 'Color', app.colPer, 'MarkerSize', 3, 'LineWidth', 0.8, ...
                'DisplayName', 'periodic extension of x[n]w[n] (what the DFT assumes)', 'Visible', 'off');
            H.tWin = plot(ax, NaN, NaN, '--', 'Color', app.colWin, 'LineWidth', 1, 'DisplayName', 'window \pmw[n] (scaled)');
            H.tStem = plot(ax, NaN, NaN, '-', 'Color', [app.colSig 0.6], 'LineWidth', 0.8, 'HandleVisibility', 'off');
            H.tDot = plot(ax, NaN, NaN, 'o', 'Color', app.colSig, 'MarkerFaceColor', app.colSig, 'MarkerSize', 4, ...
                'LineStyle', 'none', 'DisplayName', 'samples x[n]');
            H.tStemIm = plot(ax, NaN, NaN, '-', 'Color', [app.colIm 0.6], 'LineWidth', 0.8, 'HandleVisibility', 'off');
            H.tDotIm = plot(ax, NaN, NaN, 's', 'Color', app.colIm, 'MarkerSize', 4, 'LineStyle', 'none', 'DisplayName', 'Im x[n]');
            H.tXw = plot(ax, NaN, NaN, 'o', 'Color', app.colWin, 'MarkerFaceColor', app.colWin, 'MarkerSize', 3.5, ...
                'LineStyle', 'none', 'DisplayName', 'windowed x[n]w[n]');
            yline(ax, 0, 'k-', 'HandleVisibility', 'off');
            ax.YLabel.String = 'x[n]';

            % spectrum tabs
            tg = uitabgroup(R, 'SelectionChangedFcn', @(~,~) app.refreshVisible());
            C.tabs = tg;
            C.tabSpec = uitab(tg, 'Title', 'DFT / FFT spectrum', 'BackgroundColor', 'w');
            C.tabMP = uitab(tg, 'Title', 'Magnitude & phase', 'BackgroundColor', 'w');
            C.tabBin = uitab(tg, 'Title', 'Bin explorer (one filter)', 'BackgroundColor', 'w');
            C.tabWin = uitab(tg, 'Title', 'Window', 'BackgroundColor', 'w');
            C.tabFft = uitab(tg, 'Title', 'How the FFT works', 'BackgroundColor', 'w');
            % Spectrum
            tl = tiledlayout(C.tabSpec, 1, 1, 'Padding', 'compact');
            H.axS = FFTExplorer.styleAxes(nexttile(tl));  H.axS.Tag = 'S';
            H.s = app.mkSpecHandles(H.axS);
            % Magnitude & phase
            tl = tiledlayout(C.tabMP, 2, 1, 'Padding', 'compact', 'TileSpacing', 'compact');
            H.axM1 = FFTExplorer.styleAxes(nexttile(tl));  H.axM1.Tag = 'M1';
            H.m1 = app.mkSpecHandles(H.axM1);
            H.axM2 = FFTExplorer.styleAxes(nexttile(tl));  H.axM2.Tag = 'M2';
            H.m2 = app.mkSpecHandles(H.axM2);
            linkaxes([H.axM1 H.axM2], 'x');
            % DFT bin explorer
            tl = tiledlayout(C.tabBin, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
            ax = FFTExplorer.styleAxes(nexttile(tl, 1, [1 2]));  H.axB1 = ax;
            H.bPad = patch(ax, 'Faces', zeros(0, 4), 'Vertices', zeros(0, 2), 'FaceColor', [0.92 0.92 0.92], ...
                'EdgeColor', 'none', 'DisplayName', 'zero padding', 'Visible', 'off');
            H.bProd = patch(ax, 'Faces', zeros(0, 4), 'Vertices', zeros(0, 2), 'FaceColor', app.colSel, 'FaceAlpha', 0.45, ...
                'EdgeColor', 'none', 'DisplayName', 'Re\{x[n]w[n] e^{-j2\pi f n/f_s}\} (they sum to the real part)');
            H.bCos = plot(ax, NaN, NaN, '-', 'Color', app.colWin, 'LineWidth', 1, 'DisplayName', 'cos(2\pi f n/f_s) (scaled)');
            H.bSin = plot(ax, NaN, NaN, ':', 'Color', app.colIm, 'LineWidth', 1, 'DisplayName', '-sin(2\pi f n/f_s) (scaled)');
            H.bStem = plot(ax, NaN, NaN, '-', 'Color', [app.colSig 0.6], 'HandleVisibility', 'off');
            H.bDot = plot(ax, NaN, NaN, 'o', 'Color', app.colSig, 'MarkerFaceColor', app.colSig, 'MarkerSize', 4, ...
                'LineStyle', 'none', 'DisplayName', 'Re x[n]w[n]');
            yline(ax, 0, 'k-', 'HandleVisibility', 'off');
            ax.XLabel.String = 'Sample n';
            legend(ax, [H.bDot H.bCos H.bSin H.bProd H.bPad], 'Location', 'southoutside', 'NumColumns', 3, 'AutoUpdate', 'off');
            ax = FFTExplorer.styleAxes(nexttile(tl, 3));  H.axB2 = ax;
            H.bWalk = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'LineWidth', 1, 'MarkerSize', 3);
            H.bRes = plot(ax, NaN, NaN, '-', 'Color', app.colTrue, 'LineWidth', 2);
            H.bTip = plot(ax, NaN, NaN, 'o', 'Color', app.colTrue, 'MarkerFaceColor', app.colTrue, 'MarkerSize', 6);
            plot(ax, 0, 0, 'k+', 'MarkerSize', 8);
            ax.DataAspectRatio = [1 1 1];
            ax.XLabel.String = 'Real';  ax.YLabel.String = 'Imaginary';
            % Window
            tl = tiledlayout(C.tabWin, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
            ax = FFTExplorer.styleAxes(nexttile(tl, 1));  H.axW1 = ax;
            H.wStem = plot(ax, NaN, NaN, '-', 'Color', [app.colWin 0.5]);
            H.wLine = plot(ax, NaN, NaN, 'o-', 'Color', app.colWin, 'MarkerFaceColor', app.colWin, 'MarkerSize', 3);
            ax.XLabel.String = 'Sample n';  ax.YLabel.String = 'w[n]';
            ax = FFTExplorer.styleAxes(nexttile(tl, 2, [1 2]));  H.axW2 = ax;  ax.Tag = 'W2';
            H.wRect = plot(ax, NaN, NaN, '-', 'Color', [0.7 0.7 0.7], 'DisplayName', 'rectangular (reference)');
            H.wSpec = plot(ax, NaN, NaN, '-', 'Color', app.colWin, 'LineWidth', 1.5, 'DisplayName', 'this window');
            H.w3 = plot(ax, NaN, NaN, ':', 'Color', [0.4 0.4 0.4], 'DisplayName', '-3 dB');
            H.wPsl = plot(ax, NaN, NaN, '--', 'Color', app.colTrue, 'DisplayName', 'peak sidelobe');
            H.wScal = plot(ax, NaN, NaN, 'v', 'Color', app.colSel, 'MarkerFaceColor', app.colSel, 'MarkerSize', 7, ...
                'LineStyle', 'none', 'DisplayName', 'half-bin points (scalloping)');
            ax.XLabel.String = 'Offset from the tone (bins)';  ax.YLabel.String = 'dB';
            legend(ax, [H.wSpec H.wRect H.w3 H.wPsl H.wScal], 'Location', 'eastoutside', 'AutoUpdate', 'off');
            % How the FFT works: a stage slider over the butterfly and the op counts
            FG = uigridlayout(C.tabFft, [2 1], 'RowHeight', {44, '1x'}, 'Padding', [6 2 2 0], 'RowSpacing', 0, ...
                'BackgroundColor', 'w');
            SG = uigridlayout(FG, [1 3], 'ColumnWidth', {110, 220, '1x'}, 'Padding', [0 0 0 0], 'BackgroundColor', 'w');
            uilabel(SG, 'Text', 'Highlight stage', 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
            C.fStage = uislider(SG, 'Limits', [0 3], 'MajorTicks', 0:3, 'MinorTicks', [], ...
                'ValueChangedFcn', @(s,~) app.setParam('fftStage', round(s.Value)), ...
                'ValueChangingFcn', @(~,e) app.setParam('fftStage', round(e.Value)));
            if isprop(C.fStage, 'Step'), C.fStage.Step = 1; end
            C.fStageTxt = uilabel(SG, 'Text', '', 'WordWrap', 'on', 'FontSize', 11);
            pf = uipanel(FG, 'BorderType', 'none', 'BackgroundColor', 'w');
            tl = tiledlayout(pf, 1, 3, 'Padding', 'compact', 'TileSpacing', 'compact');
            ax = FFTExplorer.styleAxes(nexttile(tl, 1, [1 2]));  H.axF1 = ax;
            ax.XTick = [];  ax.YTick = [];  ax.XGrid = 'off';  ax.YGrid = 'off';  ax.Box = 'off';
            ax.XColor = 'none';  ax.YColor = 'none';
            H.fBase = plot(ax, NaN, NaN, '-', 'Color', [0.82 0.82 0.82], 'LineWidth', 1);
            H.fHi = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'LineWidth', 2);
            H.fNode = plot(ax, NaN, NaN, 'o', 'Color', [0.5 0.5 0.5], 'MarkerFaceColor', 'w', 'MarkerSize', 7);
            H.fNodeHi = plot(ax, NaN, NaN, 'o', 'Color', app.colSig, 'MarkerFaceColor', app.colSig, 'MarkerSize', 7);
            H.fTxt = gobjects(0);
            ax = FFTExplorer.styleAxes(nexttile(tl, 3));  H.axF2 = ax;
            ax.XScale = 'log';  ax.YScale = 'log';
            H.fOpsDft = plot(ax, NaN, NaN, '-', 'Color', app.colTrue, 'LineWidth', 1.5, 'DisplayName', 'DFT: N^2');
            H.fOpsFft = plot(ax, NaN, NaN, '-', 'Color', app.colSig, 'LineWidth', 1.5, 'DisplayName', 'FFT: (N/2) log_2 N');
            H.fOpsNow = plot(ax, NaN, NaN, 'o', 'Color', 'k', 'MarkerFaceColor', app.colSel, 'MarkerSize', 7, ...
                'LineStyle', 'none', 'DisplayName', 'this N_{FFT}');
            ax.XLabel.String = 'Transform length N';  ax.YLabel.String = 'Complex multiplies';
            ax.XLim = [2 2^16];  ax.YLim = [1 2^32];
            H.fOpsBank = plot(ax, NaN, NaN, 'd', 'Color', 'k', 'MarkerFaceColor', app.colWin, 'MarkerSize', 8, ...
                'LineStyle', 'none', 'DisplayName', 'your DFT bank');

            % zoom / pan on the data plots
            for ax = [H.axT H.axS H.axM1 H.axM2 H.axB1 H.axW2]
                enableDefaultInteractivity(ax);
                ax.Interactions = [zoomInteraction, panInteraction];
            end

            % bin row
            Sg = uigridlayout(R, [1 5], 'ColumnWidth', {230, '1x', 62, 76, 78}, 'Padding', [4 0 4 0], 'ColumnSpacing', 6);
            C.binLbl = uilabel(Sg, 'Text', '', 'FontSize', 12, 'WordWrap', 'on');
            C.binSl = uislider(Sg, 'Limits', [0 63], 'MinorTicks', [], 'Interruptible', 'off', 'BusyAction', 'cancel', ...
                'ValueChangingFcn', @(~,e) app.onSel(e.Value), ...
                'ValueChangedFcn', @(s,~) app.onSel(s.Value), ...
                'Tooltip', 'Filter m (DFT) or bin k (FFT) shown in the bin explorer (green marker on the spectrum plots)');
            if isprop(C.binSl, 'Step'), C.binSl.Step = 1; end
            C.binEd = uieditfield(Sg, 'numeric', 'Limits', [0 Inf], 'ValueDisplayFormat', '%.0f', 'RoundFractionalValues', 'on', ...
                'ValueChangedFcn', @(s,~) app.onSel(s.Value));
            uibutton(Sg, 'Text', 'Peak', 'ButtonPushedFcn', @(~,~) app.peakBin(), ...
                'Tooltip', 'Move to the largest output');
            uibutton(Sg, 'Text', 'Reset zoom', 'ButtonPushedFcn', @(~,~) app.resetZoom(), ...
                'Tooltip', 'Mouse wheel zooms the plots, drag pans; this restores the full view');

            % bottom: Tones | Readout
            B = uigridlayout(R, [1 1], 'Padding', [0 0 0 0]);
            tgb = uitabgroup(B, 'SelectionChangedFcn', @(~,~) app.refreshVisible());
            C.tabsB = tgb;
            C.tabTones = uitab(tgb, 'Title', 'Tones');
            C.tabRead = uitab(tgb, 'Title', 'Readout');
            TG = uigridlayout(C.tabTones, [2 2], 'RowHeight', {'1x', 24}, 'ColumnWidth', {'0.9x', '1.1x'}, ...
                'Padding', [4 4 4 4], 'RowSpacing', 4, 'ColumnSpacing', 8);
            C.toneTbl = uitable(TG, 'ColumnName', {'On', 'Frequency (Hz)', 'Amplitude A', 'Phase (deg)'}, ...
                'ColumnEditable', true(1, 4), 'RowName', 'numbered', 'ColumnFormat', {'logical', 'numeric', 'numeric', 'numeric'}, ...
                'CellEditCallback', @(~,e) app.onToneEdit(e), 'FontSize', 11, 'ColumnWidth', {40, '1x', '1x', '1x'}, ...
                'Tooltip', 'Each tone is A cos(2 pi f t + phase) (real) or A exp(j(2 pi f t + phase)) (complex). Up to 8 tones.');
            C.toneTbl.Layout.Row = 1;  C.toneTbl.Layout.Column = 1;
            BG = uigridlayout(TG, [1 3], 'ColumnWidth', {70, 80, '1x'}, 'Padding', [0 0 0 0]);
            BG.Layout.Row = 2;  BG.Layout.Column = 1;
            uibutton(BG, 'Text', 'Add', 'ButtonPushedFcn', @(~,~) app.onAddTone());
            uibutton(BG, 'Text', 'Remove', 'ButtonPushedFcn', @(~,~) app.onRemoveTone());
            uilabel(BG, 'Text', 'Select a row to remove it.', 'FontSize', 11, 'FontColor', [0.4 0.4 0.4]);
            sp = uipanel(TG, 'Title', 'Tone frequencies (drag to sweep a tone across the bins, 1/20-bin steps)', 'FontSize', 11);
            sp.Layout.Row = [1 2];  sp.Layout.Column = 2;
            C.toneSL = uigridlayout(sp, [1 3], 'ColumnWidth', {28, '1x', 92}, 'RowHeight', {38}, ...
                'Scrollable', 'on', 'Padding', [6 2 6 2], 'RowSpacing', 2, 'ColumnSpacing', 6);
            C.toneSl = gobjects(0);  C.toneEd = gobjects(0);
            RG = uigridlayout(C.tabRead, [1 2], 'ColumnWidth', {'0.85x', '1.15x'}, 'Padding', [4 4 4 4]);
            C.readout = uitable(RG, 'ColumnName', {'Quantity', 'Value'}, 'RowName', {}, ...
                'ColumnWidth', {230, 'auto'}, 'FontSize', 11);
            C.toneInfo = uitable(RG, 'ColumnName', {'#', 'f (Hz)', 'Alias (Hz)', 'f/df (bins)', 'Nearest', ...
                'Reading', 'Loss dB', 'Phase deg', 'DTFT peak'}, 'RowName', {}, 'FontSize', 11, ...
                'ColumnWidth', {26, 58, 86, 70, 104, 60, 58, 68, 'auto'}, ...
                'Tooltip', ['Reading: the nearest DFT-bank filter (or FFT point), on the current amplitude scale. Loss: reading vs the true ' ...
                'amplitude (scalloping + leakage). DTFT peak: the largest value within half a bin of the tone.']);
            app.C = C;
            app.H = H;
        end

        function h = mkSpecHandles(app, ax)
            h.dtft = plot(ax, NaN, NaN, '-', 'Color', app.colDtft, 'LineWidth', 1, 'DisplayName', 'DTFT (what the bins sample)');
            h.dtft2 = plot(ax, NaN, NaN, '-', 'Color', [app.colIm 0.35], 'LineWidth', 1, 'HandleVisibility', 'off');
            h.nyq = plot(ax, NaN, NaN, '--', 'Color', [0.3 0.3 0.3], 'DisplayName', 'Nyquist f_s/2');
            h.tru = plot(ax, NaN, NaN, ':', 'Color', app.colTrue, 'LineWidth', 1.3, 'DisplayName', 'true tone frequency');
            h.sel = plot(ax, NaN, NaN, '-', 'Color', [app.colSel 0.6], 'LineWidth', 2, 'DisplayName', 'bin k (explorer)');
            h.resp = plot(ax, NaN, NaN, '-', 'Color', [0.55 0.35 0.75 0.45], 'LineWidth', 0.8, ...
                'DisplayName', 'each filter''s response (unit tone)', 'Visible', 'off');
            h.stem = plot(ax, NaN, NaN, '-', 'Color', [app.colSig 0.7], 'LineWidth', 1, 'HandleVisibility', 'off');
            h.dot = plot(ax, NaN, NaN, 'o', 'Color', app.colSig, 'MarkerFaceColor', app.colSig, 'MarkerSize', 4, ...
                'LineStyle', 'none', 'DisplayName', 'FFT bins X[k]');
            h.stem2 = plot(ax, NaN, NaN, '-', 'Color', [app.colIm 0.7], 'LineWidth', 1, 'HandleVisibility', 'off');
            h.dot2 = plot(ax, NaN, NaN, 's', 'Color', app.colIm, 'MarkerFaceColor', app.colIm, 'MarkerSize', 4, ...
                'LineStyle', 'none', 'DisplayName', 'Im');
            h.fft = plot(ax, NaN, NaN, 'o', 'Color', app.colTrue, 'MarkerSize', 8, 'LineWidth', 1.1, ...
                'LineStyle', 'none', 'DisplayName', 'FFT bins (comparison)', 'Visible', 'off');
        end
    end

    % =====================================================================================
    methods (Static, Access = private)
        function [X, Y] = stemXY(x, y, base, on)
            % Stems as one NaN-separated line (fast); empty when off.
            if ~on, X = NaN; Y = NaN; return, end
            x = x(:).';  y = y(:).';
            X = reshape([x; x; nan(size(x))], 1, []);
            Y = reshape([base*ones(size(y)); y; nan(size(y))], 1, []);
        end

        function [X, Y] = vlines(x, yl)
            x = x(:).';
            X = reshape([x; x; nan(size(x))], 1, []);
            Y = reshape(repmat([yl(1); yl(2); NaN], 1, numel(x)), 1, []);
            if isempty(x), X = NaN; Y = NaN; end
        end

        function [V, F] = bars(x, y, w)
            x = x(:);  y = y(:);  n = numel(x);
            V = zeros(4*n, 2);
            V(1:4:end, :) = [x - w/2, zeros(n, 1)];
            V(2:4:end, :) = [x + w/2, zeros(n, 1)];
            V(3:4:end, :) = [x + w/2, y];
            V(4:4:end, :) = [x - w/2, y];
            F = reshape(1:4*n, 4, []).';
        end

        function m = mark(n, small)
            % Marker for n points: circles while sparse, dots when dense.
            if nargin > 1 && small
                if n <= 128, m = 'o'; else, m = 'none'; end
                return
            end
            if n <= 512, m = 'o'; else, m = '.'; end
        end

        function x = fmap(s, f)
            switch s.p.freqAxis
                case 'Hz',            x = f;
                case 'Bin k'
                    if strcmp(s.p.method, 'DFT (filter bank)'), x = f / s.der.df; else, x = f / s.der.dfDisp; end
                case 'Cycles/sample', x = f / s.p.fs_hz;
            end
        end

        function x = binX(s, k)
            % Plot position of FFT index k in the current frequency range (empty if hidden).
            NFFT = s.der.NFFT;
            switch s.p.sides
                case 'One-sided'
                    if k > NFFT/2, x = []; return, end
                    kk = k;
                case 'Two-sided (centred)'
                    % centred order runs k = -floor(NFFT/2) ... NFFT-1-floor(NFFT/2)
                    kk = k;
                    if k > NFFT - 1 - floor(NFFT/2), kk = k - NFFT; end
                otherwise
                    kk = k;
            end
            x = FFTExplorer.fmap(s, kk * s.der.dfDisp);
        end

        function s = hz(f)
            a = abs(f);
            if a >= 1e6,     s = sprintf('%.6g MHz', f/1e6);
            elseif a >= 1e3, s = sprintf('%.6g kHz', f/1e3);
            else,            s = sprintf('%.6g Hz', f);
            end
        end

        function s = sec(t)
            if t >= 1,        s = sprintf('%.4g s', t);
            elseif t >= 1e-3, s = sprintf('%.4g ms', t*1e3);
            elseif t >= 1e-6, s = sprintf('%.4g \x00B5s', t*1e6);
            else,             s = sprintf('%.4g ns', t*1e9);
            end
        end

        function s = big(n)
            if n >= 1e9,     s = sprintf('%.3g G', n/1e9);
            elseif n >= 1e6, s = sprintf('%.3g M', n/1e6);
            elseif n >= 1e3, s = sprintf('%.3g k', n/1e3);
            else,            s = sprintf('%g', n);
            end
        end

        function s = opsText(sim)
            if sim.ops.pow2
                s = sprintf('%s / %s  (%.0fx fewer)', FFTExplorer.big(sim.der.NFFT^2), FFTExplorer.big(sim.ops.fft), ...
                    sim.der.NFFT^2 / sim.ops.fft);
            else
                s = sprintf('%s / mixed radix (N_FFT not a power of 2)', FFTExplorer.big(sim.der.NFFT^2));
            end
        end

        function sset(h, varargin)
            % set() only the values that changed: re-setting unchanged data still redraws.
            for k = 1:2:numel(varargin)
                if ~isequaln(get(h, varargin{k}), varargin{k+1}), set(h, varargin{k}, varargin{k+1}); end
            end
        end

        function ax = styleAxes(ax)
            hold(ax, 'on');  grid(ax, 'on');  box(ax, 'on');
            ax.FontSize = 10;
            ax.Toolbar.Visible = 'off';
            disableDefaultInteractivity(ax);
        end

        function r = row(L, r, label, comp)
            if ~isempty(label)
                lb = uilabel(L, 'Text', label, 'FontSize', 11);
                lb.Layout.Row = r;  lb.Layout.Column = 1;
                comp.Layout.Row = r;  comp.Layout.Column = [2 3];
            else
                comp.Layout.Row = r;  comp.Layout.Column = [1 3];
            end
            r = r + 1;
        end

        function r = row3(L, r, label, g)
            lb = uilabel(L, 'Text', label, 'FontSize', 11);
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
            g.Layout.Row = r + 1;  g.Layout.Column = [1 3];
            r = r + 2;
        end

        function [sl, ed, g] = sliderPair(L, lim, fmt, edLim, cb, step)
            % Slider (live while dragging, moving in steps) + numeric box (any value).
            g = uigridlayout(L, [2 2], 'RowHeight', {24, '1x'}, 'ColumnWidth', {'1x', 70}, ...
                'Padding', [8 0 0 0], 'ColumnSpacing', 10, 'RowSpacing', 0);
            sl = uislider(g, 'Limits', lim, 'MajorTicks', lim, 'MinorTicks', [], ...
                'Interruptible', 'off', 'BusyAction', 'cancel');
            if ~isempty(step) && isprop(sl, 'Step'), sl.Step = step; end
            sl.MajorTickLabels = arrayfun(@(v) sprintf(fmt, v), lim, 'UniformOutput', false);
            sl.Layout.Row = [1 2];  sl.Layout.Column = 1;
            ed = uieditfield(g, 'numeric', 'Limits', edLim, 'ValueDisplayFormat', fmt, ...
                'ValueChangedFcn', @(s,~) cb(s.Value));
            ed.Layout.Row = 1;  ed.Layout.Column = 2;
            if isempty(step), snap = @(v, s) v;
            else, snap = @(v, s) min(max(round(round(v/step)*step, 10), s.Limits(1)), s.Limits(2)); end
            sl.ValueChangingFcn = @(s,e) FFTExplorer.stepCb(s, snap(e.Value, s), ed, cb, true);
            sl.ValueChangedFcn  = @(s,~) FFTExplorer.stepCb(s, snap(s.Value, s), ed, cb, false);
        end

        function [lo, hi] = fullBand(fs, df, cplx)
            % Full band of a DFT bank on the FFT grid: 0 ... fs/2 (real), -fs/2 ... fs/2 - df (complex)
            if cplx, lo = -fs/2; hi = fs/2 - df; else, lo = 0; hi = fs/2; end
        end

        function stepCb(sl, v, ed, cb, dragging)
            if dragging && abs(v - ed.Value) < 1e-9 * max(1, abs(v)), return, end
            if ~dragging, sl.Value = v; end
            cb(v);
        end

        function r = head(L, r, text)
            lb = uilabel(L, 'Text', text, 'FontWeight', 'bold', 'FontSize', 12, 'FontColor', [0.1 0.3 0.6]);
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
            r = r + 1;
        end
    end
end

function tf = N_pad(s)
tf = s.der.NFFT > s.der.N;
end
