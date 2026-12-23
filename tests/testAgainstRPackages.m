classdef testAgainstRPackages < matlab.unittest.TestCase
%TESTAGAINSTRPACKAGES The multiscale method beside the R packages SiZer and MSinference.
%
% Toolbox: monotonicity
% Clear curves on which all three should agree. Shares over many curves are in
% validation/compareWithSiZerAndMSinference.m. Skipped, not failed, without Rscript and
% both packages.

    properties
        Curves         % one per row: wave, wave upside down, flat
        NoiseSD = 0.007
        SiZer          % what each package reported, as written by the R script
        MSinference
    end

    methods (TestClassSetup)
        function runTheRPackages(testCase)
            root = fullfile(fileparts(mfilename("fullpath")), "..");
            script = fullfile(root, "validation", "runSiZerAndMSinference.R");
            testCase.assumeTrue(isfile(script), "The R script is not next to these tests.");

            toolboxDir = fullfile(root, "toolbox");
            addpath(toolboxDir);
            testCase.addTeardown(@() rmpath(toolboxDir));
            exe = monotonicity.internal.findRscript("MONOTONICITY_RSCRIPT");
            testCase.assumeTrue(exe ~= "", "Rscript not found.");
            [status, ~] = system(sprintf('"%s" -e "library(SiZer); library(MSinference)" 2>&1', exe));
            testCase.assumeEqual(status, 0, "SiZer or MSinference is not installed.");

            rng(1);
            n = 60;
            wave = 0.1*sin(2*pi*(1:n)/n);
            testCase.Curves = [wave; -wave; zeros(1, n)] + testCase.NoiseSD*randn(3, n);

            folder = tempname();
            mkdir(folder);
            testCase.addTeardown(@() rmdir(folder, "s"));
            writematrix(testCase.Curves, fullfile(folder, "curves.csv"));
            writematrix(testCase.NoiseSD, fullfile(folder, "noiseSD.csv"));
            [status, message] = system(sprintf('"%s" "%s" "%s" 2>&1', exe, script, folder));
            testCase.assertEqual(status, 0, message);
            testCase.SiZer = readtable(fullfile(folder, "sizer.csv"), "TextType", "string", ...
                "Delimiter", ",", "Format", "%d%f%q");
            testCase.MSinference = readtable(fullfile(folder, "msinference.csv"));
            testCase.assertFalse(any(ismissing(testCase.SiZer), "all"), "SiZer returned a missing value.");
            testCase.assertFalse(any(ismissing(testCase.MSinference), "all"), "MSinference returned a missing value.");
        end
    end

    methods (Test)
        function testSameDirectionsAsSiZer(testCase)
            % SiZer gives one answer per bandwidth; the true one should be among them.
            found = @(i) testCase.SiZer.directions(testCase.SiZer.curve == i);
            testCase.verifyTrue(any(found(1) == "+-+"));
            testCase.verifyTrue(any(found(2) == "-+-"));
            testCase.verifyTrue(all(found(3) == "0"));

            counts = @(s) [numel(s.rise) numel(s.fall)];
            testCase.verifyEqual(counts(testCase.segmentsOf(1)), [2 1]);
            testCase.verifyEqual(counts(testCase.segmentsOf(2)), [1 2]);
            testCase.verifyEqual(counts(testCase.segmentsOf(3)), [0 0]);
        end

        function testStretchesAgreeWithMSinference(testCase)
            % Every interval of MSinference overlaps one of our segments in the same direction.
            theirs = testCase.MSinference;
            testCase.verifyFalse(any(theirs.curve == 3));
            for i = 1:2
                s = testCase.segmentsOf(i);
                testCase.verifyGreaterThan(nnz(theirs.curve == i), 5);
                for k = find(theirs.curve == i).'
                    if theirs.direction(k) == 1
                        ours = s.rise;
                    else
                        ours = s.fall;
                    end
                    overlaps = arrayfun(@(seg) max(seg.x) > theirs.from(k) && min(seg.x) < theirs.to(k), ours);
                    testCase.verifyTrue(any(overlaps), sprintf("curve %d, points %d to %d", ...
                        i, theirs.from(k), theirs.to(k)));
                end
            end
        end
    end

    methods
        function s = segmentsOf(testCase, i)
            y = testCase.Curves(i, :);
            s = findMonotonicSegments(1:numel(y), y, "SigmaY", testCase.NoiseSD*ones(size(y)));
        end
    end
end
