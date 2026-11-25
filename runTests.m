%RUNTESTS  Run every matlab.unittest test in tests/ and print the numbers.
%   From the project root:  runTests
%   Headless:  matlab -batch "runTests"   (nonzero exit if anything fails)
root = setupPaths();
import matlab.unittest.TestRunner
import matlab.unittest.TestSuite
suite  = TestSuite.fromFolder(fullfile(root, 'tests'));
% fromFolder only warns when a test file fails to load; treat that as a failure.
files   = dir(fullfile(root, 'tests', '*Test.m'));
loaded  = unique(extractBefore({suite.Name}, '/'));
missing = setdiff(erase({files.name}, '.m'), loaded);
if ~isempty(missing)
    error('runTests:excluded', 'Test files failed to load: %s', strjoin(missing, ', '));
end
runner = TestRunner.withTextOutput('OutputDetail', matlab.unittest.Verbosity.Concise);
res    = runner.run(suite);
disp(table(res));
fprintf('==== %d passed, %d failed, %d incomplete (%.1f s)\n', nnz([res.Passed]), ...
    nnz([res.Failed]), nnz([res.Incomplete]), sum([res.Duration]));
if any([res.Failed]) || any([res.Incomplete])
    error('runTests:failed', 'Some tests failed.');
end
