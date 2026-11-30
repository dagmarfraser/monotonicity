% Deliberate code changes, each run against the suite (R test excluded). Run from validation/.
M = {
 'SigmaY precedence swapped', "if ~isempty(options.SigmaY)", "if ~isempty(options.SigmaY) && isempty(options.YReplicates)";
 'std normalised by N',       "std(reps, 0, 1, 'omitnan')", "std(reps, 1, 1, 'omitnan')";
 'sigma = SEM',               "std(reps, 0, 1, 'omitnan')", "std(reps, 0, 1, 'omitnan')/sqrt(size(reps,1))";
 'sigma x3',                  "std(reps, 0, 1, 'omitnan')", "3*std(reps, 0, 1, 'omitnan')";
 'SlopeTol default 0',        "mustBeNonnegative} = 0.05", "mustBeNonnegative} = 0";
 'SlopeTol default 0.3',      "mustBeNonnegative} = 0.05", "mustBeNonnegative} = 0.3";
 'TrimK default 3',           "TrimToleranceK (1,1) double {mustBeNonnegative} = 1.0", "TrimToleranceK (1,1) double {mustBeNonnegative} = 3.0";
 'TrimK default 0.5',         "TrimToleranceK (1,1) double {mustBeNonnegative} = 1.0", "TrimToleranceK (1,1) double {mustBeNonnegative} = 0.5";
 'SmoothWidth default /4',    "smoothWidth = xRange / 12;", "smoothWidth = xRange / 4;";
 'no smoothing',              "ys = movmean(y, windowPts);", "ys = y;";
 'median smoothing',          "ys = movmean(y, windowPts);", "ys = movmedian(y, windowPts);";
 'user SmoothWidth ignored',  "smoothWidth = options.SmoothWidth;", "smoothWidth = xRange / 12;";
 'user MinSegWidth ignored',  "minSegWidth = options.MinSegWidth;", "minSegWidth = xRange / 12;";
 'MinSegWidth default 0',     "minSegWidth = xRange / 12;", "minSegWidth = 0;";
 'pre-trim width filter off', "< params.minSegWidth, continue, end", "< -Inf, continue, end";
 'post-trim width filter off',"|| (max(sx) - min(sx)) < params.minSegWidth", "";
 'trim removed',              "if ~isempty(bad)", "if false";
 'trim rise <= to <',         "dY <= -params.trimToleranceK", "dY < -params.trimToleranceK";
 'trim desc >= to >',         "dY >=  params.trimToleranceK", "dY >  params.trimToleranceK";
 'trim desc sign flipped',    "dY >=  params.trimToleranceK * sigmaTolLocal", "dY >=  -params.trimToleranceK * sigmaTolLocal";
 'trim desc never',           "dY >=  params.trimToleranceK * sigmaTolLocal", "dY >=  Inf";
 'trim uses last bad',        "bad = find(dY <= -params.trimToleranceK * sigmaTolLocal, 1, ""first"");", "bad = find(dY <= -params.trimToleranceK * sigmaTolLocal, 1, ""last"");";
 'trim off by one',           "sx  = sx(1:bad);", "sx  = sx(1:bad+1); syv = syv(1:bad+1); bad=bad+1;";
 'sigma tol = left point',    "(ssy(1:end-1) + ssy(2:end)) / 2", "ssy(1:end-1)";
 'sigma tol = max',           "(ssy(1:end-1) + ssy(2:end)) / 2", "max(ssy(1:end-1), ssy(2:end))";
 'meanSlope filter off',      "if abs(meanSlope) <= params.slopeTol, continue, end", "";
 'meanSlope = end-to-end',    "meanSlope = mean(diff(syv) ./ diff(sx));", "meanSlope = (syv(end)-syv(1))/(sx(end)-sx(1));";
 'meanSlope doubled',         "meanSlope = mean(diff(syv) ./ diff(sx));", "meanSlope = 2*mean(diff(syv) ./ diff(sx));";
 'only first segment',        "for k = 1:numel(starts)", "for k = 1:min(1,numel(starts))";
 'segments overwritten',      "segs = [segs, seg];", "segs = seg;";
 'NaN y not removed',         "good = ~isnan(yRaw) & ~isnan(sigmaY);", "good = true(size(yRaw));";
 'n off by one',              """n"", numel(syv)", """n"", numel(syv)+0*1+0";
 'run end off by one',        "sx  = x(runStart:runEnd+1);", "runEnd=max(runStart,runEnd-1); sx  = x(runStart:runEnd+1);";
 'SigmaY size check off',     "if numel(sigmaY) ~= numel(x)", "if false";
 'YRep size check off',       "if size(options.YReplicates, 2) ~= numel(x)", "if false";
 'x order check off', "if any(diff(x) <= 0)", "if false";
 'x finite check off', "if ~isreal(x) || ~all(isfinite(x))", "if false";
 'y check off', "if ~isreal(y) || any(isinf(y))", "if false";
 'width check off', "if any(isnan(widths) | (widths < 0 & widths ~= -1))", "if false";
 'replicate count check off', "if size(reps, 1) < 2", "if false";
 'replicate value check off', "if ~isreal(reps) || any(isinf(reps(:)))", "if false";
 'sigma check off', "if ~isreal(sigmaY) || any(isinf(sigmaY) | sigmaY < 0)", "if false";
 'single replicate column kept', "sigmaY(sum(~isnan(reps), 1) < 2) = NaN;", "";
 'usable point check off', "if nnz(~isnan(y) & ~isnan(sigmaY)) < 2", "if false";
 };
root = fileparts(pwd); W = tempname; mkdir(W); copyfile(fullfile(root,'toolbox'), fullfile(W,'toolbox')); copyfile(fullfile(root,'tests'), fullfile(W,'tests')); tgt = fullfile(W,'toolbox','findMonotonicSegments.m'); src = string(fileread(tgt)); surv = 0; isR = @(r) contains({r.Name},'RCross'); %#ok<*NOPTS>
for k=1:size(M,1)
  if strcmp(M{k,1},'n off by one'), M{k,3}="""n"", numel(syv)+1"; end
  assert(contains(src,M{k,2}), 'pattern missing: %s', M{k,1});
  s = replace(src,M{k,2},M{k,3}); fid=fopen(tgt,'w'); fwrite(fid,s); fclose(fid); clear findMonotonicSegments; rehash
  evalc("st = testsuite(fullfile(W,'tests')); st = st(~isR(st)); r = run(st);");
  fl = sum([r.Failed]); surv=surv+(fl==0);
  fprintf('%-28s failed=%d %s\n', M{k,1}, fl, string(repmat('SURVIVED',1,fl==0)));
end

fprintf('%d of %d mutants survive\n',surv,size(M,1));
