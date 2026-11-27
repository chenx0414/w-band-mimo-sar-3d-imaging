function s = block_stream(raw, p, bs)
%BLOCK_STREAM Group a raw echo into archived blocks and preview windows.
%
% Pure function, no I/O, so the grouping rules can be tested on toy data instead of
% being debugged through the imaging chain. air_ground_demo writes whatever this
% returns; every property the archive must satisfy is therefore stated once, here,
% and checked in block_stream_test.
%
% Inputs
%   raw  Q x N x C complex echo, one column per along-track position
%   p    geometry from geometry_params; it holds no archive stride, on purpose
%   bs   block stride in positions. Equal to p.nb tiles without overlap; smaller
%        overlaps. Validated here because the geometry has no opinion on it.
%
% Outputs
%   s.short.start  1 x nb_blocks, first position of each archived block
%   s.short.count  1 x nb_blocks, samples in each block
%   s.short.sum    Q x C x nb_blocks
%   s.wide.*       same three fields for the preview windows
%
% Blocks start every bs positions and span p.nb, so they overlap when bs < nb.
% Windows hold p.n blocks and start every p.s positions. Both strides are whole
% numbers of block strides, which is what lets the disjoint subset of blocks tile a
% window exactly.

Q = size(raw,1); N = size(raw,2); C = size(raw,3);
assert(N==p.N,'raw must carry p.N positions, got %d',N);

assert(bs>=1 && bs<=p.nb, 'block stride must lie in (0, block length]');
assert(mod(p.nb,bs)==0,   'block length must be a whole number of strides');
assert(mod(p.s,bs)==0,    'window stride must be a whole number of block strides');
starts = 1:bs:N;
ns = numel(starts);
counts = min(p.nb, N - starts + 1);
s.short.start = starts;
s.short.count = counts;
s.short.sum = zeros(Q,C,ns);                 % index order Q,C,n keeps it contiguous
for i=1:ns
    s.short.sum(:,:,i) = sum(raw(:, starts(i):starts(i)+counts(i)-1, :), 2);
end

s.wide.start = p.starts;
s.wide.count = repmat(p.n,1,p.M);
s.wide.sum = zeros(Q,C,p.M);
for j=1:p.M
    a = p.starts(j);
    s.wide.sum(:,:,j) = sum(raw(:, a:a+p.n-1, :), 2);
end

% The disjoint sub-sequence of archived blocks, i.e. those whose start sits on the
% block grid. Windows are assembled from these and nothing else.
s.disjoint = find(mod(s.short.start-1, p.nb)==0);
assert(numel(s.disjoint)==numel(1:p.nb:N), ...
    'disjoint block count must equal the number of full blocks in the track');
end
