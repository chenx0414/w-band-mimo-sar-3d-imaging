%% Multi-target scenes: what one global phase correction can and cannot fix
% A single-target estimate is straightforward; a scene is not, because each
% scatterer's phase error depends on its own along-track position through
% t = y_p - u. This script measures the resulting inherent limit rather than
% trying to build an estimator, for a reason found while testing.
%
% That reason matters: in a near-nadir geometry the replicas of targets at
% different y are almost identical, since their path difference is second order
% in the small angles. Correlating the data with one target's replica therefore
% does not isolate that target, so the dominant-scatterer trick used in
% side-looking SAR does not transfer. What can be measured cleanly is the limit
% itself: apply the best possible global correction, taken from the centre
% target, and see what is left on the others.
%
% Analytic prediction, recorded before running:
%   residual_j = 2 k du_l (y_j - y_ref) / R
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-multi');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Multi-target scenes: the limit of one global phase correction\n');
fprintf('执行：MATLAB R%s · %s · src/error_multi.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx); txv=txm(:); rxv=rxm(:);

tgts=[0 -2.0 -1.0; 0 -1.0 -1.0; 0 0 -1.0; 0 1.0 -1.0; 0 2.0 -1.0];
a_true=0.08; du_true=a_true*p.u;   % large enough that the image metric responds
yRef=tgts(3,2);
fprintf('%d targets at y = %s m; correction referenced to y = %g m\n', ...
    size(tgts,1),mat2str(tgts(:,2).'),yRef);

%% Echo of the whole scene on both trajectories
dT=complex(zeros(Q,N,C));
d0=complex(zeros(Q,N,C));
for j=1:size(tgts,1)
    dT=dT+echo_at(tgts(j,:),p.u+du_true,k,p,txv,rxv);
    d0=d0+echo_at(tgts(j,:),p.u,k,p,txv,rxv);
end

%% Best possible global correction: the reference target's exact phase error
[Mref,~]=sensitivity(tgts(3,:),p,k,txv,rxv);
phiRef=Mref.*reshape(du_true,1,N,1);
dCorr=dT.*exp(-1i*phiRef);

%% Residual phase per target, against the analytic prediction
rows=cell(0,6);
R=p.H-tgts(1,3);
for j=1:size(tgts,1)
    [Mj,~]=sensitivity(tgts(j,:),p,k,txv,rxv);
    phiTrue=Mj.*reshape(du_true,1,N,1);
    resid=phiTrue-phiRef;                                  % measured, from the model
    pred=2*k(round(Q/2))*du_true*(tgts(j,2)-yRef)/R;       % analytic at band centre
    rmsBefore=sqrt(mean(phiTrue.^2,'all'));
    rmsAfter =sqrt(mean(resid.^2,'all'));
    rows(end+1,:)={j,tgts(j,2),rmsBefore,rmsAfter, ...
        sqrt(mean(pred.^2)),20*log10(max(rmsAfter,1e-15)/rmsBefore)}; %#ok<AGROW>
    fprintf('y=%+5.1f m : phase rms %.4f -> %.4f rad | analytic residual %.4f rad\n', ...
        tgts(j,2),rmsBefore,rmsAfter,sqrt(mean(pred.^2)));
end
tbl=cell2table(rows,'VariableNames',{'target_id','y_m','phase_rms_before', ...
    'phase_rms_after','analytic_residual','reduction_db'});
writetable(tbl,fullfile(out,'multi_target.csv'));

%% Image domain: correcting by the reference geometry fixes the reference target
% The five-target scene above cannot be width-measured, because targets one metre
% apart merge at 0.5 m resolution and the profile peak is then a mixture. Each
% target is therefore imaged alone here, which isolates the question this section
% asks: does a correction derived at y = 0 help a target somewhere else?
yg=(-3.5:0.05:3.5)';
irows=cell(0,6);
for yv=[0 1 2]
    [~,it]=min(abs(tgts(:,2)-yv));
    tg=tgts(it,:);
    [~,ix]=min(abs(p.x-tg(1)));
    d1=echo_at(tg,p.u+du_true,k,p,txv,rxv);         % this target alone, with error
    d10=echo_at(tg,p.u,k,p,txv,rxv);                % this target alone, clean
    % Correct with the phase error predicted for the reference target's geometry,
    % which is what a global autofocus would apply everywhere.
    d1c=d1.*exp(-1i*phiRef);
    [wClean,pClean]=profile_width(p,tg,txv,rxv,k,yg,d10,ix);
    [wErr  ,pErr  ]=profile_width(p,tg,txv,rxv,k,yg,d1 ,ix);
    [wCorr ,pCorr ]=profile_width(p,tg,txv,rxv,k,yg,d1c,ix);
    irows(end+1,:)={tg(2),wClean,wErr,wCorr,pErr-pClean,pCorr-pClean}; %#ok<AGROW>
    fprintf('y=%+.0f m : width %.4f/%.4f/%.4f m | shift %+.3f / %+.3f m\n', ...
        tg(2),wClean,wErr,wCorr,pErr-pClean,pCorr-pClean);
end
it=cell2table(irows,'VariableNames',{'y_m','clean_width_m','error_width_m', ...
    'corrected_width_m','error_shift_m','corrected_shift_m'});
writetable(it,fullfile(out,'image_domain.csv'));

%% Figure: residual grows linearly with distance from the reference target
f=figure('Visible','off','Color','w','Position',[50 50 980 430]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;
plot(tbl.y_m,tbl.phase_rms_after,'o-','LineWidth',1.6,'MarkerSize',7); hold on;
plot(tbl.y_m,tbl.analytic_residual,'k--','LineWidth',1.2);
yline(pi/4,'--r','\pi/4');grid on;
xlabel('target y (m)');ylabel('residual phase rms (rad)');
title('Residual after one global correction');
legend({'measured from model','analytic 2k du dy/R','\pi/4'},'Location','northwest');
nexttile;
bar(categorical(string(tbl.y_m)),[tbl.phase_rms_before tbl.phase_rms_after]);
grid on;ylabel('phase rms (rad)');xlabel('target y (m)');
title('Before and after correction');
legend({'before','after global'},'Location','northeast');
exportgraphics(f,fullfile(out,'multi_target.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'multi_target.pdf'),'ContentType','vector');
close(f);

%% Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m'])),'Source changed during run');
metrics=struct('source_sha256',source,'cache_sha256',sar_sha256(cache), ...
 'matlab',version('-release'),'platform',computer,'targets',tgts, ...
 'velocity_fraction',a_true,'reference_y',yRef,'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);disp(it);
fprintf('ERROR_MULTI_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function d=echo_at(target,u,k,p,txv,rxv)
L=numel(u);
R=p.H-target(3);
a=(target(1)-txv(:).').^2;
b=(target(1)-rxv(:).').^2;
dy=(target(2)-u(:)).^2;
A=a+dy;B=b+dy;
z=2*p.H*target(3)-target(3)^2;
D=(A-z)./(sqrt(R^2+A)+p.H)+(B-z)./(sqrt(R^2+B)+p.H);
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function [M,G]=sensitivity(target,p,k,txv,rxv)
N=p.N;Q=numel(k);
R=p.H-target(3);
t=target(2)-p.u(:);
da=sqrt((target(1)-txv(:).').^2+t.^2+R^2);
db=sqrt((target(1)-rxv(:).').^2+t.^2+R^2);
G=-t.*(1./da+1./db);
M=zeros(Q,N,numel(txv));
for q=1:Q, M(q,:,:)=-k(q)*G; end
end

function [w,ypk]=profile_width(p,target,txv,rxv,k,yg,d,ix)
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-target(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
ax=(p.x(ix)-txv(:).').^2; bx=(p.x(ix)-rxv(:).').^2;
prof=zeros(numel(yg),1);
for iy=1:numel(yg)
    dy=(yg(iy)-p.u(:)).^2;
    A=ax+dy;B=bx+dy;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(iy)=abs(acc);
end
w=width_at(yg,prof);
[~,ip]=max(prof); ypk=yg(ip);
end

function w=width_at(g,a)
[~,im]=max(a);level=a(im)*10^(-3/20);
lo=find(a(1:im)<=level,1,'last');
k2=find(a(im:end)<=level,1);
if isempty(k2),hi=[];else,hi=im-1+k2;end
w=NaN;
if ~isempty(lo)&&~isempty(hi)
    xl=interp1(a(lo:lo+1),g(lo:lo+1),level);
    xr=interp1(a(hi-1:hi),g(hi-1:hi),level);
    w=xr-xl;
end
end
