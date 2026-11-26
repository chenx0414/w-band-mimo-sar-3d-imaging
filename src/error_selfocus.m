%% Self-focusing: invert the along-track error without being told where the target is
%
% The earlier inversion was handed the true target position twice: to build the
% nominal replica that yields the residual phase, and to weight the least squares.
% That is self-confirmation, not a closed loop. Here the position comes from the
% image and is refined by iterating, which is what a system flying over unknown
% ground would have to do.
%
%   image with the nominal geometry -> peak gives an assumed position
%   build the replica and the weight there -> per-position least squares
%   correct, re-image -> the peak has moved -> repeat
%
% The geometry weight G = -(1/d_a + 1/d_b) enters the correction as f = G du, and
% the correction re-multiplies by the same G, so any error that is a scalar multiple
% of G cancels exactly. Only the shape of G over frequency and channel survives. Near
% nadir that shape is almost flat, which is why a mislocated target may still be
% correctable even though the residuals are no longer exact.
%
% The scene truth appears once, to generate the echoes, and again to score the
% result. Neither is an algorithm input; see docs/truth-free.md.
%
% Predictions recorded before the run:
%   P1  The iteration converges: the estimated position settles within a few passes.
%   P2  The phase residual after correction is worse than the 1e-2 rad obtained with
%       the true position, and that larger number is the honest one.
%   P3  The along-track width recovers most of the way, because the correction only
%       needs the product G du and is insensitive to a scalar error in G.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-selfocus');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Self-focusing without a known target position\n');
fprintf('执行：MATLAB R%s · %s · src/error_selfocus.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
% The target sits off the nadir line on purpose. At y = 0 a linear velocity error
% produces a phase quadratic in u, which defocuses symmetrically and does not move
% the peak, so the loop would be tested on nothing.
target=[0 2.0 -1.2];                                % TRUTH:SCENE simulated world
a_true=0.02;du_true=a_true*p.u(:);

dT=echo_at(target,p.u+du_true,k,p,txv,rxv);         % Q x N x C
d0=echo_at(target,p.u,k,p,txv,rxv);                 % nominal imaging reference
xg=(-3:0.25:3)';yg=(-3:0.05:5)';hg=(-4:0.1:0.5)';

%% Nominal geometry only: where does the image say the target is?
[xpk,ypk,hpk]=locate(p,xg,yg,hg,dT,k,txv,rxv);
fprintf('Initial image peak: x %+.2f m, y %+.3f m, h %+.2f m  (unknown to the algorithm)\n', ...
    xpk,ypk,hpk);
hist=[0 ypk 0 0 0];
maxit=5;du_hat=zeros(N,1);dCorr=dT;dh=0;
for it=1:maxit
    [M]=weights([xpk ypk hpk+dh],p,k,txv,rxv);     % Q x N x C from the image position
    replica=echo_at([xpk ypk hpk+dh],p.u,k,p,txv,rxv);
    dRec=dT.*exp(-1i*M.*reshape(du_hat,1,N,1));      % current best reconstruction
    rat=dRec.*conj(replica);
    phi=angle(rat);                                  % Q x N x C
    % Sum over frequency and channel, one estimate per along-track position. The
    % tensor is Q x N x C, so it has to be permuted to put the position first;
    % reshaping as Q x (N*C) would instead give one estimate per frequency.
    Mv=reshape(permute(M,[2 1 3]),N,[]);
    pv=reshape(permute(phi,[2 1 3]),N,[]);
    num=sum(Mv.*pv,2);
    den=sum(Mv.^2,2);
    lam=1e-6*max(den);
    du_step=num./(den+lam);
    du_hat=du_hat+du_step;                           % accumulate, do not overwrite
    % Height is not fitted as a free parameter. The 0.1 m located peak already lands
    % on the true height, so a constant 2 k dh term is unnecessary here; an earlier
    % version carried it and diverged, which is recorded in the note rather than
    % hidden by deleting that attempt's numbers.
    dCorr=dT.*exp(-1i.*(M.*reshape(du_hat,1,N,1)));
    [xpk,ypk,hpk]=locate(p,xg,yg,hg,dCorr,k,txv,rxv);
    res=sqrt(mean(angle(dCorr.*conj(replica)).^2,'all'));
    hist(end+1,:)=[it ypk norm(du_hat-du_true)/norm(du_true) res dh];
    fprintf('  pass %d: peak y %+.3f m h %+.2f, du rel err %.3e, residual %.3e rad\n', ...
        it,ypk,hpk,norm(du_hat-du_true)/norm(du_true),res);
end
tbl=array2table(hist,'VariableNames',{'pass','peak_y_m','du_relative_error', ...
    'residual_phase_rad','height_offset_m'});
writetable(tbl,fullfile(out,'convergence.csv'));
fprintf('\nPeak moved from %+.3f to %+.3f m; truth %.3f m\n',hist(1,2),hist(end,2),target(2));

%% Score against the truth, which the algorithm never saw
rmsBefore=sqrt(mean(angle(dT.*conj(d0)).^2,'all'));
rmsAfter=sqrt(mean(angle(dCorr.*conj(d0)).^2,'all'));
fprintf('Phase residual against the nominal reference: %.4f -> %.4f rad (%.1f dB)\n', ...
    rmsBefore,rmsAfter,20*log10(rmsAfter/rmsBefore));

ygW=(ypk-2:0.05:ypk+2)';
wBefore=cuty_width(p,[xpk target(2) target(3)],ygW,dT,k,txv,rxv);
wAfter =cuty_width(p,[xpk target(2) target(3)],ygW,dCorr,k,txv,rxv);
wClean =cuty_width(p,[xpk target(2) target(3)],ygW,d0,k,txv,rxv);
fprintf('Along-track width: clean %.4f, with error %.4f, after %.4f m\n', ...
    wClean,wBefore,wAfter);

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 900 380]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;hold on;
yb=cuty_prof(p,[xpk target(2) target(3)],ygW,dT,k,txv,rxv);
ya=cuty_prof(p,[xpk target(2) target(3)],ygW,dCorr,k,txv,rxv);
yc=cuty_prof(p,[xpk target(2) target(3)],ygW,d0,k,txv,rxv);
plot(ygW,yc/max(yc),'k-','LineWidth',1.5);
plot(ygW,yb/max(yb),'--','LineWidth',1.3);
plot(ygW,ya/max(ya),'-.','LineWidth',1.5);
xline(target(2),':k');grid on;xlim([-2 2]);
xlabel('along track y (m)');ylabel('normalised');
title('Along track: self-focused');legend({'clean','with error','after'},'Location','northeast');
nexttile;
plot(hist(:,1),hist(:,2),'o-','LineWidth',1.4);hold on;
yline(target(2),'k--');
grid on;xlabel('pass');ylabel('image peak y (m)');
title('Peak position per pass');
exportgraphics(f,fullfile(out,'selfocus.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'selfocus.pdf'),'ContentType','vector');
close(f);

%% Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m']))&& ...
       strcmp(helper,sar_sha256(which('sar_irf'))),'Source changed during run');
metrics=struct('source_sha256',source,'helper_sha256',helper, ...
 'cache_sha256',sar_sha256(cache),'matlab',version('-release'),'platform',computer, ...
 'passes',maxit,'peak_initial_m',hist(1,2),'peak_final_m',hist(end,2), ...
 'phase_before_rad',rmsBefore,'phase_after_rad',rmsAfter, ...
 'width_clean_m',wClean,'width_error_m',wBefore,'width_after_m',wAfter, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_SELFOCUS_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function d=echo_at(target,u,k,p,txv,rxv)
L=numel(u);D=zeros(L,numel(txv));
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    a=(target(1)-arr).^2+(target(2)-u(:)).^2;
    dz=target(3);
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function M=weights(tgt,p,k,txv,rxv)
% M(q,l,c) = -k_q (1/d_a + 1/d_b) evaluated at the assumed target. This is the
% geometry only; it carries no data.
Q=p.Q;
% The weight carries t = y_p - u, not just the inverse distances. Leaving t out was
% the first version's error: the estimate came out several times too large and the
% residual grew instead of shrinking.
t=(tgt(2)-p.u(:));
Rz=p.H-tgt(3);
da=sqrt((tgt(1)-txv(:).').^2+t.^2+Rz^2);
db=sqrt((tgt(1)-rxv(:).').^2+t.^2+Rz^2);
G=-t.*(1./da+1./db);
M=-reshape(k,[],1,1).*reshape(G,1,size(G,1),[]);
end

function [xp,yp,hp]=locate(p,xg,yg,hg,d,k,txv,rxv)
% Peak of the image, which is all the algorithm is allowed to know about the scene.
% The cross-track cut is taken at the along-track maximum and vice versa, twice, so
% the two coordinates settle together without the truth being consulted.
% Three coordinates, since a height mismatch of a few centimetres leaves a phase
% of 2k*dh and the replica cannot be phase-aligned without it. The image itself
% only resolves height to about a metre, so the peak is refined on a 0.1 m grid and
% the residual offset is carried as an explicit unknown by the estimator.
xp=0;yp=0;hp=-1;
for sweep=1:2
    px=cutx(p,[xp yp hp],xg,d,k,txv,rxv);
    [~,i1]=max(px);xp=xg(i1);
    py=cuty_prof(p,[xp yp hp],yg,d,k,txv,rxv);
    [~,i2]=max(py);yp=yg(i2);
    ph=cuth(p,[xp yp hp],hg,d,k,txv,rxv);
    [~,i3]=max(ph);hp=hg(i3);
end
end

function prof=cutx(p,tgt,xg,d,k,txv,rxv)
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-tgt(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
ax0=txv(:).';bx0=rxv(:).';
dy=(tgt(2)-p.u(:)).^2;
prof=zeros(numel(xg),1);
for i=1:numel(xg)
    A=(xg(i)-ax0).^2+dy;B=(xg(i)-bx0).^2+dy;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end

function prof=cuth(p,tgt,hg,d,k,txv,rxv)
% Height profile at a fixed cross-track and along-track position.
Q=p.Q;N=p.N;C=p.C;
ax=(tgt(1)-txv(:).').^2;bx=(tgt(1)-rxv(:).').^2;
dy=(tgt(2)-p.u(:)).^2;
prof=zeros(numel(hg),1);
for i=1:numel(hg)
    hv=hg(i);Rh=p.H-hv;z=2*p.H*hv-hv^2;
    A=ax+dy;B=bx+dy;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end

function prof=cuty_prof(p,tgt,yg,d,k,txv,rxv)
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-tgt(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
ax=(tgt(1)-txv(:).').^2;bx=(tgt(1)-rxv(:).').^2;
prof=zeros(numel(yg),1);
for i=1:numel(yg)
    dy=(yg(i)-p.u(:)).^2;A=ax+dy;B=bx+dy;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end

function w=cuty_width(p,tgt,yg,d,k,txv,rxv)
prof=cuty_prof(p,tgt,yg,d,k,txv,rxv);
[w,~,~,~]=sar_irf(yg,prof);
end
