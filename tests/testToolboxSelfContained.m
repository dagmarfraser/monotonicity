classdef testToolboxSelfContained < matlab.unittest.TestCase
%TESTTOOLBOXSELFCONTAINED Verifies the toolbox has no hidden path dependencies.
%
% Toolbox: monotonicity
%
% Deliberately separate from testFindMonotonicSegments.m, which may add
% other project paths for its own source-comparison purposes. This class
% adds ONLY the toolbox directory to a freshly restored default path and
% confirms the public function still resolves and runs correctly -- see
% docs/README_MakingToolboxes_v002.md ("Self-containment is not proven by
% tests that add convenience paths").

    properties (Constant)
        ToolboxDir = fullfile(fileparts(mfilename("fullpath")), "..", "toolbox")
    end

    methods (Test)
        function testCoreFunctionWorksWithOnlyToolboxOnPath(testCase)
            originalPath = path();
            testCase.addTeardown(@() path(originalPath));
            restoredefaultpath();
            rehash();
            addpath(testCase.ToolboxDir);

            testCase.verifyEqual(exist("findMonotonicSegments", "file"), 2);

            % SigmaY path
            x = linspace(0, 10, 40);
            y = sin(x);
            sigmaY = 0.05 * ones(size(x));
            segments = findMonotonicSegments(x, y, "SigmaY", sigmaY);
            testCase.verifyClass(segments, "struct");
            testCase.verifyTrue(isfield(segments, "rise") && isfield(segments, "fall"));
            testCase.verifyGreaterThan(numel(segments.rise) + numel(segments.fall), 0);

            % YReplicates convenience path -- no Statistics and Machine
            % Learning Toolbox dependency required for this (std is base
            % MATLAB), confirmed by this test running with only the
            % toolbox directory on path. Both methods.
            rng(1);
            yReps = sin(x) + 0.05 * randn(15, numel(x));
            yMean = mean(yReps, 1);
            segments2 = findMonotonicSegments(x, yMean, "YReplicates", yReps);
            testCase.verifyClass(segments2, "struct");
            testCase.verifyGreaterThan(numel(segments2.rise) + numel(segments2.fall), 0);
            segments3 = findMonotonicSegments(x, yMean, "YReplicates", yReps, "Method", "legacy");
            testCase.verifyGreaterThan(numel(segments3.rise) + numel(segments3.fall), 0);
        end
    end
end
