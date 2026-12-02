function img = ideal_baseline(p, d, tgt)
%IDEAL_BASELINE Backprojection onto one cross-track line, for comparison only.
%
% Named for its role rather than for its algorithm. It is the one function in this folder
% that consumes the raw echo, which no flight stores, so it can never sit on a path that
% claims to be achievable. Its single purpose is to give the archive products something
% to be measured against, and to check an injection before any archive is involved.
%
% The rule is load-bearing and has already been broken once: a correction applied to raw
% echo describes a system that does not exist. Keeping the function named after the
% baseline, rather than after backprojection, is what makes an accidental call read wrong
% at the point of use.
%
% img is a struct with the along-track profile at the target's cross-track position and
% the cross-track profile at its along-track position, each with its own axis.

[~,ih] = min(abs(p.h - tgt(3)));
hv = p.h(ih); Rh = p.H - hv; z = 2*p.H*hv - hv^2;

yg = p.profile_y;
axT = (tgt(1)-p.txv).^2; axR = (tgt(1)-p.rxv).^2;
py = zeros(numel(yg),1);
for i=1:numel(yg)
    dy = (yg(i)-p.u).^2;
    A = axT+dy; B = axR+dy;
    Dn = (A-z)./(sqrt(Rh^2+A)+p.H) + (B-z)./(sqrt(Rh^2+B)+p.H);
    py(i) = sum_all(p, d, Dn);
end

xg = p.profile_x;
dy0 = (tgt(2)-p.u).^2;
px = zeros(numel(xg),1);
for i=1:numel(xg)
    A = (xg(i)-p.txv).^2 + dy0;
    B = (xg(i)-p.rxv).^2 + dy0;
    Dn = (A-z)./(sqrt(Rh^2+A)+p.H) + (B-z)./(sqrt(Rh^2+B)+p.H);
    px(i) = sum_all(p, d, Dn);
end

img.kind = 'ideal-image';
img.y = yg; img.py = py;
img.x = xg; img.px = px;
end

function v = sum_all(p, d, Dn)
v = 0;
for q=1:p.Q
    sec = reshape(d(q,:,:), p.N, p.C);
    v = v + sum(sum(sec.*exp(1i*p.k(q)*Dn)));
end
v = abs(v);
end
