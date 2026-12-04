function S = inject_spectrum(p, spec)
%INJECT_SPECTRUM A trajectory deviation with a broadband spectrum, not a single form.
%
% Every degree of freedom was exercised with one canonical shape: a ramp for along-track,
% a constant for cross-track, one sinusoid for heave. Those are the zero-order, first-order
% and single-tone members of the two standard parameterisations, and running only one each
% amounts to assuming the deviation is that shape. A real platform deviation from a
% straight line is broadband, and the framework note states the distinction plainly: the
% polynomial and multi-sine parameterisations differ not in form but in spectrum.
%
% This builds a profile as a sum of sinusoids whose amplitudes follow a power law,
%
%   PSD(f) proportional to f^(-beta)   so   amplitude proportional to f^(-beta/2)
%
% with frequencies spaced logarithmically across the aperture and phases drawn uniformly.
% The result is normalised to a requested rms so the amplitude and the shape are separate
% knobs: beta says how the energy is distributed, rms says how much there is.
%
% beta is not measured. No position record exists for this aircraft, so the slope is an
% assumption like the amplitudes it replaces, and the honest use is to sweep it: beta = 0
% is white, larger values concentrate energy at long scales the way a real gust spectrum
% does. What changes from before is that a single number no longer stands for the whole
% spectrum.
%
% spec fields, all required:
%   cycles  1 x K cycles across the aperture, increasing. K components.
%   beta    power-law exponent of the PSD, non-negative
%   rms     requested root-mean-square of the profile, in metres or radians
%   seed    integer, so a draw is reproducible
%
% Returns S.profile (N x 1), S.cycles, S.amps, S.phase, S.rms_achieved.

assert(isstruct(spec), 'spec must be a struct');
need = {'cycles','beta','rms','seed'};
for i=1:numel(need)
    assert(isfield(spec,need{i}), 'spec.%s is required', need{i});
end
c = spec.cycles(:).';
assert(all(c>0) && all(diff(c)>0) && isreal(c), 'cycles must be positive and increasing');
assert(isscalar(spec.beta) && spec.beta>=0, 'beta must be a non-negative scalar');
assert(isscalar(spec.rms) && spec.rms>=0, 'rms must be a non-negative scalar');
assert(isscalar(spec.seed) && spec.seed==round(spec.seed), 'seed must be an integer');

K = numel(c);
% Amplitudes from the power law. The aperture is the full track, so a component with n
% cycles spans length L/n and its spatial frequency is n/L.
amps = c.^(-spec.beta/2);
amps = amps/sqrt(sum(amps.^2)/2);         % so that the rms below is the knob, not the shape

rng(spec.seed,'twister');
phase = 2*pi*rand(1,K);
u = p.u;
prof = zeros(p.N,1);
for k=1:K
    prof = prof + amps(k)*sin(2*pi*c(k)*(u - u(1))/(u(end)-u(1)) + phase(k));
end
r = sqrt(mean(prof.^2));
if r>0
    prof = prof*(spec.rms/r);
end

S.profile = prof;
S.cycles = c;
S.amps = amps;
S.phase = phase;
S.beta = spec.beta;
S.rms_achieved = sqrt(mean(S.profile.^2));
S.rms_requested = spec.rms;
S.seed = spec.seed;
end
