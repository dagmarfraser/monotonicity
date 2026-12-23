function installCheck(version)
%INSTALLCHECK Install the built .mltbx, test the installed copy, uninstall.
%   Refuses to run if the toolbox is already installed.
arguments
    version (1,1) string = "2.0.0"
end
root = fileparts(fileparts(mfilename("fullpath")));
guid = "6f530992-1604-4495-b0a8-fcb04cd7935a";
installed = matlab.addons.toolbox.installedToolboxes;
assert(isempty(installed) || ~any(string({installed.Guid}) == guid), "Already installed: not touching it.");

% Take the development copy off the path, so only the installed copy can answer.
pathFolders = strsplit(path, pathsep);
devFolders = pathFolders(startsWith(pathFolders, root));
if ~isempty(devFolders)
    rmpath(devFolders{:});
end
cd(tempdir)
info = matlab.addons.toolbox.installToolbox(fullfile(root, "release", "monotonicity.mltbx"));
uninstall = onCleanup(@() matlab.addons.toolbox.uninstallToolbox(info));
assert(string(info.Version) == version && string(info.Guid) == guid);
copies = string(which("findMonotonicSegments", "-all"));
assert(isscalar(copies) && ~startsWith(copies, root), "Another copy is on the path: " + join(copies, ", "));
fprintf("installed %s %s, resolves outside the repository\n", info.Name, info.Version);

% Smoke tests on the installed copy.
x = 0:20;
for method = ["multiscale" "legacy"]
    segments = findMonotonicSegments(x, x, "SigmaY", ones(1, 21), "Method", method);
    assert(isscalar(segments.rise) && segments.rise.n == 21);
end
try
    findMonotonicSegments(fliplr(x), x, "SigmaY", ones(1, 21));
    errorId = "";
catch err
    errorId = string(err.identifier);
end
assert(errorId == "findMonotonicSegments:XNotStrictlyIncreasing");

% The test files that do not read the repository, run against the installed copy.
testFolder = string(tempname);
mkdir(fullfile(testFolder, "tests"));
removeTests = onCleanup(@() rmdir(testFolder, "s"));
for f = ["testMultiscaleMethod" "testSegmentationRule" "testInputValidation" "testFindMonotonicSegments" "testRHelpers"]
    copyfile(fullfile(root, "tests", f + ".m"), fullfile(testFolder, "tests"));
end
results = runtests(fullfile(testFolder, "tests"));
fprintf("INSTALLED TESTS pass %d fail %d incomplete %d of %d\n", sum([results.Passed]), ...
    sum([results.Failed]), sum([results.Incomplete]), numel(results));
assert(~any([results.Failed]) && any([results.Passed]));

clear removeTests uninstall
installed = matlab.addons.toolbox.installedToolboxes;
assert(isempty(installed) || ~any(string({installed.Guid}) == guid));
fprintf("uninstalled; environment as found\n");
end
