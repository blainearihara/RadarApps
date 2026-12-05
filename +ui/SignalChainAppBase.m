classdef (Abstract) SignalChainAppBase < ui.TeachingAppBase
    %SIGNALCHAINAPPBASE  Layout and schema-driven controls shared by the signal-chain apps
    %   (Doppler Filter Explorer first; beamforming next). Layout (Blaine 2026-11-28):
    %
    %     +-------------------------------------------------------------------------+
    %     | top bar: scene time, stage switches, plot dimension / scale / unit, ... |
    %     +--------------+------------------------------+---------------------------+
    %     | left column  | main figures: one "view" at a time, e.g.                 |
    %     | (accordion   |   scene: scenario (3-D ENU), or the range-Doppler map    |
    %     |  of panels,  |   or the pulse, or the antenna patterns                  |
    %     |  with sub-   +----------------------------------------------------------+
    %     |  panels)     | tabs: cuts of the data (matched-filter, Doppler, ...)    |
    %     +--------------+----------------------------------------------------------+
    %
    %   Each accordion section names the view it belongs to; the sections of the visible view are
    %   highlighted. Opening a section no longer switches the main figures (Blaine 2026-12-05: the
    %   figures stay put while panels are browsed; the Main figures toggle picks the view). Sections can hold collapsible sub-panels (e.g. Ownship, Target k).
    %   Every parameter control is built from the parameter schema: a slider that snaps to the
    %   schema's step (discrete, Blaine 2026-11-28) plus a box that takes any allowed value.
    %   Distance controls follow the global distance unit (km / nmi).
    %   Axis limits are held: they only grow as data needs more room, so plots stay put while
    %   sliders move; rescalePlots() fits them again (Blaine 2026-11-29).
    %   Subclasses implement onControl(key, valueSI, dragging), schemaRows(isTarget) and the
    %   TeachingAppBase methods; they may override derivedValue, onSubOpened and onViewShown.

    properties (SetAccess = protected)
        C = struct()      % named controls
        H = struct()      % plot handles
        L = struct()      % layout containers: top, left, main, views, bottom
        Spec = struct()   % control specs by key: parameter name, or 't<k>_<field>' for target k
        LaidOut = false   % a hidden figure is laid out by its first exportapp
        Shown = struct()  % value each control currently shows (skips graphics calls when unchanged)
        ActiveView = 'scene'                                   % view shown in the main row
        Sec = struct('btn', {}, 'row', {}, 'title', {}, 'view', {})   % accordion sections
        Held = struct()   % held (grow-only) axis limits, by plot key
        DistU = 1000      % metres per displayed distance unit (1000 km, 1852 nmi)
        DistName = 'km'
        Dragging = ''     % key of the slider being dragged: the UI owns its thumb until release
    end

    methods
        function snapshot(app, pngPath)
            % A hidden uifigure is laid out only when first exported, after the axes have been
            % captured; export once to a scratch file so the real snapshot is laid out.
            if ~app.LaidOut && strcmp(app.Figure.Visible, 'off')
                tmp = [tempname '.png'];
                exportapp(app.Figure, tmp);
                delete(tmp);
            end
            app.LaidOut = true;
            snapshot@ui.TeachingAppBase(app, pngPath);
        end
    end

    methods (Abstract, Access = protected)
        onControl(app, key, valueSI, dragging)
        S = schemaRows(app, isTarget)
    end

    methods (Access = protected)
        % ------------------------------------------------------------------ frame
        function buildFrame(app, title, vis)
            fig = uifigure('Name', title, 'Position', [30 30 1720 1000], 'Visible', vis);
            app.Figure = fig;
            G = uigridlayout(fig, [2 1], 'RowHeight', {66, '1x'}, 'Padding', [6 6 6 6], 'RowSpacing', 6);
            app.L.top = uigridlayout(G, [1 1], 'Padding', [4 2 4 2]);
            B = uigridlayout(G, [1 2], 'ColumnWidth', {400, '1x'}, 'Padding', [0 0 0 0], 'ColumnSpacing', 6);
            app.L.left = uigridlayout(B, [1 1], 'RowHeight', {0}, 'RowSpacing', 2, 'Padding', [2 2 2 2], ...
                'Scrollable', 'on');
            app.L.left.UserData = 0;                      % rows used so far
            R = uigridlayout(B, [2 1], 'RowHeight', {'1.35x', '1x'}, 'Padding', [0 0 0 0], 'RowSpacing', 6);
            app.L.main = uigridlayout(R, [1 1], 'Padding', [0 0 0 0]);
            M = app.addView('scene');                     % each main figure its own view, full width
            app.L.scene = uipanel(M, 'Title', 'Scenario');
            M.Visible = 'on';
            app.L.map = uipanel(app.addView('rdm'), 'Title', 'Processed datacube (range-Doppler map)');
            app.L.bottom = uitabgroup(R);
        end

        function g = addView(app, name)
            % A set of main figures sharing the main row; one view is visible at a time.
            g = uigridlayout(app.L.main, [1 1], 'Padding', [0 0 0 0], 'Visible', 'off');
            g.Layout.Row = 1;  g.Layout.Column = 1;
            app.L.views.(name) = g;
        end

        function showView(app, name)
            f = fieldnames(app.L.views);
            for k = 1:numel(f)
                ui.SignalChainAppBase.sset(app.L.views.(f{k}), 'Visible', strcmp(f{k}, name));
            end
            app.ActiveView = name;
            for k = 1:numel(app.Sec)          % highlight the sections that belong to this view
                if strcmp(app.Sec(k).view, name), c = [0.78 0.86 0.97]; else, c = [0.92 0.93 0.95]; end
                ui.SignalChainAppBase.sset(app.Sec(k).btn, 'BackgroundColor', c);
            end
            app.onViewShown(name);
        end

        function onViewShown(~, ~)
            % Hook: subclasses redraw a view's stale figures when it is shown.
        end

        function onSubOpened(~, ~)
            % Hook: a sub-panel with this tag was opened.
        end

        function v = derivedValue(~, key) %#ok<STOUT>
            % Hook: value (SI) shown by a control that is not a stored parameter.
            error('ui:noValue', 'No value for control "%s"', key);
        end

        % ------------------------------------------------------------------ accordion
        function G = addSection(app, title, expanded, vname)
            % Accordion section in the left column: a header button and a content grid
            % (3 columns: label | slider | box). Clicking the header folds the content; opening
            % it shows the section's view in the main row.
            if nargin < 4, vname = ''; end
            Lf = app.L.left;
            r = Lf.UserData;
            rh = Lf.RowHeight;  if r == 0, rh = {}; end
            if expanded, h = 'fit'; else, h = 0; end
            Lf.RowHeight = [rh, {28, h}];
            Lf.UserData = r + 2;
            btn = uibutton(Lf, 'Text', '', 'FontWeight', 'bold', 'FontSize', 12, ...
                'HorizontalAlignment', 'left', 'BackgroundColor', [0.90 0.93 0.97]);
            btn.Layout.Row = r + 1;
            G = uigridlayout(Lf, [1 3], 'ColumnWidth', {132, '1x', 74}, 'RowHeight', {0}, ...
                'RowSpacing', 2, 'ColumnSpacing', 6, 'Padding', [6 4 4 6]);
            G.Layout.Row = r + 2;
            G.UserData = 0;
            ui.SignalChainAppBase.setHeader(btn, title, expanded);
            btn.ButtonPushedFcn = @(b, ~) app.toggleSection(b, r + 2, title, vname);
            app.Sec(end+1) = struct('btn', btn, 'row', r + 2, 'title', title, 'view', vname);
        end

        function toggleSection(app, btn, row, title, ~)
            rh = app.L.left.RowHeight;
            open = ~isequal(rh{row}, 'fit');
            if open, rh{row} = 'fit'; else, rh{row} = 0; end
            app.L.left.RowHeight = rh;
            ui.SignalChainAppBase.setHeader(btn, title, open);
        end

        function sub = addSubSection(app, G, title, expanded, tag, color)
            % Collapsible sub-panel inside a section (e.g. Ownship, Target k): a header button and
            % its own content grid. sub.grid takes controls like a section grid.
            if nargin < 6, color = [0.15 0.3 0.6]; end
            r = ui.SignalChainAppBase.nextRows(G, {26, 0});
            btn = uibutton(G, 'Text', '', 'FontWeight', 'bold', 'FontSize', 11, 'HorizontalAlignment', 'left', ...
                'FontColor', color, 'BackgroundColor', 0.85 + 0.15 * color);
            btn.Layout.Row = r;  btn.Layout.Column = [1 3];
            g = uigridlayout(G, [1 3], 'ColumnWidth', {124, '1x', 70}, 'RowHeight', {0}, ...
                'RowSpacing', 2, 'ColumnSpacing', 6, 'Padding', [10 4 0 4]);
            g.Layout.Row = r + 1;  g.Layout.Column = [1 3];
            g.UserData = 0;
            sub = struct('btn', btn, 'grid', g, 'parent', G, 'row', r + 1, 'title', title, 'tag', tag);
            btn.ButtonPushedFcn = @(~, ~) app.toggleSub(sub);
            app.setSubOpen(sub, expanded);
        end

        function toggleSub(app, sub)
            open = ~isequal(sub.parent.RowHeight{sub.row}, 'fit');
            app.setSubOpen(sub, open);
            if open, app.onSubOpened(sub.tag); end
        end

        function setSubOpen(~, sub, open)
            rh = sub.parent.RowHeight;
            if open, rh{sub.row} = 'fit'; else, rh{sub.row} = 0; end
            sub.parent.RowHeight = rh;
            ui.SignalChainAppBase.setHeader(sub.btn, sub.title, open);
        end

        function setSubShown(~, sub, show, open)
            % Show or hide a whole sub-panel (header and content).
            rh = sub.parent.RowHeight;
            rh0 = rh;
            rh{sub.row - 1} = 26 * show;
            if show && open, rh{sub.row} = 'fit'; elseif ~show, rh{sub.row} = 0; end
            if ~isequal(rh, rh0), sub.parent.RowHeight = rh; end   % re-layout only on a change
            ui.SignalChainAppBase.sset(sub.btn, 'Visible', show);
            if show, ui.SignalChainAppBase.setHeader(sub.btn, sub.title, isequal(rh{sub.row}, 'fit')); end
        end

        % ------------------------------------------------------------------ controls
        function [sl, ed] = addSlider(app, G, name, label, o)
            % Slider (discrete steps) + box for parameter `name`, shown in units of o.scale (SI
            % per display unit). o fields (all optional): scale, fmt, lim (slider, display
            % units), box (box limits), step (display units), target (k = target k, 0 = none),
            % row (struct min/max/step/desc instead of the schema row, for derived values),
            % dist (true: scale follows the distance unit; '%s' in the label becomes the unit),
            % tip.
            if nargin < 5, o = struct(); end
            o = ui.SignalChainAppBase.defaults(o, struct('scale', 1, 'fmt', '%.4g', 'target', 0, ...
                'tip', '', 'dist', false));
            if isfield(o, 'row')
                s = o.row;
            else
                S = app.schemaRows(o.target > 0);
                s = S(strcmp({S.name}, name));
            end
            if ~isfield(o, 'lim'), o.lim = [s.min s.max] / o.scale; end
            if ~isfield(o, 'box'), o.box = [s.min s.max] / o.scale; end
            if ~isfield(o, 'step'), o.step = s.step / o.scale; end
            if isempty(o.tip), o.tip = s.desc; end
            r = ui.SignalChainAppBase.nextRows(G, {16, 38});
            lb = uilabel(G, 'Text', strrep(label, '%s', app.DistName), 'FontSize', 11, 'Tooltip', o.tip);   % no sprintf: '(%)' labels
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
            sl = uislider(G, 'Limits', o.lim, 'MajorTicks', o.lim, 'MinorTicks', [], ...
                'MajorTickLabels', {sprintf(o.fmt, o.lim(1)), sprintf(o.fmt, o.lim(2))}, ...
                'Interruptible', 'off', 'BusyAction', 'cancel', 'Tooltip', o.tip, 'FontSize', 9);
            if isprop(sl, 'Step'), sl.Step = o.step; end
            sl.Layout.Row = r + 1;  sl.Layout.Column = [1 2];
            ed = uieditfield(G, 'numeric', 'Limits', o.box, 'ValueDisplayFormat', o.fmt, 'Tooltip', o.tip, ...
                'FontSize', 11);
            ed.Layout.Row = r + 1;  ed.Layout.Column = 3;
            key = ui.SignalChainAppBase.keyOf(name, o.target);
            sl.ValueChangingFcn = @(~, e) app.onSlider(key, e.Value, true);
            sl.ValueChangedFcn  = @(h, ~) app.onSlider(key, h.Value, false);
            ed.ValueChangedFcn  = @(h, ~) app.onBox(key, h.Value);
            spec = struct('name', name, 'kind', 'slider', 'target', o.target, 'scale', o.scale, ...
                'lim', o.lim, 'box', o.box, 'step', o.step, 'fmt', o.fmt, 'sl', sl, 'ed', ed, 'lbl', lb, ...
                'label', label, 'dist', o.dist, 'derived', isfield(o, 'row'));
            if o.dist                                          % remember the SI bounds
                spec.siLim = o.lim * o.scale;  spec.siBox = o.box * o.scale;  spec.siStep = o.step * o.scale;
            end
            app.Spec.(key) = spec;
            if o.dist && app.DistU ~= o.scale, app.applyDistUnit(key); end
        end

        function dd = addDropdown(app, G, name, label, items, data, o)
            if nargin < 7, o = struct(); end
            o = ui.SignalChainAppBase.defaults(o, struct('target', 0, 'tip', ''));
            if isempty(o.tip)
                S = app.schemaRows(o.target > 0);  o.tip = S(strcmp({S.name}, name)).desc;
            end
            r = ui.SignalChainAppBase.nextRows(G, {24});
            lb = uilabel(G, 'Text', label, 'FontSize', 11, 'Tooltip', o.tip);
            lb.Layout.Row = r;  lb.Layout.Column = 1;
            dd = uidropdown(G, 'Items', items, 'ItemsData', data, 'Tooltip', o.tip, 'FontSize', 11);
            dd.Layout.Row = r;  dd.Layout.Column = [2 3];
            key = ui.SignalChainAppBase.keyOf(name, o.target);
            dd.ValueChangedFcn = @(h, ~) app.onControl(key, h.Value, false);
            app.Spec.(key) = struct('name', name, 'kind', 'dropdown', 'target', o.target, 'scale', 1, ...
                'lim', [], 'box', [], 'step', [], 'fmt', '', 'sl', dd, 'ed', [], 'lbl', lb, 'label', label, ...
                'dist', false, 'derived', false);
        end

        function cb = addCheck(app, G, name, text, tip)
            if nargin < 5
                S = app.schemaRows(false);  tip = S(strcmp({S.name}, name)).desc;
            end
            r = ui.SignalChainAppBase.nextRows(G, {22});
            cb = uicheckbox(G, 'Text', text, 'Tooltip', tip, 'FontSize', 11);
            cb.Layout.Row = r;  cb.Layout.Column = [1 3];
            cb.ValueChangedFcn = @(h, ~) app.onControl(name, h.Value, false);
            app.Spec.(name) = struct('name', name, 'kind', 'check', 'target', 0, 'scale', 1, ...
                'lim', [], 'box', [], 'step', [], 'fmt', '', 'sl', cb, 'ed', [], 'lbl', [], 'label', text, ...
                'dist', false, 'derived', false);
        end

        function lb = addReadout(~, G, nLines)
            % Multi-line read-out label spanning the section width.
            r = ui.SignalChainAppBase.nextRows(G, {15*nLines + 4});
            lb = uilabel(G, 'Text', '', 'FontSize', 10.5, 'VerticalAlignment', 'top', ...
                'FontColor', [0.15 0.15 0.35]);                % explicit line breaks; WordWrap is slow
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
        end

        function lb = addSubhead(~, G, text)
            r = ui.SignalChainAppBase.nextRows(G, {20});
            lb = uilabel(G, 'Text', text, 'FontWeight', 'bold', 'FontSize', 11, 'FontColor', [0.1 0.3 0.6]);
            lb.Layout.Row = r;  lb.Layout.Column = [1 3];
        end

        function g = addRowGrid(~, G, widths)
            % A row holding several small components (buttons etc.), returns its grid.
            r = ui.SignalChainAppBase.nextRows(G, {26});
            g = uigridlayout(G, [1 numel(widths)], 'ColumnWidth', widths, 'Padding', [0 0 0 0], ...
                'ColumnSpacing', 6);
            g.Layout.Row = r;  g.Layout.Column = [1 3];
        end

        function ed = addNumberBox(~, G, label, lim, fmt, cb, tip)
            % A labelled numeric box on one row (e.g. a value linked to a slider).
            r = ui.SignalChainAppBase.nextRows(G, {24});
            lb = uilabel(G, 'Text', label, 'FontSize', 11, 'Tooltip', tip);
            lb.Layout.Row = r;  lb.Layout.Column = 1;
            ed = uieditfield(G, 'numeric', 'Limits', lim, 'ValueDisplayFormat', fmt, 'Tooltip', tip, ...
                'FontSize', 11, 'ValueChangedFcn', @(h, ~) cb(h.Value));
            ed.Layout.Row = r;  ed.Layout.Column = [2 3];
        end

        function onSlider(app, key, v, dragging)
            s = app.Spec.(key);
            v = ui.SignalChainAppBase.snapTo(v, s.lim, s.step);
            if dragging && abs(v * s.scale - app.currentValue(key)) <= 1e-12 * max(1, abs(v * s.scale))
                return
            end
            if ~dragging, s.sl.Value = v; app.Dragging = ''; else, app.Dragging = key; end
            s.ed.Value = v;
            app.forget(key);
            app.onControl(key, v * s.scale, dragging);
        end

        function onBox(app, key, v)
            app.forget(key);
            app.onControl(key, v * app.Spec.(key).scale, false);
        end

        function forget(app, key)
            % Re-sync this control after the change (it may be snapped or rejected).
            if isfield(app.Shown, key), app.Shown = rmfield(app.Shown, key); end
        end

        function v = currentValue(app, key)
            s = app.Spec.(key);
            if s.derived
                v = app.derivedValue(key);
            elseif s.target > 0
                v = app.P.targets(s.target).(s.name);
            else
                v = app.P.(s.name);
            end
        end

        function syncControls(app)
            % Put every control at the value in app.P (only touching what changed).
            keys = fieldnames(app.Spec);
            K = numel(app.P.targets);
            for i = 1:numel(keys)
                s = app.Spec.(keys{i});
                if s.target > K, continue, end
                v = app.currentValue(keys{i});
                if isfield(app.Shown, keys{i}) && isequal(app.Shown.(keys{i}), v), continue, end
                app.Shown.(keys{i}) = v;
                switch s.kind
                    case 'slider'
                        d = v / s.scale;
                        ui.SignalChainAppBase.sset(s.ed, 'Value', min(max(d, s.box(1)), s.box(2)));
                        % Leave the thumb alone while it is dragged, and when it is already there
                        % up to rounding (km <-> nmi conversions differ in the last bits): setting
                        % Value during a drag stops the drag (Blaine 2026-11-30, nmi range slider).
                        d = min(max(d, s.lim(1)), s.lim(2));
                        if ~strcmp(keys{i}, app.Dragging) && abs(s.sl.Value - d) > 1e-9 * max(1, abs(d))
                            s.sl.Value = d;
                        end
                    otherwise
                        ui.SignalChainAppBase.sset(s.sl, 'Value', v);
                end
            end
        end

        function setEnable(app, keys, on)
            for i = 1:numel(keys)
                s = app.Spec.(keys{i});
                ui.SignalChainAppBase.sset(s.sl, 'Enable', on);
                if ~isempty(s.ed), ui.SignalChainAppBase.sset(s.ed, 'Enable', on); end
            end
        end

        function setDistUnit(app, name)
            % Global distance unit: every distance control re-scales; plots read app.DistU.
            if strcmp(name, 'nmi'), app.DistU = 1852; else, app.DistU = 1000; end
            app.DistName = name;
            keys = fieldnames(app.Spec);
            for i = 1:numel(keys)
                if app.Spec.(keys{i}).dist, app.applyDistUnit(keys{i}); end
            end
        end

        function applyDistUnit(app, key)
            % Round step and limits in display units: in nmi the converted step (100 m = 0.0539957
            % nmi) and limits are not round, and such a slider locked in the UI (Blaine 2026-12-01).
            s = app.Spec.(key);  du = app.DistU;
            st = ui.SignalChainAppBase.niceStep(s.siStep / du);
            s.scale = du;  s.step = st;  s.box = s.siBox / du;
            s.lim = round([ceil(s.siLim(1) / du / st - 1e-9), floor(s.siLim(2) / du / st + 1e-9)] * st, 10) + 0;   % + 0: no '-0.0' tick label
            set(s.sl, 'Limits', s.lim, 'MajorTicks', s.lim, ...
                'MajorTickLabels', {sprintf(s.fmt, s.lim(1)), sprintf(s.fmt, s.lim(2))});
            if isprop(s.sl, 'Step'), s.sl.Step = s.step; end
            s.ed.Limits = s.box;
            s.lbl.Text = strrep(s.label, '%s', app.DistName);
            app.Spec.(key) = s;
            app.forget(key);
        end

        % ------------------------------------------------------------------ held axis limits
        function holdLim(app, ax, key, nx, ny, nz)
            % Grow-only limits: the axes keep their scale while sliders move and only widen when
            % the data needs more room. A user zoom is kept until the limits have to grow.
            if nargin < 6, nz = []; end
            tol = @(a, b) any(abs(a - b) > 1e-9 * max(1, max(abs(b))));
            if isfield(app.Held, key)
                o = app.Held.(key);
                gx = [min(o.x(1), nx(1)), max(o.x(2), nx(2))];
                gy = [min(o.y(1), ny(1)), max(o.y(2), ny(2))];
                if isempty(nz), gz = []; else, gz = [min(o.z(1), nz(1)), max(o.z(2), nz(2))]; end
                grew = ~isequal(gx, o.x) || ~isequal(gy, o.y) || ~isequal(gz, o.z);
                zoomed = ~grew && (tol(ax.XLim, o.x) || tol(ax.YLim, o.y));
            else
                gx = nx;  gy = ny;  gz = nz;  zoomed = false;
            end
            if ~zoomed
                ax.XLim = gx;  ax.YLim = gy;
                if ~isempty(gz), ax.ZLim = gz; end
            end
            app.Held.(key) = struct('x', gx, 'y', gy, 'z', gz);
        end

        function holdCLim(app, ax, key, lo, hi)
            k = ['c_' key];
            if isfield(app.Held, k), o = app.Held.(k); lo = min(lo, o(1)); hi = max(hi, o(2)); end
            app.Held.(k) = [lo hi];
            ui.SignalChainAppBase.sset(ax, 'CLim', [lo hi]);
        end

        function releaseHeld(app)
            app.Held = struct();
        end
    end

    methods (Static)
        function sset(h, varargin)
            % set() only the values that changed: re-setting unchanged data still redraws.
            for k = 1:2:numel(varargin)
                if ~isequaln(get(h, varargin{k}), varargin{k+1}), set(h, varargin{k}, varargin{k+1}); end
            end
        end

        function ax = styleAxes(ax)
            % Every plot: hold, box, grid and minor grid on, zoom/pan/rotate left enabled
            % (Blaine 2026-11-29).
            hold(ax, 'on');  box(ax, 'on');
            set(ax, 'XGrid', 'on', 'YGrid', 'on', 'ZGrid', 'on', ...
                'XMinorGrid', 'on', 'YMinorGrid', 'on', 'ZMinorGrid', 'on');
            ax.FontSize = 10;
            ax.Layer = 'top';
        end

        function v = snapTo(v, lim, step)
            % Nearest slider stop lim(1) + k*step, inside the limits.
            v = lim(1) + round((v - lim(1)) / step) * step;
            v = min(max(round(v, 10), lim(1)), lim(2));
        end

        function key = keyOf(name, k)
            if k > 0, key = sprintf('t%d_%s', k, name); else, key = name; end
        end

        function r = nextRows(G, heights)
            % Append rows of the given heights to grid G; return the first new row index.
            used = G.UserData;
            rh = G.RowHeight;  if used == 0, rh = {}; end
            G.RowHeight = [rh, heights];
            G.UserData = used + numel(heights);
            r = used + 1;
        end

        function o = defaults(o, d)
            f = fieldnames(d);
            for k = 1:numel(f)
                if ~isfield(o, f{k}), o.(f{k}) = d.(f{k}); end
            end
        end

        function setHeader(btn, title, open)
            if open, btn.Text = [char(9662) '  ' title]; else, btn.Text = [char(9656) '  ' title]; end
        end

        function s = niceStep(v)
            % Nearest 1, 2 or 5 x 10^k (a round slider step in display units).
            e = 10^floor(log10(v));  m = v / e;
            c = [1 2 5 10];  [~, i] = min(abs(log(m ./ c)));
            s = round(c(i) * e, 12);
        end

        function v = niceUp(v)
            % Round up to 1, 2 or 5 x 10^k (for held linear limits).
            if v <= 0, v = 1; return, end
            e = 10^floor(log10(v));  m = v / e;
            if m <= 1, m = 1; elseif m <= 2, m = 2; elseif m <= 5, m = 5; else, m = 10; end
            v = m * e;
        end
    end
end
