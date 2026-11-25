function root = setupPaths()
%SETUPPATHS  Put the project root (for +core, +ui), ref/ and apps/ on the MATLAB path.
%   root = setupPaths() returns the project root folder.
root = fileparts(mfilename('fullpath'));
addpath(root, fullfile(root, 'ref'));
d = fullfile(root, 'apps');
if isfolder(d), addpath(d); end
end
