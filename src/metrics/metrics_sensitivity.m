function S = metrics_sensitivity(p, tgt, unit_per_dof)
%METRICS_SENSITIVITY Phase produced per unit of each degree of freedom.
%
% Third-kind accuracy metric: how much phase an injection of one millimetre or one
% milliradian produces. It is measured through inject_apply rather than by a separate
% geometry calculation, so what it reports is the phase the correction layer has to
% remove - if the two ever disagreed, one of them would be describing a different system.
%
% The predecessor of this function, in legacy, paired the i-th transmitter with the i-th
% receiver and summed the two 1x24 vectors. That is twenty-four channels, not the 576
% transmit-receive pairs the radar actually forms, and because it pairs high-x elements
% with low-x ones it inflates the spread of the virtual coordinate v = tx + rx by a third:
% 1.1115 against 0.8331. Every degree of freedom whose phase carries a factor of v -
% cross-track offset, roll and yaw - was therefore overstated by four thirds. Displacement
% and height carry no v and were correct, which is why the defect survived: it looked like
% three degrees of freedom behaving differently rather than one arithmetic mistake.
%
% Measured at a small fraction of a unit. One millimetre of height is 3.93 rad, past pi,
% so the phase is wrapped and the wrapped value is not the increment; at a twentieth of a
% unit every phase is below 0.2 rad and linearity holds to the accuracy of the comparison.
%
% Returns a struct with one field per degree of freedom, in rad per unit of that degree of
% freedom's own scale (per mm for translations, per mrad for rotations).

if nargin<3 || isempty(unit_per_dof)
    unit_per_dof = struct('du',1e-3,'dx',1e-3,'dh',1e-3,'roll',1e-3,'pitch',1e-3,'yaw',1e-3);
end
frac = 1/20;

d0 = ideal_echo(p, tgt);
S  = struct();
for dof = {'du','dx','dh','roll','pitch','yaw'}
    d = dof{1};
    a = unit_per_dof.(d)*frac;
    E = inject_apply(d0, p, d, a*ones(p.N,1), tgt, ['sensitivity ' d]);
    Phi = angle(E.d .* conj(d0));
    S.(d) = sqrt(mean(Phi(:).^2)) / (frac);      % back to one unit
end
end
