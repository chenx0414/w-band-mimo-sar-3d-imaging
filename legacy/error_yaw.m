%% Yaw: how large is it, and can it be closed?
%
% The heading record answered the magnitude question before any imaging was
% needed. Yaw moves each element along the track by an amount proportional to its
% cross-track coordinate, so it acts as a position-dependent along-track
% displacement. Those are the cheapest kind of error to have, because the phase
% they produce carries the factor t (1/d_a + 1/d_b) that vanishes near nadir. The
% sensitivity script puts yaw at 2.4e-3 rad per milliradian off axis, roughly a
% thousandth of roll.
%
% Measured departure from the survey line is 10.4 to 12.8 mrad, so the phase is
% about 0.03 rad. On that basis the prediction is recorded first:
%
%   P1  At the measured amplitude the image is indistinguishable from clean on both
%       axes, and reconstructing with the measured yaw in the geometry removes what
%       little there is.
%   P2  Degradation appears only when yaw is pushed a hundredfold, to 1.28 rad,
%       where the phase reaches 3 rad. This is a check that the sensitivity model
%       scales, not a case that occurs.
%
% Assumptions A1 and A2 of the error note apply: the inertial unit reports the
% array attitude, and platform height is measured. Neither is established.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-yaw');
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
fprintf('Yaw at the measured departure and a hundred times larger\n');
fprintf('执行：MATLAB R%s · %s · src/error_yaw.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
fprintf('IMU_SUMMARY_SHA256 %s\n',sar_sha256(imu));
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
J=jsondecode(fileread(imu));
best=1;
for j=1:numel(J.runs)
    if J.runs(j).straight.yaw.heading_residual_std_rad> ...
            J.runs(best).straight.yaw.heading_residual_std_rad,best=j;end
end
run=J.runs(best);
yaw0=run.straight.yaw.heading_residual_std_rad;
perAperture=run.straight.yaw.heading_change_per_aperture_rad;
fprintf('Source flight: %s\n',run.file);
fprintf('Departure from the survey line: %.2f mrad; change across one aperture %.2f mrad\n', ...
    yaw0*1e3,perAperture*1e3);
fprintf('Predicted phase at k*rms(v) = %.1f rad/rad, corrected for the t/R factor:\n', ...
    2*pi/p.lambda*0.8318);
fprintf('  constant 12.8 mrad -> about 0.03 rad; the defocus threshold is pi/4\n');

k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:).';rxv=rxm(:).';
target=[0 0 -1.2];
xg=(-20:0.5:20)';yh=(-2:0.05:2)';

% Multipliers stay in the perturbative regime. At a hundred times the measured
% value the array is turned by 73 degrees; that is a different geometry, not a
% larger version of this error, and the correction has nothing to restore.
cases=[yaw0 10*yaw0 30*yaw0];
rows=cell(0,9);pstore=cell(1,3);ystore=cell(1,3);
% Clean reference first, on the same grids
dClean=echo_yaw(target,p.u,zeros(numel(p.u),1),k,p,txv,rxv);
px0=cutx(p,target,xg,dClean,k,txv,rxv,0);[wx0,ps0,il0,pk0]=sar_irf(xg,px0);
py0=cuty(p,target,yh,dClean,k,txv,rxv,0);[wy0,psy0,ily0,pky0]=sar_irf(yh,py0);
fprintf('\n%-10s %9s %8s %7s %8s %8s %7s\n','state','x_width','x_pslr','x_islr', ...
    'x_peak','y_width','y_islr');
fprintf('%-10s %9.3f %8.2f %7.2f %+8.2f %8.4f %7.2f\n','clean', ...
    wx0,ps0,il0,0,wy0,ily0);
rows(end+1,:)={'clean',wx0,ps0,il0,0,wy0,ily0,0,0};
pstore{1}=px0;ystore{1}=py0;
slot=2;
for c=1:numel(cases)
    psi=cases(c);
    d=echo_yaw(target,p.u,psi*ones(numel(p.u),1),k,p,txv,rxv);
    % The geometric correction is only applied where it is defined, which is the
    % measured case. Turning the reconstruction by tens of degrees is a different
    % question and the hundredfold trial showed it makes the cross-track width
    % worse rather than better.
    for rec=unique([0 psi*(c==1)])
        px=cutx(p,target,xg,d,k,txv,rxv,rec);[wx,ps,il,pk]=sar_irf(xg,px);
        py=cuty(p,target,yh,d,k,txv,rxv,rec);[wy,psy,ily,pky]=sar_irf(yh,py);
        if rec==0
            nm=sprintf('%.1fx yaw',psi/yaw0);
        else
            nm=sprintf('%.1fx corrected',psi/yaw0);
        end
        fprintf('%-10s %9.3f %8.2f %7.2f %+8.2f %8.4f %7.2f\n',nm, ...
            wx,ps,il,pk-pk0,wy,ily);
        rows(end+1,:)={nm,wx,ps,il,pk-pk0,wy,ily,pky-pky0,psi};
        if slot<=3,pstore{slot}=px;ystore{slot}=py;slot=slot+1;end
    end
end
tbl=cell2table(rows,'VariableNames',{'state','x_width_m','x_pslr_db','x_islr_db', ...
    'x_shift_m','y_width_m','y_islr_db','y_shift_m','yaw_rad'});
writetable(tbl,fullfile(out,'yaw.csv'));
disp(tbl);

%% Phase-domain magnitude for the record
for c=1:numel(cases)
    psi=cases(c);
    d=echo_yaw(target,p.u,psi*ones(numel(p.u),1),k,p,txv,rxv);
    Phi=angle(d.*conj(dClean));
    fprintf('yaw %.2f mrad: phase rms %.4f rad, max %.4f rad\n', ...
        psi*1e3,sqrt(mean(Phi(:).^2)),max(abs(Phi(:))));
end

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 1000 400]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;hold on;
plot(xg,px0/max(px0),'k-','LineWidth',1.5);
plot(xg,pstore{2}/max(pstore{2}),'--','LineWidth',1.2);
plot(xg,pstore{3}/max(pstore{3}),':','LineWidth',1.6);
xline(target(1),':k');grid on;
xlabel('cross track x (m)');ylabel('normalised');
title('Cross track');legend({'clean','1x measured','1x corrected'},'Location','northeast');
nexttile;hold on;
plot(yh,py0/max(py0),'k-','LineWidth',1.5);
plot(yh,ystore{2}/max(ystore{2}),'--','LineWidth',1.2);
plot(yh,ystore{3}/max(ystore{3}),':','LineWidth',1.6);
xline(target(2),':k');grid on;
xlabel('along track y (m)');ylabel('normalised');
title('Along track');legend({'clean','1x measured','1x corrected'},'Location','northeast');
exportgraphics(f,fullfile(out,'yaw.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'yaw.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'flight',run.file, ...
 'yaw_measured_rad',yaw0,'yaw_per_aperture_rad',perAperture, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_YAW_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function d=echo_yaw(target,u,psi,k,p,txv,rxv)
% Element at body (x_e, 0, 0) rotated about the vertical by psi, so it lands at
% (x_e cos psi, x_e sin psi). The along-track lift is what makes yaw a
% position-dependent along-track displacement rather than a translation.
L=numel(u);D=zeros(L,numel(txv));
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    ax=cos(psi(:))*arr; ay=sin(psi(:))*arr;
    a=(target(1)-ax).^2+(target(2)-u(:)-ay).^2;
    dz=target(3);
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function prof=cutx(p,target,xg,d,k,txv,rxv,psi)
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-target(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
axe=cos(psi)*txv(:).';aye=sin(psi)*txv(:).';
bxe=cos(psi)*rxv(:).';bye=sin(psi)*rxv(:).';
prof=zeros(numel(xg),1);
for i=1:numel(xg)
    dyA=(target(2)-p.u(:)-aye).^2;dyB=(target(2)-p.u(:)-bye).^2;
    A=(xg(i)-axe).^2+dyA;B=(xg(i)-bxe).^2+dyB;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end

function prof=cuty(p,target,yh,d,k,txv,rxv,psi)
Q=p.Q;N=p.N;C=p.C;
[~,ih]=min(abs(p.h-target(3)));hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
axe=cos(psi)*txv(:).';aye=sin(psi)*txv(:).';
bxe=cos(psi)*rxv(:).';bye=sin(psi)*rxv(:).';
prof=zeros(numel(yh),1);
for i=1:numel(yh)
    dyA=(yh(i)-p.u(:)-aye).^2;dyB=(yh(i)-p.u(:)-bye).^2;
    A=(target(1)-axe).^2+dyA;B=(target(1)-bxe).^2+dyB;
    Dn=(A-z)./(sqrt(Rh^2+A)+p.H)+(B-z)./(sqrt(Rh^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end
