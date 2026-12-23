function out = buildToolbox(version)
%BUILDTOOLBOX Package toolbox/ as release/monotonicity.mltbx (saved build script).
%   The ID is the one File Exchange holds for this toolbox; it refuses any other.
%   Minimum release R2021a. The .mltbx is ignored by git; attach it to the GitHub Release.
arguments
    version (1,1) string = "2.0.1"
end
root = fileparts(fileparts(mfilename("fullpath")));
toolboxFolder = fullfile(root, "toolbox");
options = matlab.addons.toolbox.ToolboxOptions(toolboxFolder, "762f753c-4b60-471e-8c6e-f295a6390732");
options.ToolboxName    = "monotonicity";
options.ToolboxVersion = version;
options.Summary        = "Find where a noisy curve rises and where it falls, with one joint error rate.";
options.Description    = "findMonotonicSegments finds the rising and falling segments of a noisy curve from repeated " + ...
    "draws or a supplied noise estimate. The default method, new in 2.0.0, tests every stretch of the curve with one " + ...
    "joint error rate. Method=""legacy"" gives the results of versions up to 1.0.2. A segment can contain small " + ...
    "reversals, so check it before inverting.";
options.AuthorName    = "Dagmar Scott Fraser";
options.AuthorEmail   = "d.s.fraser@bham.ac.uk";
options.AuthorCompany = "University of Birmingham";
options.MinimumMatlabRelease = "R2021a";
options.ToolboxFiles = options.ToolboxFiles(~endsWith(options.ToolboxFiles, ".DS_Store"));
options.ToolboxMatlabPath = [string(toolboxFolder), fullfile(toolboxFolder, "doc"), ...
    fullfile(toolboxFolder, "examples")];
options.ToolboxGettingStartedGuide = fullfile(toolboxFolder, "doc", "GettingStarted.m");
options.OutputFile = fullfile(root, "release", "monotonicity.mltbx");
matlab.addons.toolbox.packageToolbox(options);
out = options.OutputFile;
fprintf("Built v%s, min %s, %d files\n", version, options.MinimumMatlabRelease, numel(options.ToolboxFiles));
disp(erase(options.ToolboxFiles(:), root))
end
