function E = inject_apply(d, p, dof, profile, tgt, note)
%INJECT_APPLY Perturb the ideal echo by one degree of freedom.
%
% The perturbed echo is the echo generated at the perturbed element positions, which is
% the only place an error can be in reality: the platform did not fly where the
% reconstruction assumes. Since the undisturbed echo is already exp(-ik D_nom), the
% perturbed one is that times the phase of the path CHANGE:
%
%   d_pert = d_nom * exp(-i k (D_pert - D_nom))
%
% Multiplying by exp(-i k D_pert) instead, as an earlier version did, adds the nominal
% path twice and leaves a spurious phase of -k D_nom. Zero injection is then not the
% identity - the discrepancy measures at two in normalised units - and every downstream
% number describes geometry that never existed. The first property in inject_test is
% exactly this, and it is there because the mistake is invisible in a difference image.
%
% Every degree of freedom reduces to the same thing, a displacement of each element, so
% all six go through one path. That is not a shortcut: the phase is -k times the change in
% two-way path, and the path only cares where the elements ended up.
%
% Element displacement of magnitude a for an element at cross-track coordinate e:
%
%   du     (0, +a, 0)                    along-track translation
%   dx     (+a, 0, 0)                    cross-track translation
%   dh     (0, 0, +a)                    vertical translation, the heave channel
%   roll   (e(cos a - 1), 0, -e sin a)   rotation about the flight axis
%   pitch  rotation about the array axis; elements lie on it, so nothing moves
%   yaw    (e(cos a - 1), e sin a, 0)    rotation about the vertical
%
% tgt is needed because the path change depends on where the scatterer is; the error is a
% property of the platform but its effect on the echo is not.

if nargin<6, note=''; end
assert(numel(profile)==p.N, 'profile needs one value per along-track position');
profile = profile(:);

Dn = path_only(p, tgt, zeros(p.N,1), dof);      % nominal
Dp = path_only(p, tgt, profile, dof);           % perturbed

d2 = d .* exp(-1i*reshape(p.k,[],1,1).*reshape(Dp-Dn,1,p.N,p.C));
unit = 'm';
if any(strcmp(dof,{'roll','pitch','yaw'})), unit = 'rad'; end
E  = inject_type(d2, dof, profile, note, unit);
end

function D = path_only(p, tgt, prof, dof)
% Exact two-way path minus the common 2H, for the displaced array.
D = zeros(p.N, p.C);
for l = 1:p.N
    a = prof(l);
    [exT,eyT,ezT] = displace(p.txv, dof, a);
    [exR,eyR,ezR] = displace(p.rxv, dof, a);
    D(l,:) = leg(p, tgt, p.u(l), exT, eyT, ezT) ...
           + leg(p, tgt, p.u(l), exR, eyR, ezR);
end
end

function D = leg(p, tgt, u, ex, ey, ez)
% One leg of the path, in the rationalised form that stays accurate at long range.
% The element sits at along-track position u plus its own offset ey.
dz = tgt(3) - ez;
a  = (tgt(1) - ex).^2 + (u + ey - tgt(2)).^2;
D  = (a - 2*p.H*dz + dz.^2)./(sqrt((p.H-dz).^2 + a) + p.H);
end

function [ex,ey,ez] = displace(e, dof, a)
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
