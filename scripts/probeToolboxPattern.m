% probeToolboxPattern  Record exactly how the Phased Array System Toolbox
fid=fopen(fullfile(fileparts(mfilename("fullpath")),"..","out","probe.log"),"w"); cleanupObj=onCleanup(@() fclose(fid));
% draws its 3D pattern (used to match the Array Pattern Explorer's look).
fc=300e6; lam=physconst('LightSpeed')/fc;
ura=phased.URA('Size',[8 8],'ElementSpacing',[lam/2 lam/2], ...
    'Element',phased.CosineAntennaElement('CosinePower',[2 2]),'ArrayNormal','x');
f=figure('Visible','off','Position',[100 100 800 600]);
w=steervec(getElementPosition(ura)/lam,[-30;0]);
pattern(ura,fc,'Type','directivity','Weights',w);
a=findall(f,'Type','axes');
ln=findall(f,'Type','line'); for k=1:numel(ln), fprintf(fid,'line X%s Y%s Z%s\n',mat2str(ln(k).XData,3),mat2str(ln(k).YData,3),mat2str(ln(k).ZData,3)); end
p=findall(f,'Type','patch'); for k=1:numel(p), fprintf(fid,'patch\n'); fprintf(fid,'%s\n',mat2str(p(k).Vertices,3)); end
cb=findall(f,'Type','colorbar'); fprintf(fid,'ncb %d\n',numel(cb));
if ~isempty(cb), fprintf(fid,'cb label "%s" loc %s pos %s\n',cb.Label.String,cb.Location,mat2str(cb.Position,3)); end
tx=findall(f,'Type','text'); for k=1:numel(tx), fprintf(fid,'"%s" HA %s VA %s col %s\n',strjoin(cellstr(tx(k).String),'|'),tx(k).HorizontalAlignment,tx(k).VerticalAlignment,mat2str(tx(k).Color,2)); end
fprintf(fid,'axpos %s xlim %s ylim %s zlim %s\n',mat2str(a.Position,3),mat2str(a.XLim,3),mat2str(a.YLim,3),mat2str(a.ZLim,3));
fprintf(fid,'title "%s"\n',strjoin(cellstr(a.Title.String),'|'));
cp=a.CameraPosition-a.CameraTarget; fprintf(fid,'camdir %s\n',mat2str(cp/norm(cp),3));
L=findall(f,'Type','light'); fprintf(fid,'light %s\n',mat2str(L.Position,4));
s=findobj(f,'Type','surface'); X=s.XData;Y=s.YData;Z=s.ZData;C=s.CData; %#ok<NASGU>
save(fullfile(fileparts(mfilename('fullpath')),'..','out','tbx_pattern.mat'),'X','Y','Z','C');
close(f);
