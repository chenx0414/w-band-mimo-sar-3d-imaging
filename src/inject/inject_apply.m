function E = inject_apply(d, p, dof, profile, note)
%INJECT_APPLY Perturb the ideal echo by one degree of freedom.
%
% The perturbed echo is generated at the perturbed element positions and left as it is,
% which is the only place an error can be in reality: the platform did not fly where the
% reconstruction assumes. Undoing it later means recovering the true positions, which is
% what a compensation module does.
%
% Every degree of freedom reduces to the same thing - a displacement of each element -
% so all six go through one path. That is not a shortcut, it is the reason the model has
% the form it does: the phase is -k times the change in two-way path, and the path only
% cares where the elements ended up.
%
% Element displacement per unit of each degree of freedom, for an element at cross-track
% coordinate e in the body frame:
%
%   du     (0, +1, 0)          along-track translation
%   dx     (+1, 0, 0)          cross-track translation
%   dh     (0, 0, +1)          vertical translation, the heave channel
%   roll   (e(cos a - 1), 0, -e sin a)   rotation about the flight axis
%   pitch  rotation about the array axis; elements lie on it, so nothing moves
%   yaw    (e(cos a - 1), e sin a, 0)    rotation about the vertical
%
% profile carries the per-position magnitude in metres for translations and radians for
% rotations, matching inject_type and the rows of docs/parameters.md.

if nargin<5, note=''; end
N = p.N;
assert(numel(profile)==N, 'profile needs one value per along-track position');
profile = profile(:);

D = zeros(N, p.C);
for l = 1:N
    a = profile(l);
    [exT, eyT, ezT] = displace(p.txv, dof, a);
    [exR, eyR, ezR] = displace(p.rxv, dof, a);
    D(l,:) = two_way(p, 0, p.u(l), 0, exT, eyT, ezT) ...
           + two_way(p, 0, p.u(l), 0, exR, eyR, ezR);
end

d2 = d .* exp(-1i*reshape(p.k,[],1,1).*reshape(D,1,N,p.C));
E = inject_type(d2, dof, profile, note);
end

function [ex,ey,ez] = displace(e, dof, a)
% Element position after applying one degree of freedom of magnitude a.
switch dof
    case 'du',    ex=e;          ey=e*0 + a;    ez=e*0;
    case 'dx',    ex=e + a;      ey=e*0;        ez=e*0;
    case 'dh',    ex=e;          ey=e*0;        ez=e*0 + a;
    case 'roll',  ex=cos(a)*e;   ey=e*0;        ez=-sin(a)*e;
    case 'pitch', ex=e;          ey=e*0;        ez=e*0;
    case 'yaw',   ex=cos(a)*e;   ey=sin(a)*e;   ez=e*0;
    otherwise, error('unknown degree of freedom: %s', dof);
end
end

function D = two_way(p, xt, yt, ht, ex, ey, ez)
% Exact two-way path from the scatterer to one element, minus the common 2H.
% ex, ey, ez are the element coordinates; yt is the scatterer's along-track position
% and the array sits at that position for this sample.
dz = ht - ez;
a  = (xt - ex).^2 + (yt - ey).^2;
D  = (a - 2*p.H*dz + dz.^2)./(sqrt((p.H-dz).^2 + a) + p.H);
end
