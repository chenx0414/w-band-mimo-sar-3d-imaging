function P = phase_estimate(theta, source, note)
%PHASE_ESTIMATE A per-group phase, carrying where it came from.
%
% Provenance is part of the value. A phase computed against a no-error reference is
% unobtainable in flight - there is nothing to divide by - and any result built on it is
% an upper bound. A comment saying so is not a guard; anything can drift into a script
% and nothing objects.
%
%   source = 'estimated'  derived from the archive alone; a flight can do this
%   source = 'truth'      derived from a known reference; control experiments only
%
% archive_correct refuses 'truth' unless the caller passes mode 'control', and that word
% appears in no production script.

assert(isnumeric(theta) && isvector(theta), 'phase must be a real vector');
assert(all(isfinite(theta)), 'phase must be finite');
assert(ischar(source) && any(strcmp(source,{'estimated','truth'})), ...
    'source must be ''estimated'' or ''truth''; there is no third kind');
if nargin<3, note=''; end

P.kind   = 'sar-phase';
P.theta  = theta(:)';
P.source = source;
P.note   = note;
P.M      = numel(theta);
end
