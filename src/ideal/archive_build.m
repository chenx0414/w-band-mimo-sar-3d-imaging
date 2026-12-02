function A = archive_build(d, p, tag)
%ARCHIVE_BUILD Group an echo into the archive a flight would store.
%
% Grouped sums, one number per block per channel and frequency. This is the only thing
% the ground receives; a per-position correction needs 925 positions the ground never
% sees. Everything downstream of here works on the archive.
%
% Overlapping blocks are legal and intended: the stride may be shorter than the block,
% which costs storage and buys redundancy. The disjoint subset still tiles a window, and
% that is what keeps the coarse product derivable from this archive rather than computed
% beside it.

Q = size(d,1); C = size(d,3);
st = 1:p.bs:p.N;
ct = min(p.nb, p.N - st + 1);
s  = zeros(Q, C, numel(st));
for i=1:numel(st)
    s(:,:,i) = sum(d(:, st(i):st(i)+ct(i)-1, :), 2);
end
A = archive_type(s, st, ct, p.N, tag);
end
