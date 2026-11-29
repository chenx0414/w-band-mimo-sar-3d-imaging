function [tgt,info] = locate_target(p, d, k, txv, rxv, ygrid, hgrid)
%LOCATE_TARGET Peak of the image, which is all an algorithm may know of the scene.
%
% The error scripts used to assign the true target position. That is not a closed
% loop, it is self-confirmation: the inverse built its replica where the answer was,
% so the residual measured afterwards was measured against an assumption rather than
% against the data. This replaces those assignments.
%
% Three one-dimensional sweeps rather than a grid search. Cross-track resolution is
% about five metres so the coarse p.x axis is ample there; along track and height
% are refined on the grids the caller supplies, because those two set the phase
% alignment of the replica and a metre of height error is a thousand radians.
%
% Inputs   p, k, txv, rxv   geometry, wavenumbers, element coordinates
%          d                Q x N x C echo to image
%          ygrid, hgrid     candidate along-track and height positions
% Outputs  tgt              1x3 located [x y h]
%          info             the profiles, for sanity checking

if nargin<6 || isempty(ygrid), ygrid=(-3:0.05:3)'; end
if nargin<7 || isempty(hgrid), hgrid=(min(p.h):0.1:max(p.h))'; end

xg=p.x(:);
xp=xg(1); yp=ygrid(1); hp=hgrid(round(numel(hgrid)/2));
for sweep=1:2
    px=prof_x(p,d,k,txv,rxv,xg,yp,hp);  [~,i]=max(px); xp=xg(i);
    py=prof_y(p,d,k,txv,rxv,xp,ygrid); [~,j]=max(py); yp=ygrid(j);
    ph=prof_h(p,d,k,txv,rxv,xp,yp,hgrid); [~,m]=max(ph); hp=hgrid(m);
end
% Height is refined in the phase domain, not by a finer image grid. The image peak
% resolves about a metre while the replica needs a fraction of a wavelength, and a
% metre of height error is a thousand radians of phase, so no acceptable grid exists.
%
% The absolute phase is useless here - 50 mm of offset is 196 rad and wraps - but the
% phase varies across the band as dPhi/dnu = 4*pi*dh/c, which over 160 MHz is a third
% of a radian for that same offset. The slope is therefore unambiguous even when the
% offset is not, and it is what the height axis of the image is built from anyway.
hp0=hp;
for it=1:3
    rep=replica_at([xp yp hp],p,k,txv,rxv);
    phi=angle(d.*conj(rep));
    res=squeeze(mean(mean(phi,2),3));          % Q x 1, constant in position and channel
    if numel(res)>1
        rr=unwrap(res(:));
        slope=(p.nu(:)-mean(p.nu))\(rr-mean(rr)); %#ok<NASGU>
        dh=slope*p.c/(4*pi);
        hp=hp+dh;
    end
end
tgt=[xp yp hp];
info.x=xg;info.px=px;info.py=py;info.ph=ph;info.y=ygrid;info.h=hgrid;
info.h_grid_peak=hp0;info.h_phase_refined=hp;
end

function rep=replica_at(tgt,p,k,txv,rxv)
L=p.N;D=zeros(L,numel(txv));
dz=tgt(3);
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    a=(tgt(1)-arr).^2+(tgt(2)-p.u(:)).^2;
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
rep=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function prof=prof_x(p,d,k,txv,rxv,xg,y0,h0)
[z,Rh,dy]=geo_static(p,y0,h0);
prof=zeros(numel(xg),1);
for i=1:numel(xg)
    A=(xg(i)-txv(:).').^2+dy; B=(xg(i)-rxv(:).').^2+dy;
    prof(i)=sum_q(p,d,k,z,Rh,A,B);
end
end

function prof=prof_y(p,d,k,txv,rxv,x0,ygrid)
[z,Rh,~]=geo_static(p,0,p.h(round(end/2)));
ax=(x0-txv(:).').^2; bx=(x0-rxv(:).').^2;
prof=zeros(numel(ygrid),1);
for i=1:numel(ygrid)
    A=ax+(ygrid(i)-p.u(:)).^2; B=bx+(ygrid(i)-p.u(:)).^2;
    prof(i)=sum_q(p,d,k,z,Rh,A,B);
end
end

function prof=prof_h(p,d,k,txv,rxv,x0,y0,hgrid)
ax=(x0-txv(:).').^2; bx=(x0-rxv(:).').^2; dy=(y0-p.u(:)).^2;
prof=zeros(numel(hgrid),1);
for i=1:numel(hgrid)
    hv=hgrid(i); Rh=p.H-hv; z=2*p.H*hv-hv^2;
    prof(i)=sum_q(p,d,k,z,Rh,ax+dy,bx+dy);
end
end

function [z,Rh,dy]=geo_static(p,y0,h0)
[~,ih]=min(abs(p.h-h0)); hv=p.h(ih); Rh=p.H-hv; z=2*p.H*hv-hv^2;
dy=(y0-p.u(:)).^2;
end

function acc=sum_q(p,d,k,z,Rh,A,B)
Q=p.Q;N=p.N;C=p.C;
Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
acc=0;
for q=1:Q
    sec=reshape(d(q,:,:),N,C);
    acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
end
acc=abs(acc);
end
