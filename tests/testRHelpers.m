classdef testRHelpers < matlab.unittest.TestCase
%TESTRHELPERS Finding and running R, shared by our toolboxes.
%   Tests that run R are skipped when it is not installed. The Windows branches are
%   tested as text only.
%
%   Shared by our toolboxes: change it in the template, then copy it.

    properties (Constant)
        Variable = "TESTRHELPERS_RSCRIPT"   % not set by anyone
    end

    methods (TestClassSetup)
        function addToolboxPath(testCase)
            % release/installCheck runs a copy of this file with no toolbox folder beside it. The
            % installed toolbox is then the one tested.
            toolboxDir = fullfile(fileparts(mfilename("fullpath")), "..", "toolbox");
            if isfolder(toolboxDir)
                testCase.applyFixture(matlab.unittest.fixtures.PathFixture(toolboxDir));
            end
            testCase.assertNotEmpty(which("monotonicity.internal.findRscript"), "The toolbox is not on the path.");
        end
    end

    methods (Test)
        function testFindSearchesThePathFirst(testCase)
            onPath = folderWith(testCase, "Rscript");
            standard = folderWith(testCase, "Rscript");
            find = @(searchPath, extra) monotonicity.internal.findRscript(testCase.Variable, false, searchPath, extra);
            testCase.verifyEqual(find("/nowhere:" + onPath, standard), fullfile(onPath, "Rscript"));
            testCase.verifyEqual(find("", ["/nowhere" standard]), fullfile(standard, "Rscript"), ...
                "MATLAB opened from the Dock may not see the shell's PATH");
            testCase.verifyEqual(find("", "/nowhere"), "");
        end

        function testFindOnWindows(testCase)
            folder = folderWith(testCase, "Rscript.exe");
            find = @(searchPath, extra) monotonicity.internal.findRscript(testCase.Variable, true, searchPath, extra);
            testCase.verifyEqual(find("C:\nowhere;""" + folder + """", "/nowhere"), fullfile(folder, "Rscript.exe"));
            testCase.verifyEqual(find("", folder), "", "The standard folders are not for Windows");
        end

        function testFindTakesTheOverrideOrFails(testCase)
            folder = folderWith(testCase, "Rscript");
            elsewhere = fullfile(folderWith(testCase, "myR"), "myR");
            override(testCase, elsewhere);
            testCase.verifyEqual(monotonicity.internal.findRscript(testCase.Variable, false, folder, folder), elsewhere);
            override(testCase, "/nowhere/Rscript");
            testCase.verifyEqual(monotonicity.internal.findRscript(testCase.Variable, false, folder, folder), "", ...
                "A set but wrong override must not fall back");
        end

        function testCommandQuotesPaths(testCase)
            testCase.verifyEqual(monotonicity.internal.rscriptCommand("/a b/Rscript", "/it's/s.R", false), ...
                "'/a b/Rscript' '/it'\''s/s.R' 2>&1");
            testCase.verifyEqual(monotonicity.internal.rscriptCommand("C:\a b\Rscript.exe", "C:\s.R", true), ...
                "call ""C:\a b\Rscript.exe"" ""C:\s.R"" 2>&1");
        end

        function testRunPassesNumbersBothWays(testCase)
            assumeR(testCase);
            matrix = [pi 1/3; -1e-300 1e300; NaN Inf];
            lastDigits = 4*eps;   % R on an Apple chip has no long double and rounds as it reads
            source = [
                "d <- read.csv(""d1.csv"", header = FALSE); e <- read.csv(""other.csv"", header = FALSE)"
                "f <- function(v) sprintf(""%.17g"", v)"
                "write.csv(data.frame(a = f(d$V1), b = f(d$V2), e = e$V1), ""result.csv"", row.names = FALSE, quote = FALSE)"
                ];
            [result, message] = run(testCase, source, struct("d1", matrix, "other", [1; 2; 3]), "stats");
            testCase.verifyEqual([result.a result.b result.e], [matrix [1; 2; 3]], "RelTol", lastDigits);
            testCase.verifyEqual(message, "");
        end

        function testRunReadsAColumnOfNAAsNaN(testCase)
            assumeR(testCase);
            source = "write.csv(data.frame(a = c(NA, NA), s = c(""x"", NA)), ""result.csv"", row.names = FALSE)";
            result = run(testCase, source, struct(), strings(1, 0));
            testCase.verifyEqual(result.a, [NaN; NaN]);
            testCase.verifyEqual(result.s, ["x"; missing]);
        end

        function testRunLeavesNothingBehind(testCase)
            assumeR(testCase);
            source = "write.csv(data.frame(folder = getwd()), ""result.csv"", row.names = FALSE)";
            result = run(testCase, source, struct("d1", 1), strings(1, 0));
            testCase.verifyFalse(isfolder(result.folder));
        end

        function testNoR(testCase)
            override(testCase, "/nowhere/Rscript");
            verifyGivesUp(testCase, "", strings(1, 0), "NoR", testCase.Variable);
        end

        function testMissingPackage(testCase)
            assumeR(testCase);
            verifyGivesUp(testCase, "stop('not reached')", ["stats" "noSuchPackage"], "NoRPackage", "no package noSuchPackage");
        end

        function testRStops(testCase)
            assumeR(testCase);
            verifyGivesUp(testCase, "stop('my reason 100%')", strings(1, 0), "RFailed", "my reason 100%");
        end

        function testNoResultFile(testCase)
            assumeR(testCase);
            verifyGivesUp(testCase, "x <- 1", strings(1, 0), "RFailed", "result.csv");
        end

        function testWindowsWarning(testCase)
            override(testCase, "/nowhere/Rscript");
            call = @() monotonicity.internal.runRScript("", struct(), strings(1, 0), "myFunction", testCase.Variable, true);
            testCase.verifyWarning(call, "myFunction:RUntestedWindows");
        end
    end
end

function [result, message] = run(testCase, source, inputs, packages)
[result, message] = monotonicity.internal.runRScript(source, inputs, packages, "myFunction", testCase.Variable);
end

function verifyGivesUp(testCase, source, packages, id, partOfMessage)
% The named warning, no result, and a message that says why.
call = @() run(testCase, source, struct(), packages);
[result, message] = testCase.verifyWarning(call, "myFunction:" + id);
testCase.verifyEmpty(result);
testCase.verifySubstring(message, partOfMessage);
end

function assumeR(testCase)
testCase.assumeNotEqual(monotonicity.internal.findRscript(testCase.Variable), "", "R is not installed.");
end

function override(testCase, exe)
testCase.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture(testCase.Variable, exe));
end

function folder = folderWith(testCase, file)
% A temporary folder that holds one empty file.
fixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
folder = string(fixture.Folder);
writelines("", fullfile(folder, file));
end
