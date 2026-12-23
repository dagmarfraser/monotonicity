function exe = findRscript(overrideVariable, isWindows, searchPath, extraFolders)
%FINDRSCRIPT Full path of Rscript, or "" if there is none.
%   The environment variable named overrideVariable, if set, is used or fails,
%   never falling back. Otherwise each folder of searchPath, then the standard
%   install folders: MATLAB opened from the macOS Dock does not see the shell's
%   PATH. The Windows branch has not been run on Windows.
%
%   Shared by our toolboxes: change it in the template, then copy it.
arguments
    overrideVariable (1,1) string
    isWindows (1,1) logical = ispc
    searchPath (1,1) string = getenv("PATH")
    extraFolders (1,:) string = ["/usr/local/bin" "/opt/homebrew/bin" ...
        "/Library/Frameworks/R.framework/Resources/bin" "/usr/bin"]
end
exe = "";
override = string(getenv(overrideVariable));
if override ~= ""
    if isfile(override)
        exe = override;
    end
    return
end
if isWindows
    separator = ";";
    names = ["Rscript.exe" "Rscript.bat"];
    extraFolders = strings(1, 0);
else
    separator = ":";
    names = "Rscript";
end
folders = split(searchPath, separator);
folders = [strip(folders(folders ~= ""), """"); extraFolders(:)];
for folder = folders(:)'
    for name = names
        candidate = string(fullfile(folder, name));
        if isfile(candidate)
            exe = candidate;
            return
        end
    end
end
end
