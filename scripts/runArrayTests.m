% runArrayTests  Run the Array Pattern Explorer tests; summary -> out/array_tests.txt
here = fileparts(mfilename('fullpath')); root = fullfile(here, '..');
run(fullfile(root, 'setupPaths.m'));
suite = [matlab.unittest.TestSuite.fromFile(fullfile(root,'tests','ArrayCoreTest.m')), ...
         matlab.unittest.TestSuite.fromFile(fullfile(root,'tests','ArrayAppSmokeTest.m'))];
runner = matlab.unittest.TestRunner.withTextOutput('Verbosity', 3);
res = runner.run(suite);
fid = fopen(fullfile(root,'out','array_tests.txt'),'w');
for k = 1:numel(res)
    fprintf(fid, '%-55s %s %.2fs\n', res(k).Name, string(res(k).Passed), res(k).Duration);
    if res(k).Failed
        for d = 1:numel(res(k).Details.DiagnosticRecord)
            fprintf(fid, '%s\n', res(k).Details.DiagnosticRecord(d).Report);
        end
    end
end
fprintf(fid, 'TOTAL %d passed of %d\n', nnz([res.Passed]), numel(res));
fclose(fid);
