% v1.0.1 against v1.0.0 (git commit e7603dd) on random valid input. Run from validation/.
d = tempname; mkdir(d); [st, src] = system('git --no-pager show e7603dd:toolbox/findMonotonicSegments.m'); assert(st == 0);
fid = fopen(fullfile(d, 'segV100.m'), 'w'); fwrite(fid, strrep(src, 'function segments = findMonotonicSegments(', 'function segments = segV100(')); fclose(fid);
addpath(d, '../toolbox'); rng(1); nd = 0; N = 20000; ns = 0;
for i = 1:N
    n = randi([4 60]); x = cumsum(0.01 + rand(1, n)); y = cumsum(randn(1, n))*0.1 + (rand-.5)*2*x;
    if rand < .5
        a = {'SigmaY', abs(randn(1, n))*rand};
    else
        a = {'YReplicates', y + rand*randn(randi([2 20]), n)};
    end
    if rand < .5, a = [a {'SlopeTol', .3*rand, 'SmoothWidth', rand*n/4, 'MinSegWidth', rand*n/8, 'TrimToleranceK', 3*rand}]; end %#ok<AGROW>
    if rand < .1, y(randi(n)) = NaN; end
    A = segV100(x, y, a{:}); B = findMonotonicSegments(x, y, a{:});
    nd = nd + ~isequaln(A, B); ns = ns + numel(A.rise) + numel(A.desc);
end
fprintf('%d of %d inputs differ (%d segments compared)\n', nd, N, ns);
