function makeReadmeFigure(outFile)
%MAKEREADMEFIGURE The README picture: the README example, and a flat curve beside it.
%   Left: the rises and falls found on a noisy wave. Right: a curve that is really flat,
%   with the same noise, on which nothing should be found.
%   Saves images/readmeSegments.png unless outFile is given.
%
%   Seed: rng(1), as in the README example.
arguments
    outFile (1,1) string = fullfile(fileparts(mfilename("fullpath")), "readmeSegments.png")
end
here = fileparts(mfilename("fullpath"));
addpath(fullfile(here, "..", "toolbox"));
rng(1)
x = linspace(0, 10, 50);
wave = sin(x) + 0.5*randn(20, 50);   % the README example
flat = 0.5*randn(20, 50);

f = figure('Visible', 'off', 'Color', 'w', 'Units', 'pixels', 'Position', [0 0 1150 430], 'Theme', 'light');
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
drawPanel(nexttile(t), x, wave, sin(x), "A curve that rises and falls")
drawPanel(nexttile(t), x, flat, zeros(1, 50), "A flat curve with the same noise")
exportgraphics(f, outFile, 'Resolution', 140, 'Padding', 20)
close(f)
end

function drawPanel(ax, x, draws, truth, heading)
ink = [.15 .15 .15];
mute = [.42 .42 .42];
blue = [.165 .47 .84];
orange = [.92 .41 .20];
y = mean(draws, 1);
segments = findMonotonicSegments(x, y, 'YReplicates', draws);

hold(ax, 'on');
truthLine = plot(ax, x, truth, '--', 'Color', mute, 'LineWidth', 1.2);
points = plot(ax, x, y, 'o', 'MarkerSize', 5, 'MarkerFaceColor', [.75 .75 .75], 'MarkerEdgeColor', 'none');
for rise = segments.rise
    riseLine = plot(ax, rise.x, rise.y, '-', 'Color', blue, 'LineWidth', 3);
end
for fall = segments.fall
    fallLine = plot(ax, fall.x, fall.y, '-', 'Color', orange, 'LineWidth', 3);
end
if isempty(segments.rise) && isempty(segments.fall)
    text(ax, 5, 0.75, 'nothing found', 'Color', ink, 'FontSize', 14, 'HorizontalAlignment', 'center')
else
    legend(ax, [riseLine fallLine points truthLine], ["rise" "fall" "mean of 20 draws" "true curve"], ...
        'Location', 'southoutside', 'Orientation', 'horizontal', 'Box', 'off', 'TextColor', ink)
end
xlim(ax, [0 10]);
ylim(ax, [-1.4 1.4]);
ax.FontSize = 12;
ax.TickDir = 'out';
ax.XColor = mute;
ax.YColor = mute;
title(ax, heading, 'FontSize', 15, 'Color', ink, 'FontWeight', 'normal')
xlabel(ax, 'x')
ylabel(ax, 'y')
end
