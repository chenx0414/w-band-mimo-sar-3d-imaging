function E = inject_type(d, dof, profile, note)
%INJECT_TYPE An echo that has been perturbed, carrying what was injected.
%
% Error injection is a transformation of the ideal echo, and the result has to know
% what was done to it. Without that, a compensation module cannot check that it is
% undoing the error that is actually present, and a metric cannot say which degree of
% freedom it is measuring.
%
% dof names the degree of freedom. profile is the per-position value in SI units:
% metres for the translations, radians for the rotations. Both are first or second kind
% in docs/parameters.md, and a caller should be able to point at the row.
%
% The echo is not reshaped or reordered; injection changes phase, not layout.

valid = {'du','dx','dh','roll','pitch','yaw'};
assert(ischar(dof) && any(strcmp(dof,valid)), ...
    'dof must be one of du, dx, dh, roll, pitch, yaw');
profile = profile(:);
assert(numel(profile) == size(d,2), 'profile needs one value per along-track position');
assert(all(isfinite(profile)), 'profile must be finite');
assert(ischar(note), 'note must be text');

E.kind    = 'perturbed-echo';
E.dof     = dof;
E.profile = profile;
E.note    = note;
E.d       = d;
E.Q       = size(d,1);
E.N       = size(d,2);
E.C       = size(d,3);
end
