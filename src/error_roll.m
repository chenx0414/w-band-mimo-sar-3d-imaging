%% Cross-track error: roll (rotation about the flight axis)
% The along-track work established that a position error along one axis produces
% a phase error that varies along that axis. Roll is the rotation that moves the
% cross-track array vertically, so the analogous question is what it does to the
% cross-track image.
%
% Predictions recorded before running:
%   P1  A constant roll shifts the cross-track image by R*phi and changes nothing
%       else: width, PSLR and ISLR stay put, and the along-track axis is
%       untouched. It is indistinguishable from a target cross-track offset.
%   P2  A roll that varies along the track produces a bilinear phase k v u, which
%       no target position can mimic, and therefore should broaden the cross-track
%       main lobe and raise sidelobes.
%   P3  Neither case affects the along-track response.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-roll');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Cross-track error: roll\n');
fprintf('执行：MATLAB R%s · %s · src/error_roll.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
vpos=txv+rxv;                                   % virtual element coordinate
target=[0 0 -1.2];
fprintf('Virtual element coordinate spans %.3f .. %.3f m\n',min(vpos),max(vpos));

%% Step 1: phase domain, no imaging
% Constant roll: phase should be k v phi, varying along the array but not along
% the track. Roll rate: an extra factor u, so it varies along both.
phis=[0.05 0.1 0.3 1.0 2.0]*1e-3;               % rad, constant roll
rates=[0.01 0.03 0.1 0.3]*1e-3;                 % rad/m, roll rate phi = rate*u
prows=cell(0,6);
for kind={'constant','rate'}
    if strcmp(kind{1},'constant'), vals=phis; else, vals=rates; end
    for a=vals
        phi=roll_law(kind{1},a,p.u);
        [Phi,~]=phase_error(target,p.u,phi,k,p,txv,rxv);
        % Variation along the track axis and along the array axis, over frequency
        % averaged, which is how the two image axes see it.
        % Average over frequency, then measure how much the error varies along
        % each axis. An rms is taken across the other axis rather than a mean,
        % because the roll-rate error is antisymmetric in v and a mean would
        % cancel it to zero.
        Ph=mean(Phi,1);                          % 1 x N x C
        pu=squeeze(sqrt(mean(Ph.^2,3)));         % N x 1, rms over v per position
        pv=squeeze(sqrt(mean(Ph.^2,2)));         % C x 1, rms over u per element
        alongU=std(pu);
        alongV=std(pv);
        prows(end+1,:)={kind{1},a,sqrt(mean(Phi(:).^2)),alongU,alongV, ...
            max(abs(Phi(:)))}; %#ok<AGROW>
        fprintf('%-8s %6.3f mrad%s: rms %.3f rad | along u %.4f | along v %.4f\n', ...
            kind{1},a*1e3,ifthen(strcmp(kind{1},'constant'),'   ','/m'), ...
            sqrt(mean(Phi(:).^2)),alongU,alongV);
    end
end
pt=cell2table(prows,'VariableNames',{'kind','amplitude','phase_rms', ...
    'variation_along_u','variation_along_v','phase_max'});
writetable(pt,fullfile(out,'phase_sweep.csv'));

%% Step 2 and 3: image domain
% Cross-track grid finer than the 2 m repository grid, because the predicted
% shift is R*phi which for 1 mrad is 5 m and must be resolvable.
xg=(-30:0.5:30)';
yh=(-2:0.05:2)';


d0=echo_roll(target,p.u,zeros(size(p.u)),k,p,txv,rxv);   % clean reference
cleanX=cut_x(p,target,xg,d0,k,txv,rxv);
[w0,ps0,il0,pk0]=sar_irf(xg,cleanX);
cleanY=cut_y(p,target,yh,d0,k,txv,rxv);
[wy0,psy0,ily0,pky0]=sar_irf(yh,cleanY);
fprintf('\nClean reference: x width %.3f m PSLR %.2f dB | y width %.4f m PSLR %.2f dB\n', ...
    w0,ps0,wy0,psy0);

irows=cell(0,8);
for kind={'constant','rate'}
    if strcmp(kind{1},'constant'), vals=phis(1:3); else, vals=rates(1:3); end
    for a=vals
        phi=roll_law(kind{1},a,p.u);
        d=echo_roll(target,p.u,phi,k,p,txv,rxv);
        px=cut_x(p,target,xg,d,k,txv,rxv);
        [wx,psx,ilx,pkx]=sar_irf(xg,px);
        py=cut_y(p,target,yh,d,k,txv,rxv);
        [wy,psy,ily,pky]=sar_irf(yh,py);
        irows(end+1,:)={kind{1},a,wx,psx,ilx,pkx-pk0,wy,pky-pky0}; %#ok<AGROW>
        fprintf('%-8s %6.3f: x width %.3f (clean %.3f) PSLR %.2f ISLR %.2f shift %+.2f m | y width %.4f shift %+.3f\n', ...
            kind{1},a*1e3,wx,w0,psx,ilx,pkx-pk0,wy,pky-pky0);
    end
end
it=cell2table(irows,'VariableNames',{'kind','amplitude','x_width_m','x_pslr_db', ...
    'x_islr_db','x_shift_m','y_width_m','y_shift_m'});
writetable(it,fullfile(out,'image_domain.csv'));

% Predicted shift for the constant cases, recorded for comparison.
predShift=R_eff(target)*phis(1:3)';
fprintf('\nPredicted constant-roll shift R*phi: %s m\n',mat2str(round(predShift*100)/100));

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 1050 420]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;hold on;
plot(xg,cleanX/max(cleanX),'k-','LineWidth',1.6);
for a=phis(1:3)
    phi=roll_law('constant',a,p.u);
    d=echo_roll(target,p.u,phi,k,p,txv,rxv);
    px=cut_x(p,target,xg,d,k,txv,rxv);
    plot(xg,px/max(px),'LineWidth',1.1);
end
xline(target(1),':k');grid on;xlim([-20 20]);
xlabel('cross track x (m)');ylabel('normalised amplitude');
title('Constant roll: shift only');legend({'clean','0.05','0.1','0.3 mrad'},'Location','northeast');
nexttile;hold on;
plot(xg,cleanX/max(cleanX),'k-','LineWidth',1.6);
for a=rates(1:3)
    phi=roll_law('rate',a,p.u);
    d=echo_roll(target,p.u,phi,k,p,txv,rxv);
    px=cut_x(p,target,xg,d,k,txv,rxv);
    plot(xg,px/max(px),'LineWidth',1.1);
end
xline(target(1),':k');grid on;xlim([-20 20]);
xlabel('cross track x (m)');ylabel('normalised amplitude');
title('Roll rate: broadening');legend({'clean','0.01','0.03','0.1 mrad/m'},'Location','northeast');
exportgraphics(f,fullfile(out,'roll.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'roll.pdf'),'ContentType','vector');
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
 'cache_sha256',sar_sha256(cache),'matlab',version('-release'), ...
 'platform',computer,'target',target,'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(pt);disp(it);
fprintf('ERROR_ROLL_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function s=ifthen(c,a,b)
if c, s=a; else, s=b; end
end

function phi=roll_law(kind,a,u)
switch kind
    case 'constant', phi=a*ones(size(u));
    case 'rate',     phi=a*u;
    otherwise, error('unknown roll law');
end
end

function R=R_eff(target)
R=5000-target(3);
end

function [Phi,G]=phase_error(target,u,phi,k,p,txv,rxv)
% Exact phase change from rolling the array, per (q,l,c).
Q=numel(k);N=numel(u);C=numel(txv);
dR=echo_roll(target,u,phi,k,p,txv,rxv);
d0=echo_roll(target,u,zeros(size(u)),k,p,txv,rxv);
Phi=angle(dR.*conj(d0));                          % Q x N x C
G=0;
end

function d=echo_roll(target,u,phi,k,p,txv,rxv)
% Echo of one point target with the array rolled by phi(u) about the flight axis.
% Antenna at body coordinate (a,0,0) moves to (a cos, 0, -a sin).
%
% The path is written in the rationalised form the repository uses, where the
% transverse-and-along term a does NOT contain the vertical separation. Folding
% the vertical distance into a and then also using R in the denominator
% double-counts it, which silently scales the whole path by sqrt(2) and halves
% the measured phase error. The vertical displacement enters through dz instead.
L=numel(u);
D=zeros(L,numel(txv));
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    ax=cos(phi(:))*arr;                        % L x C
    az=-sin(phi(:))*arr;                       % vertical displacement
    a=(target(1)-ax).^2+(target(2)-u(:)).^2;   % L x C, no vertical term
    dz=target(3)-az;                           % effective target height
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function prof=cut_x(p,target,xg,d,k,txv,rxv)
% Cross-track cut through the target's along-track row.
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-target(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
prof=zeros(numel(xg),1);
for i=1:numel(xg)
    ax=(xg(i)-txv(:).').^2; bx=(xg(i)-rxv(:).').^2;
    dy=(target(2)-p.u(:)).^2;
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

function prof=cut_y(p,target,yh,d,k,txv,rxv)
% Along-track cut through the target's cross-track column.
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-target(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
[~,ix]=min(abs(p.x-target(1)));
ax=(p.x(ix)-txv(:).').^2; bx=(p.x(ix)-rxv(:).').^2;
prof=zeros(numel(yh),1);
for i=1:numel(yh)
    dy=(yh(i)-p.u(:)).^2;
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
