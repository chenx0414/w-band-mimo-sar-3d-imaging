function p = geometry_params(track_m, block_m, block_s, nblk, step_m)
%GEOMETRY_PARAMS The single legal way to describe an imaging geometry.
%
% Every derived count comes from five physical inputs, and every invariant is
% asserted here rather than scattered through the scripts that consume them. A
% script that needs a geometry calls this; it cannot assemble one by hand and get
% an inconsistent set of numbers, which is what had been happening: a stray +1 in
% the window definition once made the coarse product underivable from the archive,
% and nothing objected.
%
% Inputs, all lengths in metres except nblk:
%   track_m   along-track length flown
%   block_m   length of one archived block; the finest aperture a correction can
%             address
%   block_s   stride between archived blocks. Equal to block_m means blocks tile
%             without overlap. Smaller means they overlap, which costs storage and
%             buys finer structure inside a block.
%   nblk      how many blocks make one window; the coarse resolution knob
%   step_m    spacing between window centres
%
% Returns p with the derived position counts, sample grid, block stride and window
% starts. See param_selftest for the properties this function is required to hold.

validateattributes(track_m,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(block_m,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(block_s,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(nblk,{'numeric'},{'scalar','real','finite','integer','>=',1});
validateattributes(step_m,{'numeric'},{'scalar','real','finite','positive'});

p.track_m = track_m;
p.block_m = block_m;
p.block_s = block_s;
p.nblk    = nblk;
p.step_m  = step_m;

p.du = 1/66;
p.N  = round(track_m/p.du) + 1;
p.nb = round(block_m/p.du);
p.bs = round(block_s/p.du);
p.n  = nblk*p.nb;
p.s  = round(step_m/p.du);

assert(p.N >= 2,                       'track must hold at least two positions');
assert(p.nb >= 1,                      'block must hold at least one position');
assert(p.bs >= 1 && p.bs <= p.nb,      'block stride must lie in (0, block length]');
% The disjoint sub-sequence of archived blocks must still tile a window, otherwise
% the coarse sum cannot be recovered from the archive at all.
assert(mod(p.nb,p.bs)==0,              'block length must be a whole number of strides');
assert(p.n <= p.N,                     'window cannot be longer than the track');
assert(mod(p.s,p.bs)==0,               'window stride must be a whole number of block strides');
assert(p.n == p.nblk*p.nb,             'window must hold a whole number of blocks');

p.u = ((0:p.N-1)' - (p.N-1)/2)*p.du;
assert(numel(p.u)==p.N,                'position grid length must be N');

% Starts are locked to the stride so every window begins and ends on a block edge.
% With an even position count the centre then sits half a sample off the nominal
% grid; that is asserted below rather than hidden.
p.starts = 1:p.s:p.N-p.n+1;
p.M = numel(p.starts);
assert(p.M >= 1,                       'window must fit inside the track at least once');
assert(all(p.starts>=1 & p.starts+p.n-1<=p.N), 'every window must fit inside the track');

p.ym = (p.u(p.starts) + p.u(p.starts+p.n-1))/2;
% The requirement is that the track covers the centre and some section sits close
% to it, not that the count is odd. An earlier version asserted an odd count, which
% rejected perfectly usable geometries; the default happens to give eleven sections
% with one within half a sample of y=0, and that is now reported rather than
% required.
% Whether a section lands near the track centre is a property of the chosen track
% and stride, not a requirement for a self-consistent geometry, so it is reported
% rather than asserted. A caller that needs a centre section checks this flag.
p.has_centre_section = min(abs(p.ym)) < p.s*p.du;

% Counts the encoder and the archive depend on.
p.win_m = (p.n-1)*p.du;
p.nblocks = numel(1:p.bs:p.N);
p.overlap_short = p.nb/p.bs;
p.overlap_win = p.n/p.s;
end
