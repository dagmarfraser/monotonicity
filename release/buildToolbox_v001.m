function out = buildToolbox_v001(version)
%BUILDTOOLBOX_V001 Package toolbox/ as release/monotonicity.mltbx (saved build script).
%   Same GUID as v1.0.0, minimum release R2021a. The .mltbx is ignored by git;
%   attach it to the GitHub Release.
arguments
    version (1,1) string = "1.0.2"
end
root = fileparts(fileparts(mfilename('fullpath')));
tb = fullfile(root, 'toolbox');
o = matlab.addons.toolbox.ToolboxOptions(tb, "6f530992-1604-4495-b0a8-fcb04cd7935a");
o.ToolboxName    = "monotonicity";
o.ToolboxVersion = version;
o.Summary        = "Find rising and falling segments of a noisy curve, with a noise-calibrated tolerance.";
o.Description    = "findMonotonicSegments finds rising and falling segments of a noisy curve, with a tolerance taken from " + ...
    "repeated draws or a supplied noise estimate. Versions 1.0.1 and 1.0.2 correct the documentation: a segment can contain " + ...
    "reversals smaller than the tolerance, so check it before inverting. The segmentation is unchanged since 1.0.0; " + ...
    "invalid input now errors.";
o.AuthorName    = "Dagmar Scott Fraser";
o.AuthorEmail   = "d.s.fraser@bham.ac.uk";
o.AuthorCompany = "University of Birmingham";
o.MinimumMatlabRelease = "R2021a";
o.ToolboxFiles = o.ToolboxFiles(~endsWith(o.ToolboxFiles, ".DS_Store"));
o.ToolboxMatlabPath = [string(tb), fullfile(tb, "doc"), fullfile(tb, "examples")];
o.ToolboxGettingStartedGuide = fullfile(tb, "doc", "GettingStarted.m");
o.OutputFile = fullfile(root, 'release', 'monotonicity.mltbx');
matlab.addons.toolbox.packageToolbox(o);
out = o.OutputFile;
fprintf('Built v%s, min %s, %d files\n', version, o.MinimumMatlabRelease, numel(o.ToolboxFiles));
disp(erase(o.ToolboxFiles(:), root))
end
