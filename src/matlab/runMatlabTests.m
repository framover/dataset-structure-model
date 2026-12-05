function results = runMatlabTests()
%runMatlabTests Run the MATLAB reader's test suite from anywhere
%
%   results = runMatlabTests() adds src/matlab to the path, runs every test
%   in src/matlab/tests and prints the summary. It fails when any test
%   fails, and when a *Test.m file in that folder contributes no test to
%   the suite.

    thisDir = fileparts(mfilename("fullpath"));
    testDir = fullfile(thisDir, "tests");
    addpath(thisDir);
    addpath(testDir);
    suite = matlab.unittest.TestSuite.fromFolder(testDir);
    assertEveryTestFileIsCollected(testDir, suite)
    results = run(suite);
    disp(table(results))
    assertSuccess(results)
end

function assertEveryTestFileIsCollected(testDir, suite)
%assertEveryTestFileIsCollected Fail when a test file is missing from the suite
%
%   TestSuite.fromFolder leaves out a file it cannot parse and only warns,
%   so the remaining tests can pass while a whole test class never ran.

    testFiles = dir(fullfile(testDir, "*Test.m"));
    expectedClasses = erase(string({testFiles.name}), ".m");
    collectedClasses = unique(extractBefore(string({suite.Name}), "/"));
    missingClasses = setdiff(expectedClasses, collectedClasses);
    if ~isempty(missingClasses)
        error("dsm:tests:TestFileNotCollected", ...
            "No test was collected from: %s. Run checkcode on each file; " + ...
            "a file that does not parse is left out of the suite.", ...
            join(missingClasses + ".m", ", "))
    end
end
