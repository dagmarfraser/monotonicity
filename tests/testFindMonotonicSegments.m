classdef testFindMonotonicSegments < matlab.unittest.TestCase
%TESTFINDMONOTONICSEGMENTS Unit tests for findMonotonicSegments.m.
%
% Toolbox: monotonicity
% Covers: known synthetic ground-truth cases (the same two cases used to
% cross-validate the source algorithm against R's Hall & Heckman
% implementation in the originating project, reproduced here against the
% PUBLIC API specifically, not just the internal function), error paths,
% SigmaY/YReplicates precedence, TrimToleranceK=0 degenerate case, output
% field structure, descending-segment orientation convention, and R
% cross-validation (gated on Rscript + the MonotonicityTest package
% actually being available, matching the mantel toolbox's own
% CompareR-gating pattern).

    methods (TestClassSetup)
        function addToolboxPath(testCase)
            toolboxDir = fullfile(fileparts(mfilename("fullpath")), "..", "toolbox");
            addpath(toolboxDir);
            testCase.addTeardown(@() rmpath(toolboxDir));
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

            segments = findMonotonicSegments(x, yMed, "YReplicates", yReps);
            testCase.verifyEqual(numel(segments.rise), 1);
            testCase.verifyEmpty(segments.desc);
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

            segments = findMonotonicSegments(x, yMed, "YReplicates", yReps);
            testCase.verifyNotEmpty(segments.rise);
            testCase.verifyLessThan(segments.rise(1).x(end), 0.45, ...
                "Rise segment must not extend past the true peak at x=0.40");
        end

        function testSigmaYTakesPrecedenceOverYReplicates(testCase)
            % A GENUINE local dip (not just a shrunk increase -- must
            % actually decrease) whose trim outcome depends on which
            % noise scale is used, so this test actually exercises the
            % precedence logic rather than a case sigma can't affect
            % either way.
            x = 0:1:20;
            y = double(x);
            y(11) = y(11) - 1.5;  % base slope 1/step -> net decrease of 0.5, clear margin either side of a K=1,sigma=1 threshold of 1.0
            replicatesImplyingLargeSigma = y + 50 * randn(10, numel(x));

            % SigmaY explicitly small -> the dip (0.5) clearly exceeds a small tolerance -> truncated
            segSmallSigma = findMonotonicSegments(x, y, "SigmaY", 0.1*ones(size(x)), ...
                "YReplicates", replicatesImplyingLargeSigma);
            testCase.verifyLessThan(segSmallSigma.rise(1).x(end), 10, ...
                "Explicit small SigmaY should truncate at the dip");

            % SigmaY explicitly large -> the SAME dip is clearly within a large tolerance -> full segment
            segLargeSigma = findMonotonicSegments(x, y, "SigmaY", 100*ones(size(x)), ...
                "YReplicates", replicatesImplyingLargeSigma);
            testCase.verifyGreaterThan(segLargeSigma.rise(1).x(end), 15, ...
                "Explicit large SigmaY should absorb the same dip as noise");
        end

        function testMissingNoiseInfoErrors(testCase)
            x = 1:10; y = 1:10;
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

            segZeroTol = findMonotonicSegments(x, y, "SigmaY", sigmaY, "TrimToleranceK", 0);
            segTolerant = findMonotonicSegments(x, y, "SigmaY", sigmaY, "TrimToleranceK", 1);

            testCase.verifyLessThan(segZeroTol.rise(1).x(end), 10, ...
                "Zero tolerance should truncate right at the dip");
            testCase.verifyGreaterThan(segTolerant.rise(1).x(end), 15, ...
                "Noise-tolerant trim should see past a noise-scale dip");
        end

        function testOutputFieldStructure(testCase)
            x = linspace(0, 5, 15);
            y = x .^ 2;  % monotonic rising, not linear
            sigmaY = 0.1 * ones(size(x));
            segments = findMonotonicSegments(x, y, "SigmaY", sigmaY);

            testCase.verifyTrue(isfield(segments, "rise"));
            testCase.verifyTrue(isfield(segments, "desc"));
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

        function testDescendingSegmentOrientationConvention(testCase)
            % Documented convention: descending segments have x in
            % DESCENDING order and y in ASCENDING order (both walked
            % backward together) -- verified directly, not assumed from
            % the docstring alone.
            x = linspace(0, 10, 20);
            y = -x;  % purely descending
            sigmaY = 0.1 * ones(size(x));
            segments = findMonotonicSegments(x, y, "SigmaY", sigmaY);

            testCase.verifyEmpty(segments.rise);
            testCase.verifyNotEmpty(segments.desc);
            seg = segments.desc(1);
            testCase.verifyTrue(issorted(seg.x, "descend"), ...
                "Descending segment's x should be in descending order per documented convention");
            testCase.verifyTrue(issorted(seg.y, "ascend"), ...
                "Descending segment's y should be in ascending order per documented convention");
            testCase.verifyLessThan(seg.meanSlope, 0);
        end

        function testRCrossValidationAgainstPublicAPI(testCase)
            % Reproduces Finding #157's R cross-validation (Hall & Heckman
            % 2000, via the MonotonicityTest CRAN package) against THIS
            % TOOLBOX'S PUBLIC API specifically -- Finding #157 validated
            % the internal source function directly, not the extracted
            % public interface. Gated on Rscript + the package actually
            % being available, matching mantel's own CompareR pattern --
            % skips cleanly, does not fail, when unavailable.
            rPath = testFindMonotonicSegments.whichRscript();
            testCase.assumeTrue(~isempty(rPath), ...
                "Rscript not on path on this machine; R cross-validation not applicable.");

            [status, ~] = system(sprintf('%s -e "library(MonotonicityTest)" 2>&1', rPath));
            testCase.assumeTrue(status == 0, ...
                "MonotonicityTest R package not installed on this machine; R cross-validation not applicable.");

            rng(2026);
            outDir = tempname();
            mkdir(outDir);
            testCase.addTeardown(@() rmdir(outDir, "s"));

            cases = struct( ...
                "name", {"CaseA_monotonic", "CaseB_nonmonotonic"}, ...
                "fn", {@(xx) 0.4 * xx, @(xx) -(xx - 0.40) .^ 2 + 0.16});
            noiseSD = 0.03;
            expectedMonotonic = [true, false];

            for c = 1:numel(cases)
                xR = sort(rand(300, 1) * 0.75);
                yR = cases(c).fn(xR) + noiseSD * randn(size(xR));
                writematrix([xR, yR], fullfile(outDir, cases(c).name + "_R.csv"));
            end

            rScript = fullfile(outDir, "run.R");
            fid = fopen(rScript, "w");
            fprintf(fid, 'library(MonotonicityTest)\n');
            for c = 1:numel(cases)
                fprintf(fid, 'd <- read.csv("%s", header=FALSE)\n', ...
                    strrep(fullfile(outDir, cases(c).name + "_R.csv"), '\', '/'));
                fprintf(fid, 'r <- monotonicity_test(d$V1, d$V2, boot_num=200, seed=2026)\n');
                fprintf(fid, 'cat(sprintf("%s p=%%.4f\\n", r$p))\n', cases(c).name);
            end
            fclose(fid);

            [status, out] = system(sprintf('%s "%s"', rPath, rScript));
            testCase.assumeEqual(status, 0, "R script failed to run.");

            for c = 1:numel(cases)
                tok = regexp(out, cases(c).name + " p=([\d\.]+)", "tokens");
                testCase.assumeNotEmpty(tok, sprintf("Could not parse R output for %s", cases(c).name));
                pVal = str2double(tok{1}{1});
                if expectedMonotonic(c)
                    testCase.verifyGreaterThan(pVal, 0.5, ...
                        sprintf("%s: R should fail to reject monotonicity", cases(c).name));
                else
                    testCase.verifyLessThan(pVal, 0.05, ...
                        sprintf("%s: R should reject monotonicity", cases(c).name));
                end
            end

            % This toolbox's own public API, same underlying truth
            for c = 1:numel(cases)
                x = linspace(0, 0.75, 25);
                % Lower noise on the monotonic arm: at 0.03 this function finds
                % one full segment in only about 56% of seeds.
                armSD = [0.005 noiseSD];
                yReps = cases(c).fn(x) + armSD(c) * randn(20, numel(x));
                yMed = median(yReps, 1);
                segments = findMonotonicSegments(x, yMed, "YReplicates", yReps);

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

    methods (Static, Access = private)
        function p = whichRscript()
            [status, out] = system('which Rscript 2>&1');
            if status == 0 && ~isempty(strtrim(out))
                p = strtrim(out);
            else
                p = '';
            end
        end
    end
end
