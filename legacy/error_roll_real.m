%% Roll at the amplitudes the inertial record actually shows
%
% The synthetic cases in error_roll.m and error_roll_fix.m used 0.1 mrad/m and
% no constant offset. The delivered attitude record puts survey roll at 10 to 13
% mrad with a within-track rate of at most 0.09 mrad/m, so the honest test is a
% constant of that size plus that rate, both read from output/imu/summary.json
% rather than typed in.
%
% What changes at this amplitude: the roll phase k v phi spans about 79 rad across
% the array, roughly thirteen whole turns. A least-squares fit to the wrapped
% residual phase cannot recover that, and unwrapping along the virtual element axis
% becomes necessary. The dense fill of that axis, 0.02 m between distinct
% positions, gives 0.53 rad per step, well inside what unwrap can follow.
%
% Assumption under test, recorded here so it is not mistaken for a finding:
%   A1  the inertial unit is rigidly co-aligned with the array, so the attitude it
%       reports is the array attitude, and its calibration is good enough that the
%       residual is set by the 0.01 degree quantisation. Neither half is
%       established; see docs/imu-data.md.
%
% Predictions recorded before the run:
%   P1  Without unwrapping the estimator fails at this amplitude. With unwrapping
%       it recovers phi to better than 1e-5 rad.
%   P2  Correcting the full profile restores both widths and returns the peak to
%       0.5 m of the no-error position.
%   P3  Correcting only the varying part restores both widths and leaves the peak
%       at R phi_0 = 67 m, which is what an imaging chain without inertial aid
%       would deliver.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-roll-real');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
imu=fullfile(root,'output','imu','summary.json');
assert(isfile(imu),'Run tools/imu_stats.py first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Roll at the amplitudes the inertial record shows\n');
fprintf('执行：MATLAB R%s · %s · src/error_roll_real.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
fprintf('IMU_SUMMARY_SHA256 %s\n',sar_sha256(imu));
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

%% Amplitudes taken from the measured record, worst flight
S=load(cache,'p');p=S.p;
J=jsondecode(fileread(imu));
best=1;
for j=1:numel(J.runs)
    if J.runs(j).straight.roll_std_rad>J.runs(best).straight.roll_std_rad,best=j;end
end
run=J.runs(best);
phi0=run.straight.roll_std_rad;                      % rad, constant part
psi=run.per_track.upper_rad/p.track_m;               % rad/m, within-track rate
target=[0 0 -1.2];
R=p.H-target(3);                                     % slant range at nadir
fprintf('Source flight: %s\n',run.file);
fprintf('phi0 %.3f mrad (survey roll std), psi %.4f mrad/m (within-track upper bound)\n', ...
    phi0*1e3,psi*1e3);
fprintf('Predicted constant shift R*phi0 = %.1f m; phase span across array %.1f rad\n', ...
    R*phi0,2*pi/p.lambda*(max(p.tx+p.rx)-min(p.tx+p.rx))*phi0);

k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);v=(txv+rxv);

%% Echo: rolled and nominal
phi=(phi0+psi*p.u(:));
d=echo_roll(target,p.u,phi,k,p,txv,rxv);
    % The constant part of this roll moves the image by R*phi0 = 66.8 m, far outside
    % the imaging field. No image-domain method can tell that shift from a target
    % that far off axis, so the locator reports the shifted position and the
    % estimator treats the constant roll as a target offset. That is the section 12
    % degeneracy showing up in practice, not a defect of the locator.
    targetLoc=locate_target(p,d,k,txv,rxv);
    fprintf('[%s] located x %+.1f y %+.3f h %+.2f (field +-%.0f; predicted shift %.1f)\n', ...
        'compound',targetLoc(1),targetLoc(2),targetLoc(3),max(abs(p.x)),R*phi0);
    dNom=echo_roll(targetLoc,p.u,zeros(numel(p.u),1),k,p,txv,rxv);
PhiMeas=angle(d.*conj(dNom));                        % Q x N x C, wrapped

%% Estimation, with and without unwrapping along the virtual element axis
[~,is]=sort(v);
% Weight k_q v_c arranged as Q x C x 1 so it multiplies the Q x C x N phase
% stack directly. MATLAB expansion matches trailing dimensions, so a Q x C
% matrix would be read as 1 x Q x C and fail against Q x C x N.
M=reshape(k,1,[])'.*reshape(v(is),1,[]);             % Q x C, sorted channels
M3=reshape(M,size(M,1),size(M,2),1);
PhiS=permute(PhiMeas(:,:,is),[1 3 2]);               % Q x C x N
den=sum(M.^2,'all');
thetaRaw=squeeze(sum(sum(M3.*PhiS,1),2))/den;        % no unwrapping
thetaUnw=squeeze(sum(sum(M3.*unwrap(PhiS,[],2),1),2))/den;
phiTrue=phi(:);
eRaw=sqrt(mean((thetaRaw-phiTrue).^2));
eUnw=sqrt(mean((thetaUnw-phiTrue).^2));
fprintf('\nEstimator without unwrapping: rms error %.3e rad, gain %.4f\n', ...
    eRaw,thetaRaw(:).'*phiTrue/(phiTrue.'*phiTrue));
fprintf('Estimator with unwrapping   : rms error %.3e rad, gain %.6f\n', ...
    eUnw,thetaUnw(:).'*phiTrue/(phiTrue.'*phiTrue));
fprintf('Adjacent element phase step %.3f rad; the wrapped fit fails once that')
fprintf(' exceeds pi over the array span, not over one step.\n');

%% Three states of the imaging chain
% The image moves to about R phi_0 when the constant part is left in, so the
% cross-track grid and the along-track cut both have to follow it. Cutting along
% track at x = 0 while the image sits at 67 m would sample a sidelobe and report
% a width that means nothing.
xgFull=(-30:0.5:30)';xgShift=(36:0.5:96)';yh=(-2:0.05:2)';
states={'none','vary only','full'};
thetaList={zeros(size(thetaUnw)),thetaUnw-mean(thetaUnw),thetaUnw};
xGrids={xgShift,xgShift,xgFull};
rows=cell(0,9);pxStore=cell(1,3);pyStore=cell(1,3);xgStore=cell(1,3);
fprintf('\n%-10s %8s %7s %7s %8s %8s %7s\n', ...
    'state','x_width','x_pslr','x_islr','x_peak','y_width','y_islr');
for s=1:3
    th=thetaList{s};
    dFix=d.*exp(-1i*reshape(k,1,[])'.*reshape(v,1,1,[]).*reshape(th,1,numel(th),1));
    xg=xGrids{s};
    px=cut_x(p,target,xg,dFix,k,txv,rxv);[wx,psx,ilx,pkx]=sar_irf(xg,px);
    % Refine the cross-track peak. The coarse grid is 0.5 m, and a residual of a
    % third of a metre at 67 m is enough to bias an along-track cut taken there,
    % which is how a spurious doubling of the along-track width appeared once.
    xgFine=(pkx-2:0.1:pkx+2)';
    pf=cut_x(p,target,xgFine,dFix,k,txv,rxv);
    [~,im]=max(pf);pkx=xgFine(im);
    % Along track through the cross-track position the image actually reached.
    py=cut_y(p,[pkx,target(2),target(3)],yh,dFix,k,txv,rxv);
    [wy,psy,ily,pky]=sar_irf(yh,py);
    pxStore{s}=px;pyStore{s}=py;xgStore{s}=xg;
    rows(end+1,:)={states{s},wx,psx,ilx,pkx,wy,psy,ily,pky};
    fprintf('%-10s %8.3f %7.2f %7.2f %+8.2f %8.4f %7.2f\n', ...
        states{s},wx,psx,ilx,pkx,wy,ily);
end

%% Clean reference, on the grid where the clean peak actually lies
dClean=dNom;
px0=cut_x(p,target,xgFull,dClean,k,txv,rxv);[wx0,psx0,ilx0,pkx0]=sar_irf(xgFull,px0);
py0=cut_y(p,target,yh,dClean,k,txv,rxv);[wy0,psy0,ily0,pky0]=sar_irf(yh,py0);
fprintf('%-10s %8.3f %7.2f %7.2f %+8.2f %8.4f %7.2f\n', ...
    'clean',wx0,psx0,ilx0,pkx0,wy0,ily0);

tbl=cell2table(rows,'VariableNames',{'state','x_width_m','x_pslr_db','x_islr_db', ...
    'x_peak_m','y_width_m','y_pslr_db','y_islr_db','y_peak_m'});
tbl.x_shift_m=tbl.x_peak_m-pkx0;
tbl.y_shift_m=tbl.y_peak_m-pky0;
tbl=tbl(:,{'state','x_width_m','x_pslr_db','x_islr_db','x_shift_m', ...
    'y_width_m','y_islr_db','y_shift_m'});
writetable(tbl,fullfile(out,'realistic.csv'));
disp(tbl);

%% Diagnostic: the two components at the same amplitudes, separately
% The compound case degrades along track far more than the varying part alone did
% in the earlier experiment, so the constant and varying parts are run on their own
% to see which one is responsible. The cross-track position each one lands on is
% predicted rather than searched: R times the mean of its profile.
diag=cell(0,3);
for c=1:2
    if c==1
        ph=phi0*ones(numel(p.u),1); nm='constant only';
    else
        ph=psi*p.u(:); nm='varying only';
    end
    dd=echo_roll(target,p.u,ph,k,p,txv,rxv);
    xAt=target(1)+R*mean(ph);
    yy=cut_y(p,[xAt,target(2),target(3)],yh,dd,k,txv,rxv);
    [wyD,~,ilyD,pkyD]=sar_irf(yh,yy);
    diag(end+1,:)={nm,wyD,ilyD};
    fprintf('%-14s x at %+7.2f | y width %.4f  ISLR %.2f  shift %+.3f\n', ...
        nm,xAt,wyD,ilyD,pkyD-target(2));
    if c==1,pyConst=yy;else,pyVar=yy;end
end
writetable(cell2table(diag,'VariableNames',{'component','y_width_m','y_islr_db'}), ...
    fullfile(out,'components.csv'));

%% Residual phase of the full correction
dFull=d.*exp(-1i*reshape(k,1,[])'.*reshape(v,1,1,[]).*reshape(thetaUnw,1,numel(thetaUnw),1));
PhiAfter=angle(dFull.*conj(dClean));
fprintf('Full correction residual phase: rms %.3e rad, max %.3e rad\n', ...
    sqrt(mean(PhiAfter(:).^2)),max(abs(PhiAfter(:))));

%% Figure
f=figure('Visible','off','Color','w','Position',[40 40 1080 700]);
tiledlayout(2,2,'Padding','compact','TileSpacing','compact');
ttl={'no correction','varying part only'};
for s=1:2
    nexttile;hold on;
    plot(xgStore{s},pxStore{s}/max(pxStore{s}),'--','LineWidth',1.3);
    xline(target(1),':k');xline(R*phi0,':r');
    grid on;xlim([36 96]);
    xlabel('cross track x (m)');ylabel('normalised');
    title(sprintf('Cross track, %s (peak %+.1f m, R\\phi_0 = %.1f m)', ...
        ttl{s},tbl.x_shift_m(s),R*phi0));
end
nexttile;hold on;
plot(xgFull,pxStore{3}/max(pxStore{3}),'-.','LineWidth',1.3);
xline(target(1),':k');grid on;xlim([-20 20]);
xlabel('cross track x (m)');ylabel('normalised');
title('Cross track, full correction');
nexttile;hold on;
plot(yh,py0/max(py0),'k-','LineWidth',1.5);
plot(yh,pyVar/max(pyVar),'--','LineWidth',1.2);
plot(yh,pyConst/max(pyConst),'-.','LineWidth',1.2);
plot(yh,pyStore{1}/max(pyStore{1}),':','LineWidth',1.6);
xline(target(2),':k');grid on;xlim([-2 2]);
xlabel('along track y (m)');ylabel('normalised');
title('Along track: the two parts and their sum');
legend({'clean','varying only','constant only','both'},'Location','northeast');
exportgraphics(f,fullfile(out,'realistic.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'realistic.pdf'),'ContentType','vector');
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
 'cache_sha256',sar_sha256(cache),'imu_summary_sha256',sar_sha256(imu), ...
 'matlab',version('-release'),'platform',computer, ...
 'flight',run.file,'phi0_rad',phi0,'psi_rad_per_m',psi, ...
 'predicted_shift_m',R*phi0, ...
 'estimate_rms_no_unwrap',eRaw,'estimate_rms_unwrapped',eUnw, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_ROLL_REAL_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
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
% The cross-track coordinate is used as given, not snapped to the image grid.
% Snapping was harmless while the image sat at x = 0, but once the constant roll
% moves it to tens of metres the nearest grid point is 24 m and the along-track
% cut lands far off the response. That produced an along-track width twice the
% true value and an ISLR of -0.1 dB before the cause was found.
ax=(target(1)-txv(:).').^2; bx=(target(1)-rxv(:).').^2;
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
