classdef (Abstract) SignalChainAppBase < ui.TeachingAppBase
    %SIGNALCHAINAPPBASE  Layout and schema-driven controls shared by the signal-chain apps
    %   (Doppler Filter Explorer first; beamforming next). Layout (Blaine 2026-11-28):
    %
    %     +-------------------------------------------------------------------------+
    %     | top bar: carrier fc / wavelength, scene time, stage switches, view, ... |
    %     +--------------+------------------------------+---------------------------+
    %     | left column  | main figures: one "view" at a time, e.g.                 |
    %     | (accordion   |   scene: scenario (3-D ENU) | processed datacube map     |
    %     |  of panels)  |   or the pulse, or the antenna patterns                  |
    %     |              +----------------------------------------------------------+
    %     |              | tabs: cuts of the data (matched-filter, Doppler, ...)    |
    %     +--------------+----------------------------------------------------------+
    %
    %   Each accordion section names the view it belongs to: opening a section shows its view
    %   (Blaine 2026-11-29: Simulation/Kinematics -> scene, Waveform/Signal processing -> pulse,
    %   Antenna -> antenna patterns).
    %   Every parameter control is built from the parameter schema: a slider that snaps to the
    %   schema's step (discrete, Blaine 2026-11-28) plus a box that takes any allowed value.
    %   Subclasses implement onControl(key, valueSI, dragging) and the TeachingAppBase methods.

    properties (SetAccess = protected)
        C = struct()      % named controls
        H = struct()      % plot handles
        L = struct()      % layout containers: top, left, scene, map, bottom
        Spec = struct()   % control specs, keyed by parameter name ('t_' prefix = target field)
        LaidOut = false   % a hidden figure is laid out by its first exportapp
        Shown = struct()  % value each control currently shows (skips graphics calls when unchanged)
        ActiveView = 'scene'                                   % view shown in the main row
        Sec = struct('btn', {}, 'row', {}, 'title', {}, 'view', {})   % accordion sections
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
            M = app.addView('scene');
            M.ColumnWidth = {'1x', '1.15x'};  M.ColumnSpacing = 6;
            app.L.scene = uipanel(M, 'Title', 'Scenario');
            app.L.map = uipanel(M, 'Title', 'Processed datacube');
            M.Visible = 'on';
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

        function toggleSection(app, btn, row, title, vname)
            rh = app.L.left.RowHeight;
            open = ~isequal(rh{row}, 'fit');
            if open, rh{row} = 'fit'; else, rh{row} = 0; end
            app.L.left.RowHeight = rh;
            ui.SignalChainAppBase.setHeader(btn, title, open);
            if open && ~isempty(vname), app.showView(vname); end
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

        % ------------------------------------------------------------------ controls
        function [sl, ed] = addSlider(app, G, name, label, o)
            % Slider (discrete steps) + box for parameter `name`, displayed in units of o.scale
            % (SI per display unit). o fields (all optional): scale, fmt, lim (slider, display
            % units), box (box limits), step (display units), target (true = p.targets field),
            % tip.
            if nargin < 5, o = struct(); end
            o = ui.SignalChainAppBase.defaults(o, struct('scale', 1, 'fmt', '%.4g', 'target', false, 'tip', ''));
            S = app.schemaRows(o.target);
            s = S(strcmp({S.name}, name));
            if ~isfield(o, 'lim'), o.lim = [s.min s.max] / o.scale; end
            if ~isfield(o, 'box'), o.box = [s.min s.max] / o.scale; end
            if ~isfield(o, 'step'), o.step = s.step / o.scale; end
            if isempty(o.tip), o.tip = s.desc; end
            r = ui.SignalChainAppBase.nextRows(G, {16, 38});
            lb = uilabel(G, 'Text', label, 'FontSize', 11, 'Tooltip', o.tip);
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
            snap = @(v) ui.SignalChainAppBase.snapTo(v, o.lim, o.step);
            sl.ValueChangingFcn = @(~, e) app.onSlider(key, snap(e.Value), true);
            sl.ValueChangedFcn  = @(h, ~) app.onSlider(key, snap(h.Value), false);
            ed.ValueChangedFcn  = @(h, ~) app.onControl(key, h.Value * o.scale, false);
            app.Spec.(key) = struct('name', name, 'kind', 'slider', 'target', o.target, 'scale', o.scale, ...
                'lim', o.lim, 'sl', sl, 'ed', ed, 'lbl', lb);
        end

        function dd = addDropdown(app, G, name, label, items, data, o)
            if nargin < 7, o = struct(); end
            o = ui.SignalChainAppBase.defaults(o, struct('target', false, 'tip', ''));
            if isempty(o.tip)
                S = app.schemaRows(o.target);  o.tip = S(strcmp({S.name}, name)).desc;
            end
            r = ui.SignalChainAppBase.nextRows(G, {24});
            lb = uilabel(G, 'Text', label, 'FontSize', 11, 'Tooltip', o.tip);
            lb.Layout.Row = r;  lb.Layout.Column = 1;
            dd = uidropdown(G, 'Items', items, 'ItemsData', data, 'Tooltip', o.tip, 'FontSize', 11);
            dd.Layout.Row = r;  dd.Layout.Column = [2 3];
            key = ui.SignalChainAppBase.keyOf(name, o.target);
            dd.ValueChangedFcn = @(h, ~) app.onControl(key, h.Value, false);
            app.Spec.(key) = struct('name', name, 'kind', 'dropdown', 'target', o.target, 'scale', 1, ...
                'lim', [], 'sl', dd, 'ed', [], 'lbl', lb);
        end

        function cb = addCheck(app, G, name, text, tip)
            if nargin < 5
                S = app.schemaRows(false);  tip = S(strcmp({S.name}, name)).desc;
            end
            r = ui.SignalChainAppBase.nextRows(G, {22});
            cb = uicheckbox(G, 'Text', text, 'Tooltip', tip, 'FontSize', 11);
            cb.Layout.Row = r;  cb.Layout.Column = [1 3];
            cb.ValueChangedFcn = @(h, ~) app.onControl(name, h.Value, false);
            app.Spec.(name) = struct('name', name, 'kind', 'check', 'target', false, 'scale', 1, ...
                'lim', [], 'sl', cb, 'ed', [], 'lbl', []);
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

        function onSlider(app, key, v, dragging)
            s = app.Spec.(key);
            if dragging && abs(v * s.scale - app.currentValue(key)) <= 1e-12 * max(1, abs(v * s.scale))
                return
            end
            if ~dragging, s.sl.Value = v; end
            s.ed.Value = v;
            app.Shown = rmfield(app.Shown, intersect(fieldnames(app.Shown), {key}));   % re-sync after
            app.onControl(key, v * s.scale, dragging);
        end

        function v = currentValue(app, key)
            s = app.Spec.(key);
            if s.target
                v = app.P.targets(app.selectedTarget()).(s.name);
            else
                v = app.P.(s.name);
            end
        end

        function k = selectedTarget(~)
            k = 1;
        end

        function syncControls(app)
            % Put every control at the value in app.P (only touching what changed).
            keys = fieldnames(app.Spec);
            K = numel(app.P.targets);
            for i = 1:numel(keys)
                s = app.Spec.(keys{i});
                if s.target
                    on = K > 0;
                    ui.SignalChainAppBase.sset(s.sl, 'Enable', on);
                    if ~isempty(s.ed), ui.SignalChainAppBase.sset(s.ed, 'Enable', on); end
                    if ~on, continue, end
                end
                v = app.currentValue(keys{i});
                if isfield(app.Shown, keys{i}) && isequal(app.Shown.(keys{i}), v), continue, end
                app.Shown.(keys{i}) = v;
                switch s.kind
                    case 'slider'
                        d = v / s.scale;
                        ui.SignalChainAppBase.sset(s.ed, 'Value', d);
                        ui.SignalChainAppBase.sset(s.sl, 'Value', min(max(d, s.lim(1)), s.lim(2)));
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

        function key = keyOf(name, isTarget)
            if isTarget, key = ['t_' name]; else, key = name; end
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
    end
end
