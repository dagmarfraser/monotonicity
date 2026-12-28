function heavyTails(options)
%HEAVYTAILS Does the multiscale method keep its 5% when the noise is not normal?
%   heavyTails() runs findMonotonicSegments on flat curves, on which anything found is
%   false, and saves a table, with a manifest, in validation/outputs. The share of
%   curves with a false finding should be 0.05.
%
%   The cut-off is simulated with normal noise, and stretches go down to two points.
%   With heavy-tailed noise the largest slope on short stretches is larger than normal
%   noise predicts (Hall & Heckman 2000, p. 32), so false findings may become more
%   common. multiscaleErrorsAndRecovery covers skewed noise averaged over 20 draws.
%   This covers what it leaves out: symmetric heavy tails, few draws, single values.
%
%   Kinds of noise, each with SD 1:
%     normal    for comparison
%     t5        Student t with 5 degrees of freedom, the case of Hall & Heckman (p. 25)
%     t3        Student t with 3 degrees of freedom, heavier still
%     skewed    exponential, centred on 0
%
%   y is the mean of the draws, or the single value when there is one draw. The same
%   draws are given in two ways:
%     draws     as YReplicates, so the noise SD is estimated from the draws
%     true SE   as SigmaY = 1/sqrt(number of draws), the exact SE of y. This leaves
%               only the shape of the noise to go wrong, not the estimate of its SD.
%   With one draw only the true SE is possible.
%
%   Seeds (docs/README_SeedPractice_v001.md in the PowerLawSimulationPreReg project):
%   threefry4x64_20; each curve has its own substream, numbered from its row in the
%   table and its place in the row. The table gives all masters side by side.
%
%   Options: Masters (default [20261130 1729 271828]), NumCurves (default 1000), OutName.
%   Smoke test: heavyTails(Masters=20261130, NumCurves=50, OutName="heavyTailsSmoke").
arguments
    options.Masters (1,:) double {mustBeInteger, mustBeNonnegative} = [20261130 1729 271828]
    options.NumCurves (1,1) double {mustBeInteger, mustBePositive} = 1000
    options.OutName (1,1) string = "heavyTails"
end
here = fileparts(mfilename("fullpath"));
addpath(fullfile(here, "..", "toolbox"));

cells = listCells();
nMasters = numel(options.Masters);
shares = NaN(height(cells), 2, nMasters);  % given as draws, given as true SE
for iMaster = 1:nMasters
    for iCell = 1:height(cells)
        shares(iCell, :, iMaster) = runCell(cells(iCell, :), firstSubstream(iCell), ...
            options.Masters(iMaster), options.NumCurves);
    end
end

lines = [
    sprintf("%d flat curves per row; masters %s, side by side", options.NumCurves, join(string(options.Masters), ", "))
    "Share of curves with a false finding (should be 0.05)"
    sprintf("%-8s %6s %7s   %-24s %-24s", "noise", "draws", "points", "given as draws", "given as true SE")
    ];
for iCell = 1:height(cells)
    lines(end+1) = sprintf("%-8s %6d %7d   %-24s %-24s", cells.noise(iCell), cells.draws(iCell), ...
        cells.points(iCell), listed(shares(iCell, 1, :)), listed(shares(iCell, 2, :))); %#ok<AGROW>
end
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", options.OutName + ".txt"));

manifest = repmat(cells, nMasters, 1);
manifest.master = repelem(options.Masters(:), height(cells), 1);
manifest.firstSubstream = repmat(firstSubstream((1:height(cells)).'), nMasters, 1);
manifest.numCurves(:) = options.NumCurves;
writetable(manifest, fullfile(here, "outputs", options.OutName + "Manifest.csv"));
end

function cells = listCells()
% One row per simulated condition.
cells = combinations(["normal" "t5" "t3" "skewed"], [1 3 5 20], [25 50]);
cells.Properties.VariableNames = ["noise" "draws" "points"];
end

function number = firstSubstream(iCell)
number = iCell*1e5 + 1;
end

function text = listed(values)
% NaN (a way of giving the noise that does not apply) is shown as a dash.
text = join(compose("%.3f", values(:).'), "  ");
text = replace(text, "NaN", "  -  ");
end

function shares = runCell(condition, first, master, nCurves)
x = 1:condition.points;
trueSE = ones(1, condition.points)/sqrt(condition.draws);
outcome = NaN(nCurves, 2);
parfor i = 1:nCurves
    stream = RandStream("threefry4x64_20", "Seed", master);
    stream.Substream = first + i - 1;
    draws = drawNoise(stream, condition.noise, condition.draws, condition.points);
    y = mean(draws, 1);

    row = NaN(1, 2);
    if condition.draws > 1
        warningState = warning("off", "findMonotonicSegments:LinkedRows");
        row(1) = foundAny(findMonotonicSegments(x, y, 'YReplicates', draws));
        warning(warningState);
    end
    row(2) = foundAny(findMonotonicSegments(x, y, 'SigmaY', trueSE));
    outcome(i, :) = row;
end
shares = mean(outcome, 1);
end

function noise = drawNoise(stream, kind, nDraws, nPoints)
% Noise with mean 0 and SD 1, one row per draw.
switch kind
    case "normal"
        noise = randn(stream, nDraws, nPoints);
    case "t5"
        noise = studentT(stream, 5, nDraws, nPoints)*sqrt(3/5);
    case "t3"
        noise = studentT(stream, 3, nDraws, nPoints)/sqrt(3);
    case "skewed"
        noise = -log(rand(stream, nDraws, nPoints)) - 1;
end
end

function t = studentT(stream, dof, nDraws, nPoints)
% Student t from normals alone, so no other toolbox is needed: z/sqrt(chi-square/dof).
z = randn(stream, nDraws, nPoints);
chiSquare = sum(randn(stream, nDraws, nPoints, dof).^2, 3);
t = z./sqrt(chiSquare/dof);
end

function tf = foundAny(segments)
tf = ~isempty(segments.rise) || ~isempty(segments.fall);
end
