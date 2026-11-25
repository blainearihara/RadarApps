classdef PatternSurface3D < handle
    %PATTERNSURFACE3D 3D radiation-pattern surface in the Phased Array
    %System Toolbox style (as drawn by pattern(...) / Sensor Array Analyzer).
    %
    %   h = ui.PatternSurface3D(ax);   % build once
    %   h.update(az, el, D_db, dynRange_db, cbLabel);  % then only update data
    %
    %   Look (measured from the toolbox's own figure, see
    %   scripts/probeToolboxPattern.m):
    %     surface   FaceColor interp, EdgeColor none, parula(256)
    %     material  FaceLighting gouraud, Ambient 0.3, Diffuse 0.8,
    %               Specular 0, BackFaceLighting unlit  -> matte finish
    %     light     one infinite white light at [0.0712 0.6836 0.7264]
    %               (fixed in world coordinates: up and toward +y)
    %     view      [135 20], orthographic, axes hidden, equal aspect
    %     radius    r = D_dB - (peak - dynamic range), clipped at 0
    %     axes      x, y, z lines from the origin labelled "x / Az 0 / El 0",
    %               "y / Az 90 / El 0", "z / Az 0 / El 90"; an az/el arrow
    %               pair near the end of the x axis
    %   update() only rewrites XData/YData/ZData/CData and moves the axis
    %   decorations, so it is fast enough for slider-driven updates.
    %
    %   Lighting = 'baked' (default): the toolbox's lighting model is
    %   evaluated here, per vertex, and written into true-colour CData:
    %       colour = parula(dB) * (Ambient 0.3 + Diffuse 0.8 * max(0, n.L))
    %   with outward vertex normals n and the same fixed light direction L,
    %   then drawn unlit. This is what the renderer's gouraud model computes
    %   for these settings (no specular term), but it costs ~35 ms per frame
    %   instead of tens of seconds on machines where MATLAB's lit-surface
    %   path is slow. Lighting = 'native' uses a real light object instead.

    properties (SetAccess = private)
        Lighting = 'baked'   % 'baked' | 'native'
        Ax
        Surf
        Light
        Colorbar
        AxisLines      % 3 lines: x, y, z
        AxisLabels     % 3 texts
        ArrowLines     % 2 lines: el (up), az (toward +y)
        ArrowHeads     % 2 patches
        ArrowLabels    % 2 texts: 'el', 'az'
    end

    properties (Constant)
        TextColor = [0.13 0.13 0.13]
        LightPos  = [0.0712386691196212 0.683611104815416 0.726361417887206]
    end

    methods
        function h = PatternSurface3D(ax, lighting)
            if nargin >= 2, h.Lighting = lighting; end
            h.Ax = ax;
            h.AxisLines = gobjects(1,3); h.AxisLabels = gobjects(1,3);
            h.ArrowLines = gobjects(1,2); h.ArrowHeads = gobjects(1,2); h.ArrowLabels = gobjects(1,2);
            hold(ax, 'on');
            h.Surf = surf(ax, nan(2), nan(2), nan(2), nan(2), ...
                'FaceColor', 'interp', 'EdgeColor', 'none', ...
                'FaceLighting', 'gouraud', 'AmbientStrength', 0.3, ...
                'DiffuseStrength', 0.8, 'SpecularStrength', 0, ...
                'SpecularExponent', 10, 'SpecularColorReflectance', 1, ...
                'BackFaceLighting', 'unlit', 'CDataMapping', 'scaled', ...
                'PickableParts', 'none');
            c = h.TextColor;
            lw = [1.5 1.5 1.5];
            for k = 1:3
                h.AxisLines(k) = line(ax, [0 0], [0 0], [0 0], 'Color', c, 'LineWidth', lw(k), 'PickableParts', 'none');
            end
            txt = {{'x','Az 0','El 0'}, {'y','Az 90','El 0'}, {'z','Az 0','El 90'}};
            for k = 1:3
                h.AxisLabels(k) = text(ax, 0, 0, 0, txt{k}, 'Color', c, 'FontSize', 10, ...
                    'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', 'PickableParts', 'none');
            end
            for k = 1:2
                h.ArrowLines(k) = line(ax, [0 0], [0 0], [0 0], 'Color', c, 'LineWidth', 2, 'PickableParts', 'none');
                h.ArrowHeads(k) = patch(ax, 'Vertices', zeros(3), 'Faces', [1 2 3], ...
                    'FaceColor', [0 0 0], 'EdgeColor', c, 'FaceLighting', 'none', 'PickableParts', 'none');
            end
            h.ArrowLabels(1) = text(ax, 0, 0, 0, 'el', 'Color', c, 'FontSize', 10, 'VerticalAlignment', 'middle');
            h.ArrowLabels(2) = text(ax, 0, 0, 0, 'az', 'Color', c, 'FontSize', 10, 'VerticalAlignment', 'middle');
            hold(ax, 'off');
            colormap(ax, parula(256));
            axis(ax, 'off');
            ax.DataAspectRatio = [1 1 1];
            ax.Projection = 'orthographic';
            view(ax, 135, 20);
            if strcmp(h.Lighting, 'native')
                h.Light = light(ax, 'Style', 'infinite', 'Position', h.LightPos, 'Color', [1 1 1]);
            else
                h.Surf.FaceLighting = 'none';      % shading is baked into CData
            end
            h.Colorbar = colorbar(ax, 'eastoutside');
            h.Colorbar.Label.String = 'Directivity (dBi)';
            h.Colorbar.Label.FontSize = 10;
        end

        function update(h, az_deg, el_deg, D_db, dynRange_db, cbLabel)
            %UPDATE Redraw for a new pattern. az (1 x Naz), el (Nel x 1),
            %D_db (Nel x Naz).
            if nargin >= 6 && ~strcmp(h.Colorbar.Label.String, cbLabel)
                h.Colorbar.Label.String = cbLabel;
            end
            top = max(D_db(:));
            lo = top - dynRange_db;
            r = max(D_db - lo, 0);
            ce = cosd(el_deg(:)); se = sind(el_deg(:));
            ca = cosd(az_deg(:)'); sa = sind(az_deg(:)');
            X = r .* (ce * ca); Y = r .* (ce * sa); Z = r .* (se * ones(size(ca)));
            C = max(D_db, lo);
            if strcmp(h.Lighting, 'native')
                set(h.Surf, 'XData', X, 'YData', Y, 'ZData', Z, 'CData', C);
            else
                set(h.Surf, 'XData', X, 'YData', Y, 'ZData', Z, 'CData', h.bake(X, Y, Z, C, lo, top));
            end
            h.Ax.CLim = [lo top];          % the colorbar still maps dB -> parula
            h.placeAxes(max(X(:)), max(abs(Y(:))), max(abs(Z(:))), dynRange_db);
        end
    end

    methods (Access = private)
        function rgb = bake(h, X, Y, Z, C, lo, top)
            % Per-vertex gouraud shading, as the renderer would do it.
            cm = h.Ax.Colormap;
            n = size(cm, 1);
            idx = 1 + round((C - lo) / max(top - lo, eps) * (n - 1));
            idx = min(max(idx, 1), n);
            [nx, ny, nz] = surfnorm(X, Y, Z);
            % the pattern surface is star-shaped about the origin, so the
            % outward normal has a positive dot product with the position
            sg = sign(nx.*X + ny.*Y + nz.*Z); sg(sg == 0) = 1;
            L = h.LightPos;
            ndl = sg .* (nx*L(1) + ny*L(2) + nz*L(3));
            ndl(~isfinite(ndl)) = 0;
            shade = 0.3 + 0.8 * max(ndl, 0);       % AmbientStrength + DiffuseStrength*(n.L)
            rgb = zeros([size(C) 3]);
            for k = 1:3
                ck = cm(:, k);
                rgb(:, :, k) = min(ck(idx) .* shade, 1);
            end
        end

        function placeAxes(h, mx, my, mz, R)
            % Axis-line lengths follow the toolbox: 1.2 x the data extent
            % on y and z, 1.44 x on x (room for the az/el arrows), with a
            % floor so a lopsided pattern still shows every axis.
            fl = 0.3 * R;
            Lx = 1.44 * max(mx, fl); Ly = 1.2 * max(my, fl); Lz = 1.2 * max(mz, fl);
            set(h.AxisLines(1), 'XData', [0 Lx], 'YData', [0 0], 'ZData', [0 0]);
            set(h.AxisLines(2), 'XData', [0 0], 'YData', [0 Ly], 'ZData', [0 0]);
            set(h.AxisLines(3), 'XData', [0 0], 'YData', [0 0], 'ZData', [0 Lz]);
            h.AxisLabels(1).Position = [1.2*Lx 0 0];
            h.AxisLabels(2).Position = [0 1.15*Ly 0];
            h.AxisLabels(3).Position = [0 0 1.15*Lz];
            xa = 0.95 * Lx; s = 0.25 * Lx / 1.44;          % arrow base and length
            hw = 0.104 * s; hb = 0.747 * s;               % head half-width, head base
            set(h.ArrowLines(1), 'XData', [xa xa], 'YData', [0 0], 'ZData', [0 s]);
            set(h.ArrowLines(2), 'XData', [xa xa], 'YData', [0 s], 'ZData', [0 0]);
            h.ArrowHeads(1).Vertices = [xa 0 s; xa -hw hb; xa hw hb];
            h.ArrowHeads(2).Vertices = [xa s 0; xa-hw hb 0; xa+hw hb 0];
            h.ArrowLabels(1).Position = [xa 0 1.2*s];
            h.ArrowLabels(2).Position = [xa 1.1*s 0];
            % axis limits exactly as the toolbox frames its figure
            h.Ax.XLim = [min(0, min(h.Surf.XData(:))) Lx];
            % y/z get extra room so the axis labels are not clipped by the
            % colorbar (the toolbox's figure clips the y label slightly)
            h.Ax.YLim = [min(h.Surf.YData(:)) 1.45*Ly];
            h.Ax.ZLim = [min(h.Surf.ZData(:)) 1.3*Lz];
        end
    end
end
