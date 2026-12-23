function equivalenceToV100(v100File, outName)
%EQUIVALENCETOV100 The legacy method of findMonotonicSegments against v1.0.0 on random valid input.
%   equivalenceToV100(v100File) compares the two versions on 20,000 random
%   inputs and saves the count of differing results in validation/outputs. Compared are
%   the points (x, y), n and meanSlope of every segment. Two fields changed on purpose in
%   v2.0.0 and are not compared as they stand: desc is now called fall, and invertible,
%   which was always true, is now a check of whether y increases at every step.
%   v100File is findMonotonicSegments.m at v1.0.0 (commit e7603dd), written
%   out from the shell beforehand (git is not run from MATLAB):
%
%       git -C <repo> show e7603dd:toolbox/findMonotonicSegments.m > /tmp/findMonotonicSegments_v100.m
%
%   Seed: rng(1) once, before the first input. The result is a count of
%   differences, not an estimate, so one seed is used.
arguments
    v100File (1,1) string {mustBeFile}
    outName (1,1) string = "equivalenceToV100.txt"
end
here = fileparts(mfilename("fullpath"));

% The old version is renamed segV100 so that both can be on the path together.
oldFolder = tempname();
mkdir(oldFolder);
src = fileread(v100File);
src = strrep(src, "function segments = findMonotonicSegments(", "function segments = segV100(");
fileId = fopen(fullfile(oldFolder, "segV100.m"), "w");
fwrite(fileId, src);
fclose(fileId);
addpath(oldFolder, fullfile(here, "..", "toolbox"));

rng(1);
nInputs = 20000;
nDiffer = 0;
nSegments = 0;
nNotInvertible = 0;
for i = 1:nInputs
    n = randi([4 60]);
    x = cumsum(0.01 + rand(1, n));
    y = cumsum(randn(1, n))*0.1 + (rand - 0.5)*2*x;
    if rand < 0.5
        args = {'SigmaY', abs(randn(1, n))*rand};
    else
        args = {'YReplicates', y + rand*randn(randi([2 20]), n)};
    end
    if rand < 0.5
        args = [args {'SlopeTol', 0.3*rand, 'SmoothWidth', rand*n/4, 'MinSegWidth', rand*n/8, ...
            'TrimToleranceK', 3*rand}]; %#ok<AGROW>
    end
    if rand < 0.1
        y(randi(n)) = NaN;
    end
    old = segV100(x, y, args{:});
    current = findMonotonicSegments(x, y, args{:}, 'Method', 'legacy');
    nDiffer = nDiffer + ~(isequaln(rmfield(old.rise, "invertible"), rmfield(current.rise, "invertible")) && ...
        isequaln(rmfield(old.desc, "invertible"), rmfield(current.fall, "invertible")));
    if ~isempty([current.rise current.fall])
        nNotInvertible = nNotInvertible + nnz(~[current.rise.invertible current.fall.invertible]);
    end
    nSegments = nSegments + numel(old.rise) + numel(old.desc);
end
lines = [
    sprintf("%d of %d inputs differ (%d segments compared: x, y, n, meanSlope)", nDiffer, nInputs, nSegments)
    sprintf("%d of those segments contain a reversal; v1 called every segment invertible", nNotInvertible)
    ];
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", outName));
end
