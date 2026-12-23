function mutationCheck(outName)
%MUTATIONCHECK Break findMonotonicSegments on purpose and check that the tests notice.
%   Each mutant is one text replacement in a temporary copy of the toolbox; the
%   repository is not modified. The tests that run R are left out.
%   Prints one line per mutant and saves them in validation/outputs.
arguments
    outName (1,1) string = "mutationCheck.txt"
end
here = fileparts(mfilename("fullpath"));
root = fileparts(here);

% Each row: mutant name, the exact text replaced in findMonotonicSegments.m, the replacement.
mutants = {
    'both noise inputs allowed', "if ~isempty(options.SigmaY) && ~isempty(options.YReplicates)", "if false"
    'std normalised by N', "sdOfOneDraw = std(draws, 0, 1, 'omitnan')", "sdOfOneDraw = std(draws, 1, 1, 'omitnan')"
    'sigma = SEM', "sdOfOneDraw = std(draws, 0, 1, 'omitnan')", ...
        "sdOfOneDraw = std(draws, 0, 1, 'omitnan')/sqrt(size(draws,1))"
    'sigma x3', "sdOfOneDraw = std(draws, 0, 1, 'omitnan')", "sdOfOneDraw = 3*std(draws, 0, 1, 'omitnan')"
    'SlopeTol default 0', """SlopeTol"", 0.05)", """SlopeTol"", 0)"
    'SlopeTol default 0.3', """SlopeTol"", 0.05)", """SlopeTol"", 0.3)"
    'TrimK default 3', """TrimToleranceK"", 1)", """TrimToleranceK"", 3)"
    'TrimK default 0.5', """TrimToleranceK"", 1)", """TrimToleranceK"", 0.5)"
    'SmoothWidth default /4', "params.smoothWidth = defaultWidth;", "params.smoothWidth = 3*defaultWidth;"
    'no smoothing', "ySmooth = movmean(y, windowPts);", "ySmooth = y;"
    'median smoothing', "ySmooth = movmean(y, windowPts);", "ySmooth = movmedian(y, windowPts);"
    'user SmoothWidth ignored', "settingOr(options, ""SmoothWidth"", -1)", "-1"
    'user MinSegWidth ignored', "settingOr(options, ""MinSegWidth"", -1)", "-1"
    'MinSegWidth default 0', "params.minSegWidth = defaultWidth;", "params.minSegWidth = 0;"
    'pre-trim width filter off', ...
        "if (x(runEnd+1) - x(runStart)) < params.minSegWidth", ...
        "if (x(runEnd+1) - x(runStart)) < -Inf"
    'post-trim width filter off', "|| (max(segX) - min(segX)) < params.minSegWidth", ""
    'trim removed', "if ~isempty(firstReversal)", "if false"
    'trim rise <= to <', "dY <= -params.trimToleranceK", "dY < -params.trimToleranceK"
    'trim fall >= to >', "dY >= params.trimToleranceK", "dY > params.trimToleranceK"
    'trim fall sign flipped', ...
        "dY >= params.trimToleranceK * stepNoise", ...
        "dY >= -params.trimToleranceK * stepNoise"
    'trim fall never', "dY >= params.trimToleranceK * stepNoise", "dY >= Inf"
    'trim uses last bad', ...
        "firstReversal = find(dY <= -params.trimToleranceK * stepNoise, 1, ""first"");", ...
        "firstReversal = find(dY <= -params.trimToleranceK * stepNoise, 1, ""last"");"
    'trim off by one', "segX = segX(1:firstReversal);", ...
        "segX = segX(1:firstReversal+1); segY = segY(1:firstReversal+1); firstReversal = firstReversal+1;"
    'sigma tol = left point', "(segSigma(1:end-1) + segSigma(2:end)) / 2", "segSigma(1:end-1)"
    'sigma tol = max', "(segSigma(1:end-1) + segSigma(2:end)) / 2", "max(segSigma(1:end-1), segSigma(2:end))"
    'meanSlope filter off', ...
        "if abs(meanSlope) <= params.slopeTol" + newline + "        continue" + newline + "    end", ""
    'meanSlope = end-to-end', ...
        "meanSlope = mean(diff(segY) ./ diff(segX));", ...
        "meanSlope = (segY(end)-segY(1))/(segX(end)-segX(1));"
    'meanSlope doubled', "meanSlope = mean(diff(segY) ./ diff(segX));", "meanSlope = 2*mean(diff(segY) ./ diff(segX));"
    'only first segment', "for k = 1:numel(starts)", "for k = 1:min(1,numel(starts))"
    'segments overwritten', "segs = [segs, seg];", "segs = seg;"
    'NaN y not removed', "good = ~isnan(yRaw) & ~isnan(sigmaY);", "good = true(size(yRaw));"
    'n off by one', """n"", numel(segY)", """n"", numel(segY)+1"
    'run end off by one', "segX = x(runStart:runEnd+1);", ...
        "runEnd = max(runStart, runEnd-1); segX = x(runStart:runEnd+1);"
    'SigmaY size check off', "if numel(sdOfOneDraw) ~= nPoints", "if false"
    'YRep size check off', "if size(draws, 2) ~= nPoints", "if false"
    'x order check off', "if any(diff(x) <= 0)", "if false"
    'x finite check off', "if ~isreal(x) || ~all(isfinite(x))", "if false"
    'y check off', "if ~isreal(y) || any(isinf(y))", "if false"
    'width check off', "if any(isnan(widths) | (widths < 0 & widths ~= -1))", "if false"
    'replicate count check off', "if size(draws, 1) < 2", "if false"
    'replicate value check off', "if ~isreal(draws) || any(isinf(draws(:)))", "if false"
    'sigma check off', "if ~isreal(sdOfOneDraw) || any(isinf(sdOfOneDraw) | sdOfOneDraw < 0)", "if false"
    'single replicate column kept', "sdOfOneDraw(nDraws < 2) = NaN;", ""
    'usable point check off', "if nnz(~isnan(y) & ~isnan(sdOfOneDraw)) < 2", "if false"
    'check of other settings off', "if ~isempty(given)", "if false"
    % The multiscale method.
    'default method legacy', """legacy""])} = ""multiscale""", """legacy""])} = ""legacy"""
    'Alpha default 0.5', """Alpha"", 0.05)", """Alpha"", 0.5)"
    'mean check off', "if any(abs(y(used) - meanOfDraws) > roundingError)", "if false"
    'linked rows never warned', "if abs(correlation) > 4/sqrt(numel(products))", "if false"
    'linked rows always warned', "if abs(correlation) > 4/sqrt(numel(products))", "if true"
    'SD of a draw, not of the mean', "variance(fromDraws)./nDraws(fromDraws)", "variance(fromDraws)"
    'draws taken as exact SD', "chiSquare/df", "ones(size(chiSquare))"
    'one degree of freedom too many', "nDraws - 1, alpha", "nDraws, alpha"
    'no allowance for length', "allowance = sqrt(2*log(n./(2:numel(toEnd)).'));", "allowance = zeros(numel(toEnd)-1, 1);"
    'cut-off for one side only', "max(abs(zFlat) - allowance, [], 1)", "max(zFlat - allowance, [], 1)"
    'cut-off without a joint maximum', "largestOnFlat = max(largestOnFlat, max(", "largestOnFlat = max(-Inf, max("
    'cut-off at 1 - 2 alpha', "ceil((1 - alpha)*(nCurves + 1))", "ceil((1 - 2*alpha)*(nCurves + 1))"
    'rises and falls swapped', "isUp(i, i+1:n) = z > 0;", "isUp(i, i+1:n) = z < 0;"
    'noise ignores uneven SD', "flatCurves = sqrt(variance).*", "flatCurves = sqrt(mean(variance)).*"
    'global random stream', "randn(stream, n, nCurves)", "randn(n, nCurves)"
    'x not centred', "slopeTop = cumsum(x.*y, 1) - xMean.*cumsum(y, 1);", "slopeTop = cumsum(x.*y, 1);"
    'variance term dropped', " - 2*xMean.*cumsum(x.*variance, 1)", ""
    'shortest stretches not selected', "if ~isempty(j) && j < earliestEnd", "if ~isempty(j)"
    'opposite inside kept', "from = from(~hasOppositeInside);", ...
        "hasOppositeInside(:) = false; from = from(~hasOppositeInside);"
    'joined across the other direction', "firstMember = find([true; diff(isRise) ~= 0]);", "firstMember = 1;"
    'never joined', "firstMember = find([true; diff(isRise) ~= 0]);", ...
        "firstMember = (1:numel(isRise)).';"
    'falling segment not reversed', "points = flip(points);", ""
    'segments not ended at turns', "[firstPoint, lastPoint] = endAtTurns(y, from, to, isRise, firstMember, lastMember);", ...
        "firstPoint = from(firstMember); lastPoint = to(lastMember);"
    'top and bottom swapped', "[~, turn] = max(y(between));", "[~, turn] = min(y(between));"
    'turn limit below removed', "max(from(lastMember(k)), firstPoint(k) + 1)", "from(lastMember(k))"
    'turn limit above removed', "to(firstMember(k+1)) - 1;", "to(firstMember(k+1));"
    'invertible always true', "all(diff(y(points)) > 0)", "true"
    'fitted slope = mean of steps', "meanSlope = fittedSlope(x(points), y(points));", ...
        "meanSlope = mean(diff(y(points))./diff(x(points)));"
    'smallest Alpha 0.001', "mustBeInRange(options.Alpha, 0.01, 0.5)", "mustBeInRange(options.Alpha, 0.001, 0.5)"
    'legacy invertible true', "all(diff(segY) > 0)", "true"
    'legacy invertible from x', "all(diff(segY) > 0)", "all(diff(segX) > 0)"
    };

copyFolder = tempname();
mkdir(copyFolder);
copyfile(fullfile(root, "toolbox"), fullfile(copyFolder, "toolbox"));
copyfile(fullfile(root, "tests"), fullfile(copyFolder, "tests"));
target = fullfile(copyFolder, "toolbox", "findMonotonicSegments.m");
src = string(fileread(target));
isRTest = @(suite) contains({suite.Name}, ["RCross" "RPackages" "RHelpers"]); %#ok<NASGU> used inside evalc

isFound = cellfun(@(original) contains(src, original), mutants(:, 2));
assert(all(isFound), "%s", "Pattern not found: " + join(string(mutants(~isFound, 1)), "; "));

lines = strings(0, 1);
nSurvived = 0;
for k = 1:size(mutants, 1)
    [name, original, replacement] = mutants{k, :};
    fileId = fopen(target, "w");
    fwrite(fileId, replace(src, original, replacement));
    fclose(fileId);
    % Clear the cached function so the tests load the mutant.
    clear findMonotonicSegments
    rehash
    evalc("suite = testsuite(fullfile(copyFolder, ""tests"")); results = run(suite(~isRTest(suite)));");
    nFailed = sum([results.Failed]);
    nSurvived = nSurvived + (nFailed == 0);
    survivedLabel = string(repmat("SURVIVED", 1, nFailed == 0));
    lines(end + 1) = sprintf("%-28s failed=%d %s", name, nFailed, survivedLabel); %#ok<AGROW>
    fprintf("%s\n", lines(end));
end
lines(end + 1) = sprintf("%d of %d mutants survive", nSurvived, size(mutants, 1));
fprintf("%s\n", lines(end));
% Judged by reading the code, not by a test: this mutant cannot change any result.
if any(startsWith(lines, "turn limit") & endsWith(lines, "SURVIVED"))
    lines(end + 1) = "Note: the two turn limits are safeguards that keep two points in every segment. " + ...
        "No test input needs them.";
end
if any(startsWith(lines, "pre-trim width filter off") & endsWith(lines, "SURVIVED"))
    lines(end + 1) = "Note: the pre-trim survivor is equivalent code (the post-trim width check implies it, " + ...
        "since a trimmed run is never wider).";
end
writelines(lines, fullfile(here, "outputs", outName));
end
