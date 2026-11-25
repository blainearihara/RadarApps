% runMfeTests  Matched-Filter Explorer test suite; summary -> out/mfe_tests.txt
root = fullfile(fileparts(mfilename('fullpath')), '..');
names = {'CoreFilterTest','WaveformTest','EclipseTest','SnrDopplerCodeTest','AppSmokeTest'};
logf = fullfile(root, 'out', 'mfe_tests.txt'); if isfile(logf), delete(logf); end
for k = 1:numel(names)
    r = runtests(fullfile(root, 'tests', [names{k} '.m']));
    fid = fopen(logf, 'a');
    fprintf(fid, '%-20s %d/%d passed\n', names{k}, nnz([r.Passed]), numel(r));
    for j = find([r.Failed]), fprintf(fid, '  FAIL %s\n%s\n', r(j).Name, r(j).Details.DiagnosticRecord(1).Report); end
    fclose(fid);
end
