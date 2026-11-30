function installCheck_v001(version)
%INSTALLCHECK_V001 Install the built .mltbx, test the installed copy, uninstall.
%   Refuses to run if the toolbox is already installed.
arguments, version (1,1) string = "1.0.2", end
root = fileparts(fileparts(mfilename('fullpath')));
guid = "6f530992-1604-4495-b0a8-fcb04cd7935a";
t = matlab.addons.toolbox.installedToolboxes;
assert(isempty(t) || ~any(string({t.Guid}) == guid), "Already installed: not touching it.");
p = strsplit(path, pathsep); dev = p(startsWith(p, root)); if ~isempty(dev), rmpath(dev{:}); end
cd(tempdir)
info = matlab.addons.toolbox.installToolbox(fullfile(root, 'release', 'monotonicity.mltbx'));
clean = onCleanup(@() matlab.addons.toolbox.uninstallToolbox(info));
assert(string(info.Version) == version && string(info.Guid) == guid);
assert(~startsWith(string(which("findMonotonicSegments")), root), "development copy on path");
fprintf("installed %s %s, resolves outside the repository\n", info.Name, info.Version);
x = 0:20; s = findMonotonicSegments(x, x, "SigmaY", ones(1,21));
assert(numel(s.rise) == 1 && s.rise.n == 21);
try, findMonotonicSegments(fliplr(x), x, "SigmaY", ones(1,21)); id = ""; catch e, id = string(e.identifier); end
assert(id == "findMonotonicSegments:XNotStrictlyIncreasing");
d = string(tempname); mkdir(fullfile(d, "tests"));
for f = ["testSegmentationRule" "testInputValidation" "testFindMonotonicSegments"]
    copyfile(fullfile(root, "tests", f + ".m"), fullfile(d, "tests"));
end
R = runtests(fullfile(d, "tests"));
fprintf("INSTALLED TESTS pass %d fail %d incomplete %d of %d\n", sum([R.Passed]), sum([R.Failed]), sum([R.Incomplete]), numel(R));
assert(~any([R.Failed])); rmdir(d, "s");
clear clean
t = matlab.addons.toolbox.installedToolboxes;
assert(isempty(t) || ~any(string({t.Guid}) == guid)); fprintf("uninstalled; environment as found\n");
end
