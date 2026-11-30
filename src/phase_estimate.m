function P = phase_estimate(theta, source, note)
%PHASE_ESTIMATE A per-group phase, carrying where it came from.
%
% The error experiments have been computing the residual phase as
% angle(dErr .* conj(dNom)), where dNom is the no-error echo at the true target. That
% phase is unobtainable in flight - there is nothing to divide by - and any result
% built on it is an upper bound rather than something a flight can produce. A comment
% saying so is not a guard; anything can drift into a script and nothing objects.
%
% So the provenance is part of the value. phase_estimate is the only way to obtain
% something archive_correct accepts, and it forces the caller to declare whether the
% phase was estimated from data the ground actually has, or taken from a known
% reference.
%
%   source = 'estimated'  derived from the archive alone; a flight can do this
%   source = 'truth'      derived from a known reference; only a control experiment
%
% archive_correct refuses 'truth' unless the caller passes mode 'control', and that
% word does not appear in production scripts. A control result is an upper bound and
% is labelled as one at the point of use rather than in a paragraph elsewhere.
%
% Inputs
%   theta   1 x M or M x 1 phase in radians, one per archive group
%   source  'estimated' or 'truth'
%   note    free text naming the experiment, carried through for provenance

assert(isnumeric(theta) && isvector(theta), 'phase must be a real vector');
assert(all(isfinite(theta)), 'phase must be finite');
assert(ischar(source) && any(strcmp(source,{'estimated','truth'})), ...
    'source must be ''estimated'' or ''truth''; there is no third kind');
if nargin<3, note=''; end

P.kind = 'sar-phase';
P.theta = theta(:)';
P.source = source;
P.note = note;
P.M = numel(theta);
end
