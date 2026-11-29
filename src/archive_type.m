function A = archive_type(sums, starts, counts, n_positions, tag)
%ARCHIVE_TYPE The only thing a ground-side routine may consume.
%
% Every error experiment in this repository currently corrects the full echo at full
% per-position resolution and then backprojects it. That produces images the ground
% cannot make: a flight archives grouped sums, so the ground has 85 numbers per
% channel and frequency, not 925. Correcting per position needs data that does not
% exist on the ground.
%
% This type is the fix at the level that cannot be forgotten. Constructing one is the
% only way to obtain something archive_correct will accept, and the constructor
% refuses anything whose bookkeeping does not describe a real archive.
%
% Inputs
%   sums         Q x C x M grouped complex sums, M groups
%   starts       1 x M first position of each group
%   counts       1 x M samples in each group
%   n_positions  positions in the original track
%   tag          free text naming the product, carried through for provenance
%
% The struct carries a kind marker. archive_correct asserts on it, so passing a raw
% Q x N x C echo fails there with a message that says why.

Q = size(sums,1); C = size(sums,2); M = size(sums,3);
assert(isnumeric(sums) && ~isreal(sums), 'sums must be the complex group sums');
assert(numel(starts)==M, 'one start per group');
assert(numel(counts)==M, 'one count per group');
assert(n_positions>=1 && all(starts>=1) && all(starts+counts-1<=n_positions), ...
    'every group must lie inside the track');
assert(all(counts>=1), 'every group must hold at least one sample');
assert(all(diff(starts)>0), 'groups must be ordered by start position');
% A group may not reach back past the previous one: overlapping archives are legal,
% interleaved ones are not, and the distinction is what keeps start/count a faithful
% description of the grouping.
assert(all(starts(2:end) >= starts(1:end-1)+1), 'groups must not interleave');

A.kind = 'sar-archive';
A.sums = sums;
A.starts = starts;
A.counts = counts;
A.n_positions = n_positions;
A.tag = tag;
A.Q = Q; A.C = C; A.M = M;
end
