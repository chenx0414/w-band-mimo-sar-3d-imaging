function B = archive_correct(A, P, mode)
%ARCHIVE_CORRECT Apply a per-group phase to an archive, as the ground would.
%
% The ground receives grouped sums. It cannot multiply individual positions, because
% it has none. What it can do is rotate each group sum by one phase:
%
%   S_m  <-  S_m * exp(-1i*theta_m)
%
% and then reconstruct. That is the operation this function performs, and it is the
% only correction a flight data set supports. Applying a per-position phase to the
% raw echo, as the error experiments have been doing, needs 925 positions the ground
% never sees.
%
% Because the phase is held constant across a group, this is an approximation
% whenever the true error varies within one. The size of that approximation is what
% error_estimate's "best possible" column measures as a floor; here it is applied for
% real rather than inferred.
%
% A must come from archive_type and P from phase_estimate. The second guard is about
% provenance rather than shape: a phase taken from a known reference produces an upper
% bound that no flight can reproduce, so it is refused unless the caller passes mode
% 'control'. Production scripts never pass that word, which is what keeps control
% results out of the main line rather than trusting a comment to do it.

if ~(isstruct(A) && isfield(A,'kind') && strcmp(A.kind,'sar-archive'))
    error(['archive_correct takes an archive, not raw echo. A flight archives ' ...
           'grouped sums; a per-position correction needs positions the ground ' ...
           'never receives. Build the input with archive_type.']);
end
if nargin<3, mode='production'; end
if ~(isstruct(P) && isfield(P,'kind') && strcmp(P.kind,'sar-phase'))
    error(['phase must come from phase_estimate, which records whether it was ' ...
           'estimated from the archive or taken from a known reference. A bare ' ...
           'vector carries no provenance and is not accepted.']);
end
if strcmp(P.source,'truth') && ~strcmp(mode,'control')
    error(['truth phase may only be used in a control experiment. Pass mode ' ...
           '''control'' to acknowledge that the result is an upper bound on what a ' ...
           'flight could achieve, not a result a flight produced.']);
end
theta = P.theta;
if isscalar(theta), theta = repmat(theta,1,A.M); end
assert(numel(theta)==A.M,'need one phase per group, or a scalar');

B = A;
B.sums = A.sums .* reshape(exp(-1i*theta(:)),1,1,A.M);
end
