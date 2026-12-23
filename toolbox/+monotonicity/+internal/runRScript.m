function [result, message] = runRScript(scriptText, inputs, packages, idPrefix, overrideVariable, isWindows)
%RUNRSCRIPT Run R source on some matrices and read back the table it writes.
%   result = monotonicity.internal.runRScript(scriptText, inputs, packages, idPrefix, overrideVariable)
%
%   scriptText        R source, one string per line. R starts in a temporary folder
%                     that holds the inputs, and the source must write result.csv
%                     there with a header row.
%   inputs            Struct of numeric matrices. Field d1 becomes the file d1.csv, with
%                     no header and 17 significant digits. Equal values stay equal, but
%                     R on an Apple chip may read the last binary digit differently.
%   packages          Names of the R packages needed, or strings(1, 0).
%   idPrefix          First part of the warning identifiers, usually the public function.
%   overrideVariable  Environment variable that may hold the path of Rscript.
%
%   result            Table, or [] if R gave no result.
%   message           "" if it did, otherwise why not.
%
%   Every failure warns and never errors, so that a missing R does not stop the user:
%     <idPrefix>:NoR              Rscript not found
%     <idPrefix>:NoRPackage       a package is not installed
%     <idPrefix>:RFailed          R stopped with an error, or wrote no readable result
%     <idPrefix>:RUntestedWindows given before the call on Windows
%
%   Shared by our toolboxes: change it in the template, then copy it.
arguments
    scriptText (:,1) string
    inputs (1,1) struct
    packages (1,:) string
    idPrefix (1,1) string
    overrideVariable (1,1) string
    isWindows (1,1) logical = ispc
end
result = [];
if isWindows
    warning(idPrefix + ":RUntestedWindows", "%s", ...
        "The call to R has not been tested on Windows. Trying it.");
end
exe = monotonicity.internal.findRscript(overrideVariable);
if exe == ""
    message = giveUp(idPrefix + ":NoR", "Rscript not found (" + overrideVariable + ", PATH or standard folders). " + ...
        "Install R from https://www.r-project.org");
    return
end

% A fresh folder for each call, so that parallel workers cannot collide.
folder = string(tempname);
mkdir(folder);
removeFolder = onCleanup(@() rmdir(folder, "s"));
missingPackageStatus = 3;
try
    for name = string(fieldnames(inputs)).'
        writeFullPrecision(fullfile(folder, name + ".csv"), inputs.(name));
    end
    scriptFile = fullfile(folder, "script.R");
    writelines([packageCheck(packages, missingPackageStatus); setFolder(folder); scriptText], scriptFile);
    [status, output] = system(char(monotonicity.internal.rscriptCommand(exe, scriptFile)));
    output = strtrim(string(output));
    if status == missingPackageStatus
        message = giveUp(idPrefix + ":NoRPackage", "R found, but not its package " + join(packages, " or ") + ...
            ". In R: install.packages(...). R said: " + output);
        return
    elseif status ~= 0
        message = giveUp(idPrefix + ":RFailed", "R stopped with status " + status + ": " + output);
        return
    end
    result = readResult(fullfile(folder, "result.csv"));
    message = "";
catch err
    message = giveUp(idPrefix + ":RFailed", "The call to R failed: " + string(err.message));
end
end

function message = giveUp(id, message)
warning(id, "%s", message);
end

function lines = packageCheck(packages, status)
% R source that names the missing packages and leaves with the given status.
lines = strings(0, 1);
for package = packages
    lines(end+1, 1) = "if (!requireNamespace(""" + package + """, quietly = TRUE)) { cat(""no package " + ...
        package + """); quit(status = " + status + ") }"; %#ok<AGROW>
end
end

function line = setFolder(folder)
% R takes forward slashes on every system.
line = "setwd(""" + replace(replace(folder, "\", "/"), """", "\""") + """)";
end

function writeFullPrecision(file, matrix)
% 17 significant digits tell any two different doubles apart.
fileId = fopen(file, "w");
closeFile = onCleanup(@() fclose(fileId));
fprintf(fileId, join(repmat("%.17g", 1, size(matrix, 2)), ",") + "\n", matrix.');
end

function result = readResult(file)
% A column with nothing but NA may be read as text; here it is a column of NaN.
result = readtable(file, Delimiter=",", TextType="string", TreatAsMissing="NA");
for name = string(result.Properties.VariableNames)
    if isstring(result.(name)) && all(ismissing(result.(name)))
        result.(name) = NaN(height(result), 1);
    end
end
end
