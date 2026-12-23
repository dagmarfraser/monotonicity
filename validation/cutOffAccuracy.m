function cutOffAccuracy()
%CUTOFFACCURACY How far can the true error rate of the multiscale method be from Alpha?
%   The cut-off is not known exactly: findMonotonicSegments takes it from 5000 simulated
%   flat curves, always the same ones. This prints the range that holds the true rate for
%   95% of possible sets of 5000 curves, and saves it in validation/outputs.
%
%   The cut-off is the value at place k = ceil((1 - Alpha)*5001) when the largest values
%   of the 5000 curves are sorted. The chance that a new flat curve goes beyond it has a
%   beta distribution with parameters 5001 - k and k, whatever the noise, as long as the
%   noise is as assumed. The last two columns check this: they give the same range from
%   2000 simulated sets of 5000 uniform numbers, for which the true rate is known.
%
%   Seed: threefry4x64_20, 20261130.
nCurves = 5000;   % as in testEveryStretch in findMonotonicSegments.m
stream = RandStream("threefry4x64_20", "Seed", 20261130);
sortedSets = sort(rand(stream, nCurves, 2000));
lines = [
    sprintf("Cut-off from %d simulated flat curves: 95%% range of the true error rate", nCurves)
    sprintf("%8s %10s %10s %18s %12s %10s", "Alpha", "lowest", "highest", "curves beyond it", "simulated:", "")
    ];
for alpha = [0.5 0.05 0.01 0.001]
    k = ceil((1 - alpha)*(nCurves + 1));
    range = betainv([0.025 0.975], nCurves + 1 - k, k);
    simulated = quantile(1 - sortedSets(k, :), [0.025 0.975]);
    lines(end+1) = sprintf("%8.3f %10.4f %10.4f %18d %12.4f %10.4f", alpha, range, nCurves - k, simulated); %#ok<AGROW>
end
lines(end+1) = "Alpha 0.001 is not allowed; it is here to show why.";
fprintf("%s\n", lines);
writelines(lines, fullfile(fileparts(mfilename("fullpath")), "outputs", "cutOffAccuracy.txt"));
end
