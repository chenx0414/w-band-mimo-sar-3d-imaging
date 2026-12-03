function d = ideal_echo(p, targets)
%IDEAL_ECHO The ideal, error-free echo of a scene of point scatterers.
%
% This is the base every experiment departs from. It contains no error, no noise and
% no amplitude spreading; those are injected as separate modules. Keeping the ideal
% case in one place is what lets an injection be written as a transformation of it
% rather than as another copy of the geometry.
%
% targets is K x 3, each row [x y h] in metres. The echo is Q x N x C, one value per
% frequency, along-track position and transmit-receive pair, referenced to the common
% two-way path 2H so that a target at the reference plane carries no constant phase.

K = size(targets,1);
assert(size(targets,2)==3, 'targets must be K x 3');
% The sum over targets is a sum of phasors, not the exponential of a sum of paths.
% Accumulating the paths first and exponentiating once is a different, and wrong,
% quantity: it treats every scatterer as sharing one range history. The defect survives
% single-target tests because with one term the two expressions coincide, which is why
% the superposition property exists.
d = zeros(p.Q, p.N, p.C);
for j=1:K
    D = legpair(p, targets(j,1), targets(j,2), targets(j,3), 0);
    d = d + exp(-1i*reshape(p.k,[],1,1).*reshape(D,1,p.N,p.C));
end
end

function D = legpair(p, xt, yt, ht, dh)
% Two-way path from the scatterer to each pair, minus the common 2H, written in a form
% that stays accurate when the range is thousands of times the transverse offset.
% dh shifts the array vertically, which is how heave enters.
if nargin<5, dh=0; end
dz = ht - dh;
aT = (xt - p.txv).^2 + (yt - p.u).^2;
aR = (xt - p.rxv).^2 + (yt - p.u).^2;
D  = (aT - 2*p.H*dz + dz.^2)./(sqrt((p.H-dz).^2 + aT) + p.H) ...
   + (aR - 2*p.H*dz + dz.^2)./(sqrt((p.H-dz).^2 + aR) + p.H);
end
