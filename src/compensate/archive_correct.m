function B = archive_correct(A, P, mode)
%ARCHIVE_CORRECT Rotate each group sum by one phase, as the ground would.
%
% The ground has one number per group and can only rotate that number. It cannot
% multiply individual positions, because it has none. This is that operation, and it is
% the only correction a flight data set supports.
%
% Two guards, both by type rather than by convention. A must come from archive_build,
% which is what stops raw echo being passed in. P must come from phase_estimate, which
% records whether the phase was estimated or taken from a reference; the latter is
% refused unless mode is 'control'.

if ~(isstruct(A) && isfield(A,'kind') && strcmp(A.kind,'sar-archive'))
    error(['archive_correct takes an archive, not raw echo. A flight archives grouped ' ...
           'sums; a per-position correction needs positions the ground never receives.']);
end
if nargin<3, mode='production'; end
if ~(isstruct(P) && isfield(P,'kind') && strcmp(P.kind,'sar-phase'))
    error(['phase must come from phase_estimate, which records whether it was ' ...
           'estimated from the archive or taken from a known reference.']);
end
if strcmp(P.source,'truth') && ~strcmp(mode,'control')
    error(['truth phase may only be used in a control experiment. Pass mode ' ...
           '''control'' to acknowledge that the result is an upper bound.']);
end
theta = P.theta;
if isscalar(theta), theta = repmat(theta,1,A.M); end
assert(numel(theta)==A.M, 'need one phase per group, or a scalar');

B = A;
B.sums = A.sums .* reshape(exp(-1i*theta(:)),1,1,A.M);
B.correction_source = P.source;
end
