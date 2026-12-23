classdef testInputValidation < matlab.unittest.TestCase
%TESTINPUTVALIDATION Bad input to findMonotonicSegments must fail loudly.
%
% Toolbox: monotonicity
% Up to v1.0.0 each of these inputs was accepted without an error or a
% warning (or, for empty input, raised an unrelated error).

    methods (TestClassSetup)
        function addToolboxPath(testCase)
            % release/installCheck runs a copy of this file with no toolbox folder beside it. The
            % installed toolbox is then the one tested.
            toolboxDir = fullfile(fileparts(mfilename("fullpath")), "..", "toolbox");
            if isfolder(toolboxDir)
                testCase.applyFixture(matlab.unittest.fixtures.PathFixture(toolboxDir));
            end
            testCase.assertNotEmpty(which("findMonotonicSegments"), "The monotonicity toolbox is not on the path.");
        end
    end

    properties (TestParameter)
        badCall = struct( ...
            "unsortedX",        {{fliplr(1:10), 1:10, {"SigmaY", ones(1,10)}, "XNotStrictlyIncreasing"}}, ...
            "duplicateX",       {{[1:5 5:9], 1:10, {"SigmaY", ones(1,10)}, "XNotStrictlyIncreasing"}}, ...
            "nanX",             {{[1:4 NaN 6:10], 1:10, {"SigmaY", ones(1,10)}, "NonFiniteX"}}, ...
            "infX",             {{[1:9 Inf], 1:10, {"SigmaY", ones(1,10)}, "NonFiniteX"}}, ...
            "infY",             {{1:10, [1:9 Inf], {"SigmaY", ones(1,10)}, "InvalidY"}}, ...
            "complexY",         {{1:10, (1:10)+1i, {"SigmaY", ones(1,10)}, "InvalidY"}}, ...
            "negativeSigma",    {{1:10, 1:10, {"SigmaY", [ones(1,9) -1]}, "InvalidSigmaY"}}, ...
            "infSigma",         {{1:10, 1:10, {"SigmaY", [ones(1,9) Inf]}, "InvalidSigmaY"}}, ...
            "allNaNSigma",      {{1:10, 1:10, {"SigmaY", nan(1,10)}, "TooFewPoints"}}, ...
            "oneReplicate",     {{1:10, 1:10, {"YReplicates", 1:10}, "TooFewReplicates"}}, ...
            "infReplicate",     {{1:10, 1:10, {"YReplicates", [1:10; 1:9 Inf]}, "InvalidYReplicates"}}, ...
            "emptyInput",       {{[], [], {"SigmaY", []}, "TooFewPoints"}}, ...
            "onePoint",         {{1, 1, {"SigmaY", 1}, "TooFewPoints"}}, ...
            "nanSmoothWidth",   {{1:10, 1:10, {"SigmaY", ones(1,10), "Method", "legacy", "SmoothWidth", NaN}, "InvalidWidth"}}, ...
            "nanMinSegWidth",   {{1:10, 1:10, {"SigmaY", ones(1,10), "Method", "legacy", "MinSegWidth", NaN}, "InvalidWidth"}}, ...
            "negSmoothWidth",   {{1:10, 1:10, {"SigmaY", ones(1,10), "Method", "legacy", "SmoothWidth", -5}, "InvalidWidth"}}, ...
            "negMinSegWidth",   {{1:10, 1:10, {"SigmaY", ones(1,10), "Method", "legacy", "MinSegWidth", -5}, "InvalidWidth"}}, ...
            "legacySetting",    {{1:10, 1:10, {"SigmaY", ones(1,10), "SlopeTol", 0.05}, "SettingOfOtherMethod"}}, ...
            "alphaWithLegacy",  {{1:10, 1:10, {"SigmaY", ones(1,10), "Method", "legacy", "Alpha", 0.05}, "SettingOfOtherMethod"}}, ...
            "medianOfDraws",    {{1:3, [2 2 2], {"YReplicates", [1 1 1; 2 2 2; 6 6 6]}, "NotMeanOfDraws"}})
    end

    methods (Test)
        function testBadInputErrors(testCase, badCall)
            [x, y, args, id] = badCall{:};
            testCase.verifyError(@() findMonotonicSegments(x, y, args{:}), ...
                "findMonotonicSegments:" + id);
        end

        function testNaNInYStillMeansMissing(testCase)
            y = 1:20;
            y(7) = NaN;
            s = findMonotonicSegments(1:20, y, "Method", "legacy", "SigmaY", 0.1*ones(1,20));
            testCase.verifyNotEmpty(s.rise);
        end

        function testColumnWithOneFiniteReplicateIsMissingNotNoiseless(testCase)
            % v1.0.0 gave such a column SD 0, i.e. zero tolerance there.
            x = 1:20;
            reps = [x; x + 0.1; x - 0.1];
            reps(2:3, 10) = NaN;
            y = x;
            y(10) = 8;        % a drop that SD = 0 would act on
            s = findMonotonicSegments(x, y, "Method", "legacy", "YReplicates", reps);
            testCase.verifyEqual(numel(s.rise), 1);
            testCase.verifyEqual([s.rise.x(1) s.rise.x(end)], [1 20]);
            testCase.verifyFalse(ismember(10, s.rise.x));
        end
    end
end
