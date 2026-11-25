classdef (Abstract) TeachingAppBase < handle
    %TEACHINGAPPBASE  Shared scaffolding for the radar teaching-app series.
    %   Subclasses build a uifigure UI and implement applyParams / updateLag / clampLag.
    %   Public API used by tests and scripts (no clicking needed):
    %     app.setParam(name, value)   app.setParams(struct)   app.setLag(lag_s)
    %     app.snapshot(pngPath)       app.close()             ms = app.timeLagUpdates(lags_s)
    %   Pattern: parameter changes recompute everything expensive once into app.Cache;
    %   lag changes only index cached arrays and update XData/YData of existing handles.

    properties (SetAccess = protected)
        Figure                 % uifigure
        P                      % current, validated parameter struct
        Cache = struct()       % expensive results for the current P
        Lag_s = 0              % current output lag tau (s)
        Headless = false       % true when built with 'Visible','off': errors are rethrown
    end

    methods
        function setParam(obj, name, value)
            s = struct();
            s.(name) = value;
            obj.setParams(s);
        end

        function setParams(obj, s)
            newP = obj.P;
            f = fieldnames(s);
            for k = 1:numel(f), newP.(f{k}) = s.(f{k}); end
            obj.applyParams(newP, f);
        end

        function setLag(obj, lag_s)
            obj.Lag_s = obj.clampLag(lag_s);
            obj.updateLag();
        end

        function snapshot(obj, pngPath)
            % exportapp captures the whole app incl. controls; it also works for hidden
            % figures, where exportgraphics(ax) returns a blank image.
            d = fileparts(pngPath);
            if ~isempty(d) && ~isfolder(d), mkdir(d); end
            drawnow;
            exportapp(obj.Figure, pngPath);
        end

        function ms = timeLagUpdates(obj, lags_s)
            % Average wall time per lag update, including rendering (ms).
            drawnow;
            t = tic;
            for k = 1:numel(lags_s)
                obj.setLag(lags_s(k));
                drawnow limitrate
            end
            drawnow;
            ms = 1e3 * toc(t) / numel(lags_s);
        end

        function close(obj)
            if ~isempty(obj.Figure) && isvalid(obj.Figure), delete(obj.Figure); end
        end

        function delete(obj)
            obj.close();
        end
    end

    methods (Abstract, Access = protected)
        applyParams(obj, newP, changed)
        updateLag(obj)
        lag_s = clampLag(obj, lag_s)
    end

    methods (Access = protected)
        function reportError(obj, ME)
            if obj.Headless
                rethrow(ME);
            else
                uialert(obj.Figure, ME.message, 'Invalid setting');
            end
        end
    end

    methods (Static)
        function [V, F] = rectPatch(x0, x1, y0, y1)
            % Vertices/Faces for n axis-aligned rectangles [x0(k) x1(k)] x [y0 y1] (one patch).
            n = numel(x0);
            V = zeros(4*n, 2);
            for k = 1:n
                V(4*k-3:4*k, :) = [x0(k) y0; x1(k) y0; x1(k) y1; x0(k) y1];
            end
            F = reshape(1:4*n, 4, []).';
            if n == 0, F = zeros(0, 4); end
        end
    end
end
