function img = ideal_image(p, d, tgt)
%IDEAL_IMAGE Backprojection onto one cross-track line at the target's height.
%
% This is the baseline reference, not a product. A flight cannot supply the raw echo it
% consumes, so nothing downstream of the injection stage may call it; the archive path
% is the only imaging the ground can perform. It is kept because a comparison needs a
% standard to compare against, and because it is the cheapest way to verify an
% injection before any archive is involved.
%
% img is a struct with the along-track profile at the target's cross-track position and
% the cross-track profile at its along-track position, each with its own axis.

[~,ih] = min(abs(p.h - tgt(3)));
hv = p.h(ih); Rh = p.H - hv; z = 2*p.H*hv - hv^2;

yg = (-3:0.02:3).';
axT = (tgt(1)-p.txv).^2; axR = (tgt(1)-p.rxv).^2;
py = zeros(numel(yg),1);
for i=1:numel(yg)
    dy = (yg(i)-p.u).^2;
    A = axT+dy; B = axR+dy;
    Dn = (A-z)./(sqrt(Rh^2+A)+p.H) + (B-z)./(sqrt(Rh^2+B)+p.H);
    py(i) = sum_all(p, d, Dn);
end

xg = (-30:0.25:30).';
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
