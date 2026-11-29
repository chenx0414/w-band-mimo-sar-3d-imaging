%% Can one one-dimensional roll model correct both image axes at once?
% The along-track work showed that a single one-dimensional displacement model
% can be inverted from data and corrected by multiplying the predicted phase.
% Roll couples two axes, which raised the question whether the same one-dimensional
% treatment still applies.
%
% The distinction that matters: coupling and correctability are different things.
% Coupling says the error signature touches both axes, so a residual cannot be
% attributed to one degree of freedom and several simultaneous errors cannot be
% separated. Correctability asks whether removing the recognised phase restores
% the image, and since the error is exactly k v phi(u) with one unknown function
% phi(u), a single one-dimensional estimate should remove it entirely.
%
% Predictions recorded before running:
%   Q1  Estimating phi(u) per position from the residual phase and applying it
%       restores the cross-track width from 5.46 m back to 4.91 m.
%   Q2  It simultaneously restores the along-track width from 0.56 m to 0.505 m,
%       because the same phase term is what shifted each element along track.
%   Q3  The constant component of phi cannot be recovered from the image; the
%       estimate differs from the truth by a constant, which leaves a residual
%       cross-track shift and no residual defocus.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-roll-fix');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('One one-dimensional roll model against both image axes\n');
fprintf('执行：MATLAB R%s · %s · src/error_roll_fix.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
v=(txv+rxv);
target_true=[0 0 -1.2];                            % TRUTH:SCENE
rate=0.1e-3;                                     % rad/m, the case that failed

%% Two cases, differing only in what the estimator is allowed to correct
% A: pure rate. The profile has zero mean, so nothing is withheld.
% B: rate plus a constant. The constant is withheld from the correction, which
%    is what ignoring it amounts to. The open question is whether that costs
%    resolution or only position.
cases=struct('name',{'rate','rate plus constant'}, ...
    'profile',{@(u) rate*u, @(u) 3e-4+rate*u}, ...
    'withhold',{false,true});
xg=(-30:0.5:30)';yh=(-2:0.05:2)';
rows=cell(0,9);fits=struct();pxErr=cell(1,2);pxFix=cell(1,2);pyErr=cell(1,2);pyFix=cell(1,2);
for ic=1:numel(cases)
    phi=cases(ic).profile(p.u);phi=phi(:);
    d=echo_roll(target_true,p.u,phi,k,p,txv,rxv);
    % The algorithm sees only the echo. It locates the scatterer from the image and
    % builds its replica there; this weight is k*v, which carries no target position
    % at all, so unlike the along-track case there is no t/t' singularity to worry
    % about. The prediction is that this costs almost nothing.
    target=locate_target(p,d,k,txv,rxv);
    fprintf('[%s] located x %+.2f y %+.3f h %+.2f m (truth y %.3f)\n', ...
        cases(ic).name,target(1),target(2),target(3),target_true(2));
    dNom=echo_roll(target,p.u,zeros(size(p.u)),k,p,txv,rxv);   % nominal replica
    PhiMeas=angle(d.*conj(dNom));                    % Q x N x C
    M=reshape(k,1,[])' .*reshape(v,1,1,[]);          % Q x 1 x C
    num=squeeze(sum(sum(M.*PhiMeas,3),1));
    den=squeeze(sum(sum(M.^2,3),1));
    % squeeze does nothing to a two-dimensional array, so num stays a row vector;
    % forcing a column prevents theta-phi from broadcasting into an N-by-N matrix,
    % which silently prints one line per element instead of one.
    theta=num./den;theta=theta(:);                   % correction profile
    thetaApplied=theta;
    if cases(ic).withhold,thetaApplied=theta-mean(theta);end % drop the constant
    % theta comes out equal to phi itself, not to its negative: the model sign
    % follows from PhiMeas = angle(d conj(d_nom)) with M = +k v.
    fprintf('\n[%s] estimator gain %.6f, offset %.3e rad, rms(theta-phi) %.3e rad\n', ...
        cases(ic).name,theta.'*phi/(phi.'*phi),mean(theta-phi),sqrt(mean((theta-phi).^2)));
    % Sign check: PhiMeas = angle(d conj(d_nom)) = k v phi, so the path changed
    % by -v phi and the correction that restores the nominal path is exp(-i k v phi).
    corr=exp(-1i*reshape(k,1,[])' .*reshape(v,1,1,[]) ...
        .*reshape(thetaApplied,1,numel(thetaApplied),1));
    dFix=d.*corr;
    pxE=cut_x(p,target,xg,d,k,txv,rxv);   [wxE,psxE,ilxE,pkxE]=sar_irf(xg,pxE);
    pyE=cut_y(p,target,yh,d,k,txv,rxv);   [wyE,~,~,pkyE]=sar_irf(yh,pyE);
    pxF=cut_x(p,target,xg,dFix,k,txv,rxv);[wxF,psxF,ilxF,pkxF]=sar_irf(xg,pxF);
    pyF=cut_y(p,target,yh,dFix,k,txv,rxv);[wyF,~,~,pkyF]=sar_irf(yh,pyF);
    pxErr{ic}=pxE;pxFix{ic}=pxF;pyErr{ic}=pyE;pyFix{ic}=pyF;
    rows(end+1,:)={cases(ic).name,'error',wxE,psxE,ilxE,pkxE,wyE,pkyE,0};
    rows(end+1,:)={cases(ic).name,'corrected',wxF,psxF,ilxF,pkxF,wyF,pkyF,0};
    PhiAfter=angle(dFix.*conj(dNom));
    fprintf('    residual phase rms %.3e rad (was %.3e)\n', ...
        sqrt(mean(PhiAfter(:).^2)),sqrt(mean(PhiMeas(:).^2)));
    fits(ic).case=cases(ic).name;
    fits(ic).theta_gain=theta.'*phi/(phi.'*phi);
    fits(ic).theta_offset=mean(theta-phi);
    fits(ic).theta_rms_error=sqrt(mean((theta-phi).^2));
    fits(ic).withheld=mean(theta)*cases(ic).withhold;
    fits(ic).residual_phase_rms=sqrt(mean(PhiAfter(:).^2));
    fits(ic).error_width_x=wxE;fits(ic).corrected_width_x=wxF;
    fits(ic).error_width_y=wyE;fits(ic).corrected_width_y=wyF;
    fits(ic).corrected_peak_x=pkxF;fits(ic).corrected_peak_y=pkyF;
end
% clean reference
dClean=echo_roll(target,p.u,zeros(size(p.u)),k,p,txv,rxv);
px0=cut_x(p,target,xg,dClean,k,txv,rxv);[wx0,psx0,ilx0,pkx0]=sar_irf(xg,px0);
py0=cut_y(p,target,yh,dClean,k,txv,rxv);[wy0,psy0,ily0,pky0]=sar_irf(yh,py0);
fprintf('\n%-20s %-10s %8s %7s %7s %7s %8s %7s\n', ...
    'case','state','x_width','x_pslr','x_islr','x_shift','y_width','y_shift');
fprintf('%-20s %-10s %8.3f %7.2f %7.2f %+7.2f %8.4f %+7.3f\n','-','clean', ...
    wx0,psx0,ilx0,0,wy0,0);
dev=zeros(size(rows,1),2);
for i=1:size(rows,1)
    dev(i,:)=[rows{i,6}-pkx0,rows{i,8}-pky0];
    fprintf('%-20s %-10s %8.3f %7.2f %7.2f %+7.2f %8.4f %+7.3f\n',rows{i,1},rows{i,2}, ...
        rows{i,3},rows{i,4},rows{i,5},dev(i,1),rows{i,7},dev(i,2));
end
tbl=cell2table(rows,'VariableNames',{'case','state','x_width_m','x_pslr_db', ...
    'x_islr_db','x_peak_m','y_width_m','y_peak_m','unused'});
tbl.x_shift_m=dev(:,1);tbl.y_shift_m=dev(:,2);
tbl=tbl(:,{'case','state','x_width_m','x_pslr_db','x_islr_db','x_shift_m', ...
    'y_width_m','y_shift_m'});
writetable(tbl,fullfile(out,'correction.csv'));

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 1020 760]);
tiledlayout(2,2,'Padding','compact','TileSpacing','compact');
ttl={'rate only','rate plus constant (constant withheld)'};
for ic=1:2
    nexttile;hold on;
    plot(xg,px0/max(px0),'k-','LineWidth',1.6);
    plot(xg,pxErr{ic}/max(pxErr{ic}),'--','LineWidth',1.3);
    plot(xg,pxFix{ic}/max(pxFix{ic}),'-.','LineWidth',1.3);
    xline(target(1),':k');grid on;xlim([-20 20]);
    xlabel('cross track x (m)');ylabel('normalised');title(['Cross track, ' ttl{ic}]);
    legend({'clean','with error','corrected'},'Location','northeast');
    nexttile;hold on;
    plot(yh,py0/max(py0),'k-','LineWidth',1.6);
    plot(yh,pyErr{ic}/max(pyErr{ic}),'--','LineWidth',1.3);
    plot(yh,pyFix{ic}/max(pyFix{ic}),'-.','LineWidth',1.3);
    xline(target(2),':k');grid on;xlim([-2 2]);
    xlabel('along track y (m)');ylabel('normalised');title(['Along track, ' ttl{ic}]);
    legend({'clean','with error','corrected'},'Location','northeast');
end
exportgraphics(f,fullfile(out,'correction.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'correction.pdf'),'ContentType','vector');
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
 'platform',computer,'target',target,'roll_rate',rate, ...
 'estimates',{fits},'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);
fprintf('ERROR_ROLL_FIX_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function d=echo_roll(target,u,phi,k,p,txv,rxv)
L=numel(u);
D=zeros(L,numel(txv));
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    ax=cos(phi(:))*arr;
    az=-sin(phi(:))*arr;
    a=(target(1)-ax).^2+(target(2)-u(:)).^2;
    dz=target(3)-az;
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function prof=cut_x(p,target,xg,d,k,txv,rxv)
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
