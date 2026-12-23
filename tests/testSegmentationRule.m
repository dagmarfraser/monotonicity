classdef testSegmentationRule < matlab.unittest.TestCase
%TESTSEGMENTATIONRULE The documented rule of the legacy method, checked exactly.
%
% Toolbox: monotonicity
% Hand-derived cases, plus a comparison with an independent loop-based
% implementation written from the documented rule (no diff, find or movmean).
% This pins what the function does. It does not show that the rule is a good
% one; see "Limitations" in the README.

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
            rng(20261130);
            nSeg = 0;
            for k = 1:600
                n = randi([4 60]);
                if rand < 0.5
                    x = linspace(0, 0.75, n);
                else
                    x = cumsum(0.01 + rand(1, n));
                end
                y = cumsum(randn(1, n)) * 0.1 + (rand - 0.5) * 2 * x;
                sg = abs(randn(1, n)) * 0.2;
                if rand < 0.2
                    y(randi(n)) = NaN;
                end
                if rand < 0.2
                    sg(randi(n)) = NaN;
                end
                if nnz(~isnan(y) & ~isnan(sg)) < 2
                    continue
                end
                % Default options as documented; in 70% of cases, random options passed explicitly.
                r = x(end) - x(1);
                p = struct("SlopeTol", 0.05, "SmoothWidth", r/12, "MinSegWidth", r/12, "TrimToleranceK", 1);
                args = {};
                if rand < 0.7
                    p.SlopeTol = 0.3*rand;
                    p.SmoothWidth = r*0.3*rand;
                    p.MinSegWidth = r*0.2*rand;
                    p.TrimToleranceK = 3*rand;
                    args = namedargs2cell(p);
                end
                got = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sg, args{:});
                want = testSegmentationRule.reference(x, y, sg, p);
                for d = ["rise" "fall"]
                    testCase.assertEqual(numel(got.(d)), numel(want.(d)), "count, case " + k);
                    for j = 1:numel(want.(d))
                        testCase.assertEqual(got.(d)(j).x(:), want.(d)(j).x(:));
                        testCase.assertEqual(got.(d)(j).y(:), want.(d)(j).y(:));
                        testCase.assertEqual(got.(d)(j).n, numel(want.(d)(j).x));
                        testCase.assertEqual(got.(d)(j).meanSlope, want.(d)(j).meanSlope, "RelTol", 1e-10);
                        nSeg = nSeg + 1;
                    end
                end
            end
            testCase.verifyGreaterThan(nSeg, 500);   % the comparison is not vacuous
        end

        function testReplicatesGiveSampleSD(testCase)
            x = 1:20;
            y = x;
            y(11) = 8;            % a fall of 2 from x = 10 to x = 11
            rep = @(sd) [y - sd/sqrt(2); y + sd/sqrt(2)];   % sample SD is sd
            a = {"SmoothWidth", 8, "MinSegWidth", 2};
            s = findMonotonicSegments(x, y, "Method", "legacy", "YReplicates", rep(2.05), a{:});
            testCase.verifyEqual(s.rise(1).x(end), 20);     % 2 < 2.05: tolerated
            s = findMonotonicSegments(x, y, "Method", "legacy", "YReplicates", rep(1.95), a{:});
            testCase.verifyEqual(s.rise(1).x(end), 10);     % 2 > 1.95: cut
        end

        function testTrimBoundaryIsInclusiveBothDirections(testCase)
            x = 1:20;
            y = x;
            y(11) = 8;
            a = {"SmoothWidth", 8, "MinSegWidth", 2};
            s = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", 2*ones(1,20), a{:});
            testCase.verifyEqual(s.rise(1).x(end), 10);
            s = findMonotonicSegments(x, -y, "Method", "legacy", "SigmaY", 2*ones(1,20), a{:});
            testCase.verifyEqual(s.fall(1).x(1), 10);
        end

        function testToleranceUsesMeanOfTheTwoSigmas(testCase)
            x = 1:20;
            y = x;
            y(11) = 8;
            a = {"SmoothWidth", 8, "MinSegWidth", 2};
            sg = ones(1,20);
            sg(10) = 3;
            sg(11) = 1.5;      % mean 2.25
            s = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sg, a{:});
            testCase.verifyEqual(s.rise(1).x(end), 20);
            sg(10) = 3;
            sg(11) = 0.5;      % mean 1.75
            s = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", sg, a{:});
            testCase.verifyEqual(s.rise(1).x(end), 10);
        end

        function testSeveralSegmentsAreAllReturned(testCase)
            x = linspace(0, 4*pi, 200);
            s = findMonotonicSegments(x, sin(x), "Method", "legacy", "SigmaY", 0.01*ones(1,200));
            testCase.verifyEqual(numel(s.rise), 3);
            testCase.verifyEqual(numel(s.fall), 2);
        end

        % Limitations stated in the help. If one of these fails, the
        % behaviour has changed and the documentation must change with it.
        function testLimitationSegmentMayContainSmallReversal(testCase)
            x = 0:20;
            y = x;
            y(11) = 8.5;
            s = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", ones(1,21));
            testCase.verifyEqual(numel(s.rise), 1);
            testCase.verifyTrue(any(diff(s.rise.y) <= 0));
        end

        function testLimitationRemainderAfterCutIsDropped(testCase)
            x = 0:40;
            y = x;
            y(3) = y(2) - 0.5;
            s = findMonotonicSegments(x, y, "Method", "legacy", "SigmaY", 0.01*ones(1,41), "SmoothWidth", 8);
            testCase.verifyEmpty(s.rise);
        end

        function testLimitationSlopeTolIsInDataUnits(testCase)
            x = linspace(0, 10, 60);
            s1 = findMonotonicSegments(x, sin(x), "Method", "legacy", "SigmaY", 0.01*ones(1,60));
            s2 = findMonotonicSegments(x, 0.01*sin(x), "Method", "legacy", "SigmaY", 1e-4*ones(1,60));
            testCase.verifyNotEmpty(s1.rise);
            testCase.verifyEmpty(s2.rise);
        end
    end

    methods (Static)
        function out = reference(x, y, sg, p)
            % The documented rule, written with plain loops (no diff, find or movmean).
            keep = ~(isnan(y) | isnan(sg));
            x = x(keep);
            y = y(keep);
            sg = sg(keep);
            n = numel(x);
            gaps = zeros(1, n-1);
            for i = 1:n-1
                gaps(i) = x(i+1) - x(i);
            end

            % Moving mean over w points (window centred as movmean centres an even window).
            w = max(1, round(p.SmoothWidth / median(gaps)));
            ys = y;
            if w > 1 && n >= w
                for i = 1:n
                    lo = max(1, i - floor(w/2));
                    hi = min(n, i + ceil(w/2) - 1);
                    ys(i) = mean(y(lo:hi));
                end
            end

            out.rise = struct("x", {}, "y", {}, "meanSlope", {});
            out.fall = out.rise;
            for d = [1 -1]   % 1: rising, -1: falling
                i = 1;
                while i < n
                    % A run starts where the smoothed slope exceeds SlopeTol in direction d.
                    if ~(d*(ys(i+1) - ys(i))/gaps(i) > p.SlopeTol)
                        i = i + 1;
                        continue
                    end
                    j = i + 1;
                    while j < n && d*(ys(j+1) - ys(j))/gaps(j) > p.SlopeTol
                        j = j + 1;
                    end
                    last = j;
                    % Trim the run at the first raw reversal of at least TrimToleranceK times
                    % the mean of the two sigmas.
                    stop = i;
                    while stop < last
                        if -d*(y(stop+1) - y(stop)) >= p.TrimToleranceK*(sg(stop) + sg(stop+1))/2
                            break
                        end
                        stop = stop + 1;
                    end
                    % Keep it if both the run and the trimmed segment are wide enough and the
                    % mean raw slope is steep enough.
                    if stop > i && x(last) - x(i) >= p.MinSegWidth && x(stop) - x(i) >= p.MinSegWidth
                        tot = 0;
                        for q = i:stop-1
                            tot = tot + (y(q+1) - y(q))/gaps(q);
                        end
                        ms = tot/(stop - i);
                        if abs(ms) > p.SlopeTol
                            if d > 0
                                ix = i:stop;
                                f = "rise";
                            else
                                ix = stop:-1:i;
                                f = "fall";
                            end
                            out.(f)(end+1) = struct("x", x(ix), "y", y(ix), "meanSlope", ms);
                        end
                    end
                    i = last;
                end
            end
        end
    end
end
