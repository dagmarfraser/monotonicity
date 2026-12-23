classdef testMultiscaleMethod < matlab.unittest.TestCase
%TESTMULTISCALEMETHOD The multiscale method of findMonotonicSegments.
%
% Toolbox: monotonicity
% The arithmetic is compared with an independent version that fits every stretch
% with polyfit. Error rates over many curves are measured in
% validation/multiscaleErrorsAndRecovery.m; here there is one quick check.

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
        function testMatchesIndependentImplementation(testCase)
            rng(20261223);
            nStretches = 0;
            for k = 1:20
                n = randi([6 14]);
                x = cumsum(0.2 + rand(1, n));
                sd = 0.1 + 0.2*rand(1, n);
                y = 2*sin(x) + sd.*randn(1, n);
                got = findMonotonicSegments(x, y, "SigmaY", sd);
                [rises, falls] = testMultiscaleMethod.reference(x, y, sd, 0.05);
                nStretches = nStretches + size(rises, 1) + size(falls, 1);
                testCase.verifyEqual(testMultiscaleMethod.allStretches(got.rise), rises);
                testCase.verifyEqual(testMultiscaleMethod.allStretches(got.fall), falls);
            end
            testCase.verifyGreaterThan(nStretches, 40);   % the comparison is not vacuous
        end

        function testFlatCurvesAreRarelyCalledTrends(testCase)
            rng(1);
            nCurves = 200;
            nFalse = 0;
            for k = 1:nCurves
                draws = randn(5, 20);
                s = findMonotonicSegments(1:20, mean(draws, 1), "YReplicates", draws);
                nFalse = nFalse + ~(isempty(s.rise) && isempty(s.fall));
            end
            testCase.verifyLessThanOrEqual(nFalse, 20);   % 5% expected; above 20 has probability 0.001
        end

        function testFindsRiseFallRise(testCase)
            x = linspace(0, 0.75, 50);
            s = findMonotonicSegments(x, 0.1*sin(2*pi*x/0.75), "SigmaY", 0.002*ones(1, 50));
            testCase.verifyEqual([numel(s.rise) numel(s.fall)], [2 1]);
            testCase.verifyEqual(s.rise(1).x([1 end]).', [0 0.1875], "AbsTol", 0.03);
            testCase.verifyEqual(s.fall.x([end 1]).', [0.1875 0.5625], "AbsTol", 0.03);
        end

        function testNeighboursMeetAtTheHighestAndLowestPoint(testCase)
            % 25 points and little noise: the last clear stretch of a rise ends before the top.
            x = linspace(0, 0.75, 25);
            y = 0.1*sin(2*pi*x/0.75);
            s = findMonotonicSegments(x, y, "SigmaY", 0.003*ones(1, 25));
            [~, top] = max(y);
            [~, bottom] = min(y);
            testCase.verifyLessThan(max(s.rise(1).stretches(:, 2)), x(top));
            testCase.verifyEqual(s.rise(1).x.', x(1:top));
            testCase.verifyEqual(s.fall.x.', x(bottom:-1:top));
            testCase.verifyEqual(s.rise(2).x.', x(bottom:25));
        end
        function testEverySegmentHasTwoPointsAndNeighboursShareOne(testCase)
            rng(5);
            for i = 1:200
                n = randi([4 12]);
                s = findMonotonicSegments(1:n, 3*randn(1, n), "SigmaY", 0.2 + 0.8*rand(1, n), "Alpha", 0.5);
                found = [s.rise s.fall];
                if isempty(found)
                    continue
                end
                limits = sortrows([arrayfun(@(k) min(k.x), found); arrayfun(@(k) max(k.x), found)].');
                testCase.verifyGreaterThanOrEqual(diff(limits, 1, 2), 1);
                testCase.verifyEqual(limits(2:end, 1), limits(1:end-1, 2));
            end
        end
        function testLessNoiseDoesNotBreakOneRiseIntoPieces(testCase)
            % Joining only stretches that touch did this: the shortest ones shrink to single steps.
            rng(3);
            x = linspace(0, 1, 40);
            for sd = [0.1 0.03 0.01 0.003 0.001]
                s = findMonotonicSegments(x, x + sd*randn(1, 40), "SigmaY", sd*ones(1, 40));
                testCase.verifyEqual([numel(s.rise) numel(s.fall)], [1 0], "sd " + sd);
            end
        end

        function testFewDrawsGiveTheCutOffOfStudentsT(testCase)
            % With two points the test is a two-sample t test: 3 draws each give 4 degrees of freedom,
            % and a 5% cut-off at t = 2.776. Both columns have SD 1. (6 degrees would give 2.447.)
            draws = [-1 0; 0 1; 1 -1];
            stepForT = sqrt(2/3);
            for t = [2.6 2.95]
                shifted = draws + [0 t*stepForT];
                s = findMonotonicSegments([0 1], mean(shifted, 1), 'YReplicates', shifted);
                testCase.verifyEqual(numel(s.rise), double(t > 2.776));
            end
        end
        function testATrendWithTheOppositeInsideIsLeftOut(testCase)
            % A clear step up between two precise points, inside a fall that only all four points show.
            % The fall is not a trend in one direction, so only the rise is reported.
            y = [2 0 0.1 -2];
            sd = [1 0.01 0.01 1];
            s = findMonotonicSegments(1:4, y, 'SigmaY', sd);
            testCase.verifyEqual([numel(s.rise) numel(s.fall)], [1 0]);
            testCase.verifyEqual(s.rise.x.', [2 3]);
        end
        function testUnitsDoNotMatter(testCase)
            [x, y, sd] = testMultiscaleMethod.noisyWave();
            s = findMonotonicSegments(x, y, "SigmaY", sd);
            scaled = findMonotonicSegments(1024*x, y/4096, "SigmaY", sd/4096);
            testCase.verifyEqual(numel(scaled.rise), numel(s.rise));
            for k = 1:numel(s.rise)
                testCase.verifyEqual(scaled.rise(k).x, 1024*s.rise(k).x);
            end
        end

        function testUpsideDownCurveSwapsRisesAndFalls(testCase)
            [x, y, sd] = testMultiscaleMethod.noisyWave();
            s = findMonotonicSegments(x, y, "SigmaY", sd);
            flipped = findMonotonicSegments(x, -y, "SigmaY", sd);
            testCase.verifyNotEmpty(s.rise);
            testCase.verifyEqual(testMultiscaleMethod.allStretches(flipped.fall), ...
                testMultiscaleMethod.allStretches(s.rise));
            testCase.verifyEqual(testMultiscaleMethod.allStretches(flipped.rise), ...
                testMultiscaleMethod.allStretches(s.fall));
        end

        function testMoreDrawsFindMore(testCase)
            % The noise is that of the mean. The spread of the draws is 1 in both calls.
            x = 1:10;
            drawsWithSpreadOne = @(n) 0.1*x + repmat([-1; 1], n/2, 1)*sqrt((n - 1)/n);
            few = drawsWithSpreadOne(4);
            many = drawsWithSpreadOne(400);
            warningOff = matlab.unittest.fixtures.SuppressedWarningsFixture("findMonotonicSegments:LinkedRows");
            testCase.applyFixture(warningOff);
            s = findMonotonicSegments(x, mean(few, 1), "YReplicates", few);
            testCase.verifyEmpty(s.rise);
            s = findMonotonicSegments(x, mean(many, 1), "YReplicates", many);
            testCase.verifyNotEmpty(s.rise);
        end

        function testSmallerAlphaFindsLess(testCase)
            [x, y, sd] = testMultiscaleMethod.noisyWave();
            width = @(s) sum(cellfun(@(r) mean(diff(r, 1, 2)), {s.rise.stretches}));
            strict = findMonotonicSegments(x, y, "SigmaY", sd, "Alpha", 0.01);
            loose = findMonotonicSegments(x, y, "SigmaY", sd, "Alpha", 0.5);
            testCase.verifyGreaterThan(width(strict), width(loose));   % stricter needs longer stretches
        end

        function testSameAnswerTwiceAndRngUntouched(testCase)
            [x, y, sd] = testMultiscaleMethod.noisyWave();
            before = rng;
            first = findMonotonicSegments(x, y, "SigmaY", sd);
            testCase.verifyEqual(rng, before);
            testCase.verifyEqual(findMonotonicSegments(x, y, "SigmaY", sd), first);
        end

        function testOutputFields(testCase)
            x = 1:20;
            s = findMonotonicSegments(x, -x, "SigmaY", 0.1*ones(1, 20));
            testCase.verifyEmpty(s.rise);
            testCase.verifyEqual(s.fall.x, (20:-1:1).');
            testCase.verifyEqual(s.fall.y, (-20:-1).');
            testCase.verifyEqual(s.fall.n, 20);
            testCase.verifyEqual(s.fall.meanSlope, -1, "AbsTol", 1e-12);
            testCase.verifyTrue(s.fall.invertible);
            testCase.verifyTrue(all(diff(s.fall.stretches, 1, 2) > 0));
        end

        function testMeanSlopeIsThatOfAFittedLine(testCase)
            % Two close points with a small step down: the mean of the point-to-point slopes is -7.5.
            x = [0 1 2 2.001 3 4 5];
            y = x;
            y(4) = 1.95;
            s = findMonotonicSegments(x, y, "SigmaY", 0.1*ones(1, 7));
            line = polyfit(x, y, 1);
            testCase.verifyEqual(s.rise.x.', x);
            testCase.verifyEqual(s.rise.meanSlope, line(1), "RelTol", 1e-10);
            testCase.verifyLessThan(mean(diff(y)./diff(x)), 0);
        end

        function testAlphaBelowOneInAHundredErrors(testCase)
            call = @(alpha) findMonotonicSegments(1:10, 1:10, "SigmaY", ones(1, 10), "Alpha", alpha);
            testCase.verifyWarningFree(@() call(0.01));
            testCase.verifyError(@() call(0.009), "MATLAB:validators:mustBeInRange");
        end

        function testInvertibleIsAnActualCheck(testCase)
            x = 1:20;
            y = x;
            y(11) = 9.9;   % a fall of 0.1 from x = 10, far inside the noise
            s = findMonotonicSegments(x, y, "SigmaY", ones(1, 20));
            testCase.verifyEqual(numel(s.rise), 1);
            testCase.verifyFalse(s.rise.invertible);
        end

        function testMissingValuesAreLeftOut(testCase)
            x = 1:20;
            y = x;
            y(7) = NaN;
            sd = 0.1*ones(1, 20);
            sd(12) = NaN;
            s = findMonotonicSegments(x, y, "SigmaY", sd);
            testCase.verifyEqual(s.rise.x, setdiff(x, [7 12]).');
        end

        function testCurveWithoutNoise(testCase)
            x = 1:10;
            s = findMonotonicSegments(x, abs(x - 5), "SigmaY", zeros(1, 10));
            testCase.verifyEqual(s.fall.x, (5:-1:1).');
            testCase.verifyEqual(s.rise.x, (5:10).');
            s = findMonotonicSegments(x, 0.1*ones(1, 10), "SigmaY", zeros(1, 10));
            testCase.verifyEmpty([s.rise s.fall]);
        end

        function testWarnsWhenRowsAreLinked(testCase)
            rng(4);
            x = 1:20;
            independent = randn(20, 20);
            testCase.verifyWarningFree(@() findMonotonicSegments(x, mean(independent, 1), "YReplicates", independent));
            linked = independent + 3*randn(20, 1);
            testCase.verifyWarning(@() findMonotonicSegments(x, mean(linked, 1), "YReplicates", linked), ...
                "findMonotonicSegments:LinkedRows");
        end
    end

    methods (Static)
        function [x, y, sd] = noisyWave()
            rng(2);
            x = linspace(0, 10, 40);
            sd = 0.15*ones(1, 40);
            y = sin(x) + sd.*randn(1, 40);
        end

        function limits = allStretches(segments)
            limits = zeros(0, 2);
            for k = 1:numel(segments)
                limits = [limits; segments(k).stretches]; %#ok<AGROW>
            end
        end

        function [rises, falls] = reference(x, y, sd, alpha)
            % Every stretch fitted one at a time, by polyfit and pinv, with no running sums. It uses
            % the toolbox's own simulated flat curves: with others the cut-off differs slightly, and
            % so do stretches right on the border.
            n = numel(x);
            nCurves = 5000;
            stream = RandStream("threefry4x64_20", "Seed", 0);
            flat = randn(stream, n, nCurves).'.*sd;
            pairs = nchoosek(1:n, 2);
            excess = zeros(size(pairs, 1), 1);
            slope = excess;
            largest = -Inf(nCurves, 1);
            for p = 1:size(pairs, 1)
                in = pairs(p, 1):pairs(p, 2);
                fit = polyfit(x(in), y(in), 1);
                weights = pinv([ones(numel(in), 1) x(in).']);   % row 2 gives the slope
                standardError = norm(weights(2, :).*sd(in));
                allowance = sqrt(2*log(n/numel(in)));
                slope(p) = fit(1);
                excess(p) = abs(fit(1))/standardError - allowance;
                largest = max(largest, abs(flat(:, in)*weights(2, :).')/standardError - allowance);
            end
            largest = sort(largest);
            passes = excess > largest(ceil((1 - alpha)*(nCurves + 1)));
            rises = shortest(pairs(passes & slope > 0, :));
            falls = shortest(pairs(passes & slope < 0, :));
            [rises, falls] = deal(withoutOpposite(rises, falls), withoutOpposite(falls, rises));
            rises = x(rises);
            falls = x(falls);

            function kept = shortest(stretches)
                kept = zeros(0, 2);
                for a = 1:size(stretches, 1)
                    inside = stretches(:, 1) >= stretches(a, 1) & stretches(:, 2) <= stretches(a, 2);
                    if nnz(inside) == 1   % only itself
                        kept(end+1, :) = stretches(a, :); %#ok<AGROW>
                    end
                end
                kept = sortrows(kept);
            end

            function kept = withoutOpposite(stretches, opposite)
                kept = zeros(0, 2);
                for a = 1:size(stretches, 1)
                    if ~any(opposite(:, 1) >= stretches(a, 1) & opposite(:, 2) <= stretches(a, 2))
                        kept(end+1, :) = stretches(a, :); %#ok<AGROW>
                    end
                end
            end
        end
    end
end
