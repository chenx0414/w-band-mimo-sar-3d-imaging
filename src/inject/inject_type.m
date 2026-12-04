function E = inject_type(d, dof, profile, note, unit)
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
%
% unit is 'm' for the translations and 'rad' for the rotations, and it is checked against
% the degree of freedom rather than trusted. Nothing else could catch a caller handing a
% roll profile in metres: the numbers are finite, the length is right, and the phase it
% produces would be wrong by whatever the factor happens to be. Rotations are additionally
% bounded by pi, since a rotation beyond half a turn is not a small perturbation and the
% small-angle form the injection assumes has stopped applying long before that.

valid = {'du','dx','dh','roll','pitch','yaw'};
assert(ischar(dof) && any(strcmp(dof,valid)), ...
    'dof must be one of du, dx, dh, roll, pitch, yaw');
profile = profile(:);
assert(numel(profile) == size(d,2), 'profile needs one value per along-track position');
assert(all(isfinite(profile)), 'profile must be finite');
assert(ischar(note), 'note must be text');
if nargin<5 || isempty(unit)
    error(['unit is required: ''m'' for translations, ''rad'' for rotations. ' ...
           'Without it a profile in the wrong units passes every other check.']);
end
want = 'm';
if any(strcmp(dof,{'roll','pitch','yaw'})), want = 'rad'; end
assert(ischar(unit) && strcmp(unit,want), ...
    '%s takes a profile in %s, got %s', dof, want, unit);
if strcmp(want,'rad')
    assert(max(abs(profile)) < pi, ...
        'a rotation of %.3f rad exceeds pi and is not a small perturbation', ...
        max(abs(profile)));
end

E.kind    = 'perturbed-echo';
E.dof     = dof;
E.profile = profile;
E.note    = note;
E.unit    = unit;
E.d       = d;
E.Q       = size(d,1);
E.N       = size(d,2);
E.C       = size(d,3);
end
