function p = ideal_params(track_m, block_m, nblk, step_m, block_stride_pos)
%IDEAL_PARAMS The one legal way to describe an ideal simulation.
%
% Every number this returns is either a design input or a quantity derived from one,
% and every one of them is listed in docs/parameters.md under the first kind. The
% constructor refuses values that do not describe a self-consistent geometry, so a
% script cannot assemble one by hand and get inconsistent counts - which is what had
% happened before, when a stray plus one in the window definition made the coarse
% product underivable from the archive and nothing objected.
%
% Inputs, lengths in metres except the two counts:
%   track_m           along-track length flown
%   block_m           length of one archived block
%   nblk              blocks per window; the coarse resolution knob
%   step_m            spacing between window centres
%   block_stride_pos  archive stride in positions. Equal to the block length in
%                     positions tiles without overlap; smaller overlaps. It lives
%                     here rather than in the geometry because it does not change the
%                     echo, only how the archive groups it.
%
% Fixed system parameters are set after the call in ideal_system, so that the radar
% constants live in one place and this function stays about geometry alone.

validateattributes(track_m,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(block_m,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(nblk,{'numeric'},{'scalar','real','finite','integer','>=',1});
validateattributes(step_m,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(block_stride_pos,{'numeric'},{'scalar','real','finite','integer','>=',1});

p.track_m = track_m;
p.block_m = block_m;
p.nblk    = nblk;
p.step_m  = step_m;

p.du = 1/66;                                  % along-track spacing, confirmed parameter
p.N  = round(track_m/p.du) + 1;
p.nb = round(block_m/p.du);
p.bs = block_stride_pos;
p.n  = nblk*p.nb;
p.s  = round(step_m/p.du);

assert(p.N >= 2,                  'track must hold at least two positions');
assert(p.nb >= 1,                 'block must hold at least one position');
assert(p.bs >= 1 && p.bs <= p.nb, 'block stride must lie in (0, block length]');
assert(mod(p.nb,p.bs)==0,         'block length must be a whole number of strides');
assert(mod(p.s,p.bs)==0,          'window stride must be a whole number of block strides');
assert(p.n <= p.N,                'window cannot be longer than the track');

p.u = ((0:p.N-1)' - (p.N-1)/2)*p.du;
assert(numel(p.u)==p.N,           'position grid length must be N');

p.starts = 1:p.s:p.N-p.n+1;
p.M = numel(p.starts);
assert(p.M >= 1,                  'window must fit inside the track at least once');
assert(all(p.starts>=1 & p.starts+p.n-1<=p.N), 'every window must fit inside the track');

p.ym = (p.u(p.starts) + p.u(p.starts+p.n-1))/2;
p.win_m = (p.n-1)*p.du;
p.nblocks = numel(1:p.bs:p.N);
p.overlap_short = p.nb/p.bs;
p.overlap_win = p.n/p.s;
% Whether a section lands near the track centre is a property of the chosen track and
% stride, not a requirement, so it is reported rather than asserted.
p.has_centre_section = min(abs(p.ym)) < p.s*p.du;
end
