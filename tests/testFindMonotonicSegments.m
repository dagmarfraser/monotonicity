classdef testFindMonotonicSegments < matlab.unittest.TestCase
%TESTFINDMONOTONICSEGMENTS Unit tests for the legacy method of findMonotonicSegments.m.
%
% Toolbox: monotonicity
% Covers: known synthetic ground-truth cases (the same two cases used to
% cross-validate the source algorithm against R's Hall & Heckman
% implementation in the originating project, reproduced here against the
% PUBLIC API specifically, not just the internal function), error paths,
% SigmaY with YReplicates, TrimToleranceK=0 degenerate case, output
% field structure, falling-segment orientation convention, and R
% cross-validation (gated on Rscript + the MonotonicityTest package
% actually being available, matching the mantel toolbox's own
% CompareR-gating pattern).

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

    methods (Test)
        function testMonotonicCaseFindsFullDomainSegment(testCase)
            % Genuinely monotonic curve: one segment should span (close to)
            % the whole domain. Noise SD deliberately kept well below the
            % true function's own per-step increment (slope=0.4 * grid
            % spacing~0.03 ~= 0.0125 per step) -- a noise level comparable
            % to or exceeding the per-step signal makes even a genuinely
            % monotonic median curve legitimately fragment, which is
            % correct algorithm behaviour, not a bug, but makes for an
            % unreliable, flaky unit test if the noise level isn't chosen
            % with that in mind.
            rng(2026);
            x = linspace(0, 0.75, 25);
            trueFn = @(xx) 0.4 * xx;
            yReps = trueFn(x) + 0.005 * randn(20, numel(x));
            yMed = median(yReps, 1);

            segments = findMonotonicSegments(x, yMed, "Method", "legacy", "YReplicates", yReps);
            testCase.verifyEqual(numel(segments.rise), 1);
            testCase.verifyEmpty(segments.fall);
            testCase.verifyLessThan(segments.rise(1).x(1), 0.05, ...
                "Rise segment should start near the domain's own start");
            testCase.verifyGreaterThan(segments.rise(1).x(end), 0.70, ...
                "Rise segment should extend nearly to the domain's own end");
        end

        function testNonMonotonicCaseSplitsAtTruePeak(testCase)
            % Curve with a real reversal at x=0.40: must NOT merge across
            % it into one long monotonic run.
            rng(2026);
            x = linspace(0, 0.75, 25);
            trueFn = @(xx) -(xx - 0.40) .^ 2 + 0.16;
            yReps = trueFn(x) + 0.03 * randn(20, numel(x));
            yMed = median(yReps, 1);

            segments = findMonotonicSegments(x, yMed, "Method", "legacy", "YReplicates", yReps);
            testCase.verifyNotEmpty(segments.rise);
            testCase.verifyLessThan(segments.rise(1).x(end), 0.45, ...
                "Rise segment must not extend past the true peak at x=0.40");
        end

        function testBothNoiseInputsError(testCase)
            draws = (1:10) + [-1; 1];
            for method = ["multiscale" "legacy"]
                testCase.verifyError(@() findMonotonicSegments(1:10, 1:10, "Method", method, ...
                    "SigmaY", ones(1, 10), "YReplicates", draws), "findMonotonicSegments:TwoNoiseInputs");
            end
        end

        function testToleranceFollowsSigmaY(testCase)
            % A fall of 0.5 from x = 9 to x = 10 cuts the rise when the noise is small, not when it is large.
            x = 0:1:20;
            y = x;
            y(11) = y(11) - 1.5;
            small = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", 0.1*ones(size(x)));
            testCase.verifyLessThan(small.rise(1).x(end), 10);
            large = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", 100*ones(size(x)));
            testCase.verifyGreaterThan(large.rise(1).x(end), 15);
        end

        function testInvertibleIsACheckInLegacyToo(testCase)
            % The same dip, inside the tolerance: the segment runs through it, in both directions.
            x = 0:1:20;
            y = x;
            y(11) = y(11) - 1.5;
            sigma = ones(size(x));
            up = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sigma);
            testCase.verifyEqual([up.rise.invertible], false);
            down = findMonotonicSegments(x, -y, "Method", "legacy", "SigmaY", sigma);
            testCase.verifyEqual([down.fall.invertible], false);
            clean = findMonotonicSegments(x, -x, "Method", "legacy", "SigmaY", sigma);
            testCase.verifyEqual([clean.fall.invertible], true);
        end

        function testMissingNoiseInfoErrors(testCase)
            x = 1:10;
            y = 1:10;
            testCase.verifyError(@() findMonotonicSegments(x, y), ...
                "findMonotonicSegments:NoNoiseInfo");
        end

        function testSizeMismatchErrors(testCase)
            testCase.verifyError(@() findMonotonicSegments(1:10, 1:9, "SigmaY", 0.1*ones(1,10)), ...
                "findMonotonicSegments:SizeMismatch");
            testCase.verifyError(@() findMonotonicSegments(1:10, 1:10, "SigmaY", 0.1*ones(1,5)), ...
                "findMonotonicSegments:SigmaYSizeMismatch");
            testCase.verifyError(@() findMonotonicSegments(1:10, 1:10, "YReplicates", ones(5,7)), ...
                "findMonotonicSegments:YReplicatesSizeMismatch");
        end

        function testTrimToleranceZeroRecoversZeroToleranceTrim(testCase)
            % A genuine dip -- base slope is 1/step, so subtracting more
            % than 1.0 at one point guarantees an actual decrease. Net
            % decrease kept to 0.5 (clear margin either side of the K=1,
            % sigma=1 threshold of 1.0 used below -- a net decrease of
            % exactly 1.0 would land ON that boundary, since the trim
            % condition uses <=, and was caught doing exactly that on the
            % first version of this test).
            x = 0:1:20;
            y = double(x);
            y(11) = y(11) - 1.5;
            sigmaY = 1 * ones(size(x));

            segZeroTol = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sigmaY, "TrimToleranceK", 0);
            segTolerant = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sigmaY, "TrimToleranceK", 1);

            testCase.verifyLessThan(segZeroTol.rise(1).x(end), 10, ...
                "Zero tolerance should truncate right at the dip");
            testCase.verifyGreaterThan(segTolerant.rise(1).x(end), 15, ...
                "Noise-tolerant trim should see past a noise-scale dip");
        end

        function testOutputFieldStructure(testCase)
            x = linspace(0, 5, 15);
            y = x .^ 2;  % monotonic rising, not linear
            sigmaY = 0.1 * ones(size(x));
            segments = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sigmaY);

            testCase.verifyTrue(isfield(segments, "rise"));
            testCase.verifyTrue(isfield(segments, "fall"));
            testCase.verifyNotEmpty(segments.rise);
            seg = segments.rise(1);
            for fld = ["x", "y", "n", "meanSlope", "invertible"]
                testCase.verifyTrue(isfield(seg, fld), sprintf("Missing field: %s", fld));
            end
            testCase.verifyEqual(seg.n, numel(seg.x));
            testCase.verifyEqual(seg.n, numel(seg.y));
            testCase.verifyTrue(seg.invertible);
            testCase.verifyGreaterThan(seg.meanSlope, 0);
        end

        function testFallingSegmentOrientationConvention(testCase)
            % Documented convention: falling segments have x in
            % DESCENDING order and y in ASCENDING order (both walked
            % backward together) -- verified directly, not assumed from
            % the docstring alone.
            x = linspace(0, 10, 20);
            y = -x;  % falls all the way
            sigmaY = 0.1 * ones(size(x));
            segments = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sigmaY);

            testCase.verifyEmpty(segments.rise);
            testCase.verifyNotEmpty(segments.fall);
            seg = segments.fall(1);
            testCase.verifyTrue(issorted(seg.x, "descend"), ...
                "A falling segment's x should be in descending order per documented convention");
            testCase.verifyTrue(issorted(seg.y, "ascend"), ...
                "A falling segment's y should be in ascending order per documented convention");
            testCase.verifyLessThan(seg.meanSlope, 0);
        end

        function testRCrossValidationAgainstPublicAPI(testCase)
            % A line and a peak: R's MonotonicityTest (Hall & Heckman, 2000) should reject
            % monotonicity for the peak only, and the legacy method should find the whole line
            % and stop near the peak. Skipped without R and that package.
            variable = "MONOTONICITY_RSCRIPT";
            testCase.assumeTrue(monotonicity.internal.findRscript(variable) ~= "", "Rscript not found.");

            rng(2026);
            cases = struct( ...
                "name", {"CaseA_monotonic", "CaseB_nonmonotonic"}, ...
                "fn", {@(xx) 0.4 * xx, @(xx) -(xx - 0.40) .^ 2 + 0.16});
            noiseSD = 0.03;
            expectedMonotonic = [true, false];

            inputs = struct();
            for c = 1:numel(cases)
                xR = sort(rand(300, 1) * 0.75);
                inputs.(cases(c).name) = [xR, cases(c).fn(xR) + noiseSD * randn(size(xR))];
            end
            source = [
                "p <- sapply(c('CaseA_monotonic', 'CaseB_nonmonotonic'), function(name) {"
                "  d <- read.csv(paste0(name, '.csv'), header = FALSE)"
                "  MonotonicityTest::monotonicity_test(d$V1, d$V2, boot_num = 200, seed = 2026)$p"
                "})"
                "write.csv(data.frame(p = p), 'result.csv', row.names = FALSE)"
                ];
            lastwarn("", "");
            result = monotonicity.internal.runRScript(source, inputs, "MonotonicityTest", ...
                "testFindMonotonicSegments", variable);
            [~, warningId] = lastwarn;
            testCase.assumeFalse(endsWith(warningId, ":NoRPackage"), "MonotonicityTest is not installed.");
            testCase.assertNotEmpty(result, "The R script failed.");
            testCase.verifyGreaterThan(result.p(1), 0.5, "R should not reject monotonicity for the line");
            testCase.verifyLessThan(result.p(2), 0.05, "R should reject monotonicity for the peak");

            % This toolbox's own public API, same underlying truth
            for c = 1:numel(cases)
                x = linspace(0, 0.75, 25);
                % Lower noise on the monotonic arm: at 0.03 the legacy method often
                % breaks the line into pieces.
                armSD = [0.005 noiseSD];
                yReps = cases(c).fn(x) + armSD(c) * randn(20, numel(x));
                yMed = median(yReps, 1);
                segments = findMonotonicSegments(x, yMed, "Method", "legacy", "YReplicates", yReps);

                if expectedMonotonic(c)
                    testCase.verifyEqual(numel(segments.rise), 1, ...
                        sprintf("%s: should find exactly one segment spanning the domain", cases(c).name));
                    testCase.verifyGreaterThan(segments.rise(1).x(end) - segments.rise(1).x(1), 0.65, ...
                        sprintf("%s: segment should span nearly the whole domain", cases(c).name));
                else
                    testCase.verifyNotEmpty(segments.rise);
                    testCase.verifyLessThan(segments.rise(1).x(end), 0.45, ...
                        sprintf("%s: must not extend past the true peak at x=0.40", cases(c).name));
                end
            end
        end
    end
end
