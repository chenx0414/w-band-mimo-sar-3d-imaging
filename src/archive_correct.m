function B = archive_correct(A, theta)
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
% A must have been built by archive_type, which is what stops raw echo being passed
% in by mistake. theta is 1 x M, or a scalar to be applied to every group.

if ~(isstruct(A) && isfield(A,'kind') && strcmp(A.kind,'sar-archive'))
    error(['archive_correct takes an archive, not raw echo. A flight archives ' ...
           'grouped sums; a per-position correction needs positions the ground ' ...
           'never receives. Build the input with archive_type.']);
end
if isscalar(theta), theta = repmat(theta,1,A.M); end
assert(numel(theta)==A.M,'need one phase per group, or a scalar');

B = A;
B.sums = A.sums .* reshape(exp(-1i*theta(:)),1,1,A.M);
end
