%% Can the one-dimensional error model be inverted from data, and at what archive granularity?
% The error note derives Phi(q,l,c) = -k_q G(l,c) du_l with G = -t(1/d_a + 1/d_b)
% and t = y_p - u_l. For a target at a known position this is a linear observation
% of du_l, so the inversion is a per-position least-squares scalar, not an
% optimisation. That is what makes this test cheap enough to run across three
% data representations:
%
%   raw           all 925 positions, each with its own du_l
%   long window   the 4 m archive, 11 groups, so only a block average is visible
%   short block   the 0.5 m archive, 29 groups
%
% The comparison answers the open question from the autofocus reading note: does
% along-track summation destroy the ability to estimate phase error?
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-estimate');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Inverting the one-dimensional error model from three data representations\n');
fprintf('执行：MATLAB R%s · %s · src/error_estimate.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx); txv=txm(:); rxv=rxm(:);
target_true=[0 0.037 -1.23];                      % TRUTH:SCENE off-grid
a_true=0.02;
du_true=a_true*p.u;

% The algorithm sees only the echo. It locates the scatterer from the image and
% builds its replica there; the true position is used to generate the world and,
% later, to score. Previously the replica was built at the answer, which made the
% residual a measure of an assumption rather than of the data.
dT=echo_at(target_true,p.u+du_true,k,p,txv,rxv); % Q x N x C
target=locate_target(p,dT,k,txv,rxv);
fprintf('Located at x %+.2f y %+.3f h %+.2f m (truth y %.2f)\n', ...
    target(1),target(2),target(3),target_true(2));
d0=echo_at(target,p.u,k,p,txv,rxv);              % nominal

% Sensitivity matrix for the model: M(q,l,c) = -k_q G(l,c).
[M,G]=sensitivity(target,p,k,txv,rxv);
sens=sqrt(sum(sum(M.^2,1),3));                   % 1 x N
sens=sens(:);
fprintf('Sensitivity range %.3e .. %.3e; positions below 1%% of max: %d of %d\n', ...
    min(sens),max(sens),sum(sens<0.01*max(sens)),N);

%% Three representations
[groups,names]=representations(p);
rows=cell(0,6);
est=cell(numel(names),1);
for gi=1:numel(groups)
    grp=groups{gi};
    % Group the exact differential the same way the archive groups the data.
    z=complex(zeros(numel(grp),Q,C));
    b=complex(zeros(numel(grp),Q,C));
    for j=1:numel(grp)
        idx=grp{j};
        z(j,:,:)=sum(dT(:,idx,:),2);
        b(j,:,:)=sum(d0(:,idx,:),2);
    end
    % Residual phase of the group ratio; the group mean of G is the model's
    % sensitivity for that group.
    ratio=z./b;
    phi=angle(ratio);                                   % groups x Q x C
    Mg=complex(zeros(numel(grp),Q,C));
    for j=1:numel(grp)
        Mg(j,:,:)=mean(M(:, grp{j}, :),2);              % group-averaged sensitivity
    end
    % Least squares per group, with a small ridge for the near-abeam null.
    Mv=reshape(Mg,numel(grp),[]); pv=reshape(phi,numel(grp),[]);
    num=sum(real(Mv).*real(pv)+imag(Mv).*imag(pv),2);
    den=sum(abs(Mv).^2,2);
    lam=1e-6*max(den);
    du_g=num./(den+lam);
    % Map group estimates back to positions: each position takes its group value.
    du_pos=zeros(N,1);
    for j=1:numel(grp), du_pos(grp{j})=du_g(j); end
    est{gi}=du_pos;
    % Metrics
    err=du_pos-du_true;
    relerr=norm(err)/norm(du_true);
    % How much of the true variation survives after group averaging? A group
    % average cannot represent within-group structure, so compare against the
    % best possible group-constant approximation.
    du_best=zeros(N,1);
    for j=1:numel(grp), du_best(grp{j})=mean(du_true(grp{j})); end
    relerr_best=norm(du_best-du_true)/norm(du_true);
    rows(end+1,:)={names{gi},numel(grp),relerr,relerr_best, ...
        max(abs(err))*1e3, 20*log10(norm(err)/norm(du_true))}; %#ok<AGROW>
    fprintf('%-16s groups %3d | rel err %.3e | best possible %.3e | max err %.2f mm\n', ...
        names{gi},numel(grp),relerr,relerr_best,max(abs(err))*1e3);
end
tbl=cell2table(rows,'VariableNames',{'representation','groups', ...
    'relative_error','best_possible_error','max_error_mm','error_db'});
writetable(tbl,fullfile(out,'estimation.csv'));

%% Correction: does removing the estimate restore focus?
% Only the raw and short-block representations are reconstructed; the long
% window is excluded because its group count is too low to represent the error
% at all, which the table above already shows.
corr=cell(0,4);
for gi=[1 numel(names)]
    du_hat=est{gi};
    [Mh,~]=sensitivity(target,p,k,txv,rxv);
    % Predicted phase error per (q, l, c); the correction is applied per position,
    % so this stays a Q x N x C tensor and must not be summed over the track axis.
    phiHat=Mh.*reshape(du_hat,1,N,1);
    dcorr=dT.*exp(-1i*phiHat);
    rms_before=sqrt(mean(angle(dT.*conj(d0)).^2,'all'));
    rms_after=sqrt(mean(angle(dcorr.*conj(d0)).^2,'all'));
    corr(end+1,:)={names{gi},rms_before,rms_after, ...
        20*log10(rms_after/rms_before)}; %#ok<AGROW>
    fprintf('%-16s residual phase %.4f -> %.4f rad (%.1f dB)\n', ...
        names{gi},rms_before,rms_after,20*log10(rms_after/rms_before));
end
ct=cell2table(corr,'VariableNames',{'representation','phase_before_rad', ...
    'phase_after_rad','phase_reduction_db'});
writetable(ct,fullfile(out,'correction.csv'));

%% Image domain: does the correction restore the along-track response?
% Only the short-block estimate is reconstructed, since it is the representation
% that survives estimation and the one a real system would archive for autofocus.
yg=(-3:0.05:3)';
[ix]=1;                              % x of the target voxel
wClean=profile_width(p,target,txv,rxv,k,yg,d0,ix);
wErr  =profile_width(p,target,txv,rxv,k,yg,dT,ix);
du_hat=est{numel(names)};
[Mh,~]=sensitivity(target,p,k,txv,rxv);
dShort=dT.*exp(-1i*Mh.*reshape(du_hat,1,N,1));
wCorr =profile_width(p,target,txv,rxv,k,yg,dShort,ix);
img=cell2table({wClean,wErr,wCorr},'VariableNames', ...
    {'clean_m','with_error_m','after_correction_m'});
writetable(img,fullfile(out,'image_domain.csv'));
fprintf('Image width: clean %.4f m, with error %.4f m, corrected %.4f m\n', ...
    wClean,wErr,wCorr);

%% Figure: true versus estimated du for each representation
f=figure('Visible','off','Color','w','Position',[50 50 1000 430]);hold on;
plot(p.u,du_true*1e3,'k-','LineWidth',2);
giRaw=1; giShort=numel(names);
plot(p.u,est{giRaw}*1e3,'-','Color',[0.85 0.33 0.10],'LineWidth',1.4);
plot(p.u,est{giShort}*1e3,'s','Color',[0.00 0.45 0.74],'LineWidth',1.2, ...
    'MarkerSize',3,'MarkerFaceColor',[0.00 0.45 0.74]);
grid on;xlabel('Along track position u (m)');ylabel('du (mm)');
title(sprintf('True and estimated position error, velocity %.0f%%',a_true*100));
legend({'true','raw (925)','short block (29)'},'Location','northwest');
exportgraphics(f,fullfile(out,'estimate.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'estimate.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'target',target, ...
 'velocity_fraction',a_true,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);disp(ct);
fprintf('ERROR_ESTIMATE_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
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
% M(q,l,c) = -k_q G(l,c) is the linear map from du_l to the residual phase.
N=p.N;C=numel(txv);Q=numel(k);
R=p.H-target(3);
t=target(2)-p.u(:);
da=sqrt((target(1)-txv(:).').^2+t.^2+R^2);
db=sqrt((target(1)-rxv(:).').^2+t.^2+R^2);
G=-t.*(1./da+1./db);                      % N x C
M=zeros(Q,N,C);
for q=1:Q, M(q,:,:)=-k(q)*G; end
end

function w=profile_width(p,target,txv,rxv,k,yg,d,ix)
% Along-track cut at the target voxel using the exact bistatic replica.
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

function [groups,names]=representations(p)
% Position indices for each representation. The raw case gives every position its
% own unknown; the two archives group positions exactly as they store them.
groups={};names={};
groups{end+1}=num2cell(1:p.N);names{end+1}='raw (925 positions)';
w=cell(1,p.M);
for j=1:p.M, w{j}=p.starts(j):(p.starts(j)+p.n-1); end
groups{end+1}=w;names{end+1}='long window (4 m)';
b=cell(1,numel(1:p.nb:p.N));
for j=1:numel(b)
    st=1+(j-1)*p.nb;
    b{j}=st:min(st+p.nb-1,p.N);
end
groups{end+1}=b;names{end+1}='short block (0.5 m)';
end
