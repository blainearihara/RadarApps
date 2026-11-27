% profArrayRender  Time each plot's redraw in the Array Pattern Explorer (headless).
fid = fopen(fullfile(fileparts(mfilename("fullpath")), "..", "out", "prof.txt"), "w");
app = ArrayPatternExplorer('Visible', 'off'); drawnow;
H = app.H; r = app.result(); 
S3 = app.Surf3D;
X = findobj(H.ax3, 'Type', 'surface');
ms = @(f) timeOne(f);
fprintf(fid,'surface ZData jiggle   %6.1f ms\n', timeOne(@(k) set(X, 'ZData', X.ZData*(1+1e-3*k))));
fprintf(fid,'surface CData jiggle   %6.1f ms\n', timeOne(@(k) set(X, 'CData', X.CData+1e-3*k)));
fprintf(fid,'Surf3D.update          %6.1f ms\n', timeOne(@(k) S3.update(r.az, r.el, r.D_dbi + 0.01*k, 50)));
fprintf(fid,'uv image               %6.1f ms\n', timeOne(@(k) set(H.uvIm, 'CData', r.uv.D_dbi + 0.01*k)));
fprintf(fid,'cuts (3 lines)         %6.1f ms\n', timeOne(@(k) set(H.cutAz.tot, 'YData', r.cut.az.tot_db + 0.01*k)));
fprintf(fid,'geometry scatter       %6.1f ms\n', timeOne(@(k) set(H.geoSc, 'CData', rand(64,1))));
fprintf(fid,'table                  %6.1f ms\n', timeOne(@(k) set(app.C.table, 'Data', [app.C.table.Data(:,1), repmat({sprintf('%d',k)}, size(app.C.table.Data,1), 1)])));
fprintf(fid,'title                  %6.1f ms\n', timeOne(@(k) set(H.ax3.Title, 'String', sprintf('t %d', k))));
fprintf(fid,'full steer             %6.1f ms\n', app.timeSteer(-10:2:10));
app.close(); fclose(fid);
function ms = timeOne(f)
drawnow; t = tic;
for k = 1:5, f(k); drawnow; end
ms = 1e3 * toc(t) / 5;
end
