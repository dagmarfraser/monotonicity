function defaultSensitivity(options)
%DEFAULTSENSITIVITY How much do the answers of the legacy method depend on its default settings?
%   defaultSensitivity() varies one setting of findMonotonicSegments at a time, on
%   curves whose true segments are known, and saves the results, with a manifest,
%   in validation/outputs.
%
%   The defaults (SlopeTol 0.05, SmoothWidth and MinSegWidth range(x)/12,
%   TrimToleranceK 1) are our own conventions, not published values. This shows
%   what each one does.
%
%   Curves on x from 0 to 0.75: a line (one rise), a peak (rise, fall), a wave
%   (rise, fall, rise) and a flat line (nothing to find). Each y is the median of
%   20 or 200 draws with SD 0.03, at 25 or 50 points. "Recovered" means the right
%   number of rises and falls, each covering at least 80% of the true one. For the
%   flat line the share with nothing found is given.
%
%   The last block multiplies y and its noise by a constant. The shape is the
%   same, so a setting free of units would give the same answer.
%
%   Seeds (docs/README_SeedPractice_v001.md in the PowerLawSimulationPreReg
%   project): a cell is (curve, number of points, number of draws), with its own
%   substream of threefry4x64_20, numbered from its identity. Every setting sees
%   the same simulated curves. The full summary is for the first master; the
%   others check it.
%
%   Options: Masters (default [20261130 1729 271828]), NumReplicates (default
%   1000), OutName.
arguments
    options.Masters (1,:) double {mustBeInteger, mustBeNonnegative} = [20261130 1729 271828]
    options.NumReplicates (1,1) double {mustBeInteger, mustBePositive} = 1000
    options.OutName (1,1) string = "defaultSensitivity"
end
here = fileparts(mfilename("fullpath"));
addpath(fullfile(here, "..", "toolbox"));

settings = listSettings();
shares = cell(1, numel(options.Masters));
manifests = cell(1, numel(options.Masters));
for iMaster = 1:numel(options.Masters)
    [shares{iMaster}, columnNames, manifests{iMaster}] = ...
        recoveredShares(settings, options.Masters(iMaster), options.NumReplicates);
end
lines = [
    sprintf("master %d, %d curves per cell; share recovered (flat: share with nothing found)", ...
        options.Masters(1), options.NumReplicates)
    "columns: curve, points/draws; * marks the default"
    summaryLines(settings, shares{1}, columnNames)
    agreementLines(options.Masters, shares, options.NumReplicates)
    ];
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", options.OutName + ".txt"));
writetable(vertcat(manifests{:}), fullfile(here, "outputs", options.OutName + "Manifest.csv"));
end

function settings = listSettings()
% One row per setting: the parameter varied, its label, the arguments, and the factor applied to y.
range = 0.75;
settings = cell(0, 4);
for value = [0 0.0125 0.025 0.05 0.1 0.2]
    settings(end+1, :) = {"SlopeTol", string(value) + star(value == 0.05), {'SlopeTol', value}, 1}; %#ok<AGROW>
end
for parts = [Inf 24 12 6 4]
    settings(end+1, :) = {"SmoothWidth", "range/" + parts + star(parts == 12), {'SmoothWidth', range/parts}, 1}; %#ok<AGROW>
end
for parts = [Inf 24 12 6 4]
    settings(end+1, :) = {"MinSegWidth", "range/" + parts + star(parts == 12), {'MinSegWidth', range/parts}, 1}; %#ok<AGROW>
end
for value = [0 0.5 1 1.5 2 3]
    settings(end+1, :) = {"TrimToleranceK", string(value) + star(value == 1), {'TrimToleranceK', value}, 1}; %#ok<AGROW>
end
for factor = [0.01 0.1 1 10 100]
    settings(end+1, :) = {"y times", string(factor) + star(factor == 1), {}, factor}; %#ok<AGROW>
end
end

function text = star(isDefault)
if isDefault
    text = "*";
else
    text = "";
end
end

function [shares, columnNames, manifest] = recoveredShares(settings, master, nReplicates)
% Share of simulated curves recovered: settings in rows, cells in columns.
sigma = 0.03;
% Columns: name, curve, true rises (one [from to] per row), true falls.
curves = {
    "line", @(x) 0.4*x,                  [0 0.75],                 zeros(0, 2)
    "peak", @(x) 0.16 - (x - 0.4).^2,    [0 0.4],                  [0.4 0.75]
    "wave", @(x) 0.1*sin(2*pi*x/0.75),   [0 0.1875; 0.5625 0.75],  [0.1875 0.5625]
    "flat", @(x) zeros(size(x)),         zeros(0, 2),              zeros(0, 2)
    };
pointCounts = [25 50];
drawCounts = [20 200];
nColumns = size(curves, 1)*numel(pointCounts)*numel(drawCounts);
shares = zeros(size(settings, 1), nColumns);
columnNames = strings(1, nColumns);
manifest = zeros(nColumns, 5);
iColumn = 0;
for iCurve = 1:size(curves, 1)
    [name, curve, trueRises, trueFalls] = curves{iCurve, :};
    for iPoints = 1:numel(pointCounts)
        x = linspace(0, 0.75, pointCounts(iPoints));
        for iDraws = 1:numel(drawCounts)
            iColumn = iColumn + 1;
            columnNames(iColumn) = name + " " + pointCounts(iPoints) + "/" + drawCounts(iDraws);
            stream = RandStream("threefry4x64_20", "Seed", master);
            stream.Substream = iCurve*100 + iPoints*10 + iDraws;
            manifest(iColumn, :) = [master iCurve pointCounts(iPoints) drawCounts(iDraws) stream.Substream];
            recovered = zeros(size(settings, 1), 1);
            for i = 1:nReplicates
                draws = curve(x) + sigma*randn(stream, drawCounts(iDraws), numel(x));
                y = median(draws, 1);
                sd = std(draws, 0, 1);
                for s = 1:size(settings, 1)
                    factor = settings{s, 4};
                    segments = findMonotonicSegments(x, factor*y, 'SigmaY', factor*sd, ...
                        'Method', 'legacy', settings{s, 3}{:});
                    recovered(s) = recovered(s) + (matches(segments.rise, trueRises) && ...
                        matches(segments.fall, trueFalls));
                end
            end
            shares(:, iColumn) = recovered/nReplicates;
        end
    end
end
manifest = array2table(manifest, VariableNames=["master" "curve" "points" "draws" "substream"]);
end

function ok = matches(found, trueSegments)
% The right number of segments, each covering at least 80% of the true one in the same place.
ok = numel(found) == size(trueSegments, 1);
if ~ok
    return
end
for i = 1:numel(found)
    from = max(min(found(i).x), trueSegments(i, 1));
    to = min(max(found(i).x), trueSegments(i, 2));
    ok = ok && (to - from) >= 0.8*diff(trueSegments(i, :));
end
end

function lines = summaryLines(settings, shares, columnNames)
lines = sprintf("%-15s %-10s", "setting", "value") + join(compose("%13s", columnNames), "");
for s = 1:size(settings, 1)
    lines(end+1, 1) = sprintf("%-15s %-10s", settings{s, 1}, settings{s, 2}) + ...
        join(compose("%13.3f", shares(s, :)), ""); %#ok<AGROW>
end
end

function lines = agreementLines(masters, shares, nReplicates)
% Shares from each later master against the first, within 2 binomial SEs of the difference.
lines = strings(0, 1);
first = shares{1};
for iMaster = 2:numel(masters)
    other = shares{iMaster};
    allowed = 2*sqrt((first.*(1 - first) + other.*(1 - other))/nReplicates);
    gap = abs(other - first);
    lines(end+1, 1) = sprintf("master %d against %d: %d of %d shares agree within 2 SE, largest gap %.3f", ...
        masters(iMaster), masters(1), nnz(gap <= allowed), numel(gap), max(gap, [], "all")); %#ok<AGROW>
end
end
