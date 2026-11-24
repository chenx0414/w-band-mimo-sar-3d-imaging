%% Inject a known platform position error and test the one-dimensional prediction
% The echo is generated at the true platform positions u + du while reconstruction
% uses the nominal positions u, which is the real situation when a system trusts
% its navigation solution. Three predictions were recorded before this ran:
%
%   P1  A constant position offset only translates the along-track image.
%   P2  A velocity error defocuses through a quadratic phase, with tolerance
%       2.04 percent over a 14 m aperture and 25.0 percent over 4 m.
%   P3  The applied phase error is k_q * du_l * t_l * (1/d_a + 1/d_b), the same
%       expression the model derives, so an end-to-end comparison is meaningful.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-inject');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Injected platform position error against the one-dimensional model\n');
fprintf('执行：MATLAB R%s · %s · src/error_inject.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;
yg=(min(p.ym):0.05:max(p.ym))';NY=numel(yg);
[txm,rxm]=ndgrid(p.tx,p.rx);
txv=txm(:);rxv=rxm(:);                       % 576 pairs, tx fastest
% Two targets. The centred one sits on the aperture centre, where the quadratic
% phase prediction applies and the tolerance table is comparable. The off-axis one
% exercises the case a real scene presents, where the error also shifts the peak.
targets=[[0 0 -1.2];[11.3 3.7 -1.2]];
fprintf('%d pairs, %d positions, %d frequencies\n',C,N,Q);

%% Cases: what each should show, stated before the numbers are known
cases={'constant 2 mm','const',2e-3; ...
       'velocity 1 %','linear',1e-2; ...
       'velocity 2 %','linear',2e-2; ...
       'velocity 5 %','linear',5e-2; ...
       'velocity 25 %','linear',25e-2};

rows=cell(0,9);
for ti=1:size(targets,1)
    target=targets(ti,:);
    for i=1:size(cases,1)
        name=cases{i,1};kind=cases{i,2};amp=cases{i,3};
        du=series_for(kind,amp,p.u);
        r=case_metrics(p,target,txv,rxv,k,yg,du);
        rows(end+1,:)={ti,name,kind,amp,r.width_m,r.peak_rel,r.peak_y_m, ...
            r.shift_m,r.phase_rms_rad}; %#ok<AGROW>
        fprintf('T%d %-14s width %.4f m  peak %.3f at y=%+.2f  rms phase %.3f rad\n', ...
            ti,name,r.width_m,r.peak_rel,r.peak_y_m,r.phase_rms_rad);
    end
end
tbl=cell2table(rows,'VariableNames',{'target_id','case','kind','amplitude', ...
    'y_3db_width_m','peak_relative','peak_y_m','peak_shift_m','phase_error_rms_rad'});
writetable(tbl,fullfile(out,'injection.csv'));

%% Velocity sweep: measure where focus actually degrades
% The zero-error reference is computed once; every sweep point is compared to it.
sweep=[0 0.01 0.02 0.03 0.05 0.08 0.12];
cleanProf=profile_for(p,targets(1,:),txv,rxv,k,yg,zeros(size(p.u)));
cleanW=width_at(yg,cleanProf);
srows=cell(0,5);
for a=sweep
    if a==0
        prof=cleanProf;
    else
        prof=profile_for(p,targets(1,:),txv,rxv,k,yg,series_for('linear',a,p.u));
    end
    w=width_at(yg,prof);
    pmax=max(prof); cmax=max(cleanProf);
    srows(end+1,:)={a,w,cleanW,w/cleanW,pmax/cmax}; %#ok<AGROW>
end
sw=cell2table(srows,'VariableNames',{'velocity_error_fraction', ...
    'y_3db_width_m','clean_width_m','width_ratio','peak_relative'});
writetable(sw,fullfile(out,'velocity_sweep.csv'));

%% Figure: profiles at increasing velocity error
f=figure('Visible','off','Color','w','Position',[50 50 1000 430]);hold on;
lg={};
for a=[0 0.01 0.02 0.05]
    prof=profile_for(p,targets(1,:),txv,rxv,k,yg,series_for('linear',a,p.u));
    plot(yg,prof/max(prof),'LineWidth',1.3);
    lg{end+1}=sprintf('velocity error %.0f%%',a*100); %#ok<AGROW>
end
grid on;xlabel('Along track y (m)');ylabel('Normalised amplitude');
title('Centred target, full-aperture ground reconstruction');
legend(lg,'Location','best');xlim([-3,3]);
exportgraphics(f,fullfile(out,'focus_loss.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'focus_loss.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'targets',targets, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);disp(sw);
fprintf('ERROR_INJECT_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function du=series_for(kind,amp,u)
switch kind
    case 'const',  du=amp*ones(size(u));
    case 'linear', du=amp*u;
    otherwise, error('unknown error kind');
end
end

function d=echo_at(target,u,k,p,txv,rxv)
% Echo of one point target for every frequency, position and channel pair.
% u is the true trajectory, which may differ from the nominal p.u.
L=numel(u);
R=p.H-target(3);
a=(target(1)-txv(:).').^2;         % 1 x C
b=(target(1)-rxv(:).').^2;         % 1 x C
dy=(target(2)-u(:)).^2;            % L x 1
Aa=a+dy;  Bb=b+dy;                 % L x C by broadcasting
z=2*p.H*target(3)-target(3)^2;
D=(Aa-z)./(sqrt(R^2+Aa)+p.H)+(Bb-z)./(sqrt(R^2+Bb)+p.H);
d=exp(-1i*k(:).*reshape(D,1,L,[])); % Q x L x C
end

function prof=profile_for(p,target,txv,rxv,k,yg,du)
% Matched filter using the exact bistatic path, the same expression that made the
% echo, with the conjugate sign that correlation requires. The channel axis stays
% explicit: folding it into transmit and receive groups was faster but the 4-D
% intermediate exhausted memory, and correctness matters more here than speed.
% One trial voxel is (target x, y_k, target height); only the along-track cut is
% of interest.
Q=p.Q;N=p.N;C=p.C;NY=numel(yg);
d=echo_at(target,p.u+du,k,p,txv,rxv);            % Q x N x C, true trajectory
[~,ih]=min(abs(p.h-target(3)));
hv=p.h(ih);Rh=p.H-hv;z=2*p.H*hv-hv^2;
[~,ix]=min(abs(p.x-target(1)));
ax=(p.x(ix)-txv(:).').^2;                        % 1 x C
bx=(p.x(ix)-rxv(:).').^2;
prof=zeros(NY,1);
for iy=1:NY
    dy=(yg(iy)-p.u(:)).^2;                       % N x 1
    ay=ax+dy;  by=bx+dy;                         % N x C by broadcasting
    Dn=(ay-z)./(sqrt(Rh^2+ay)+p.H)+(by-z)./(sqrt(Rh^2+by)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(iy)=abs(acc);
end
prof=prof/(N*C*Q);
end

function r=case_metrics(p,target,txv,rxv,k,yg,du)
prof=profile_for(p,target,txv,rxv,k,yg,du);
clean=profile_for(p,target,txv,rxv,k,yg,0*du);
[~,i1]=max(prof); [~,i0]=max(clean);
r.width_m=width_at(yg,prof);
r.width_ref=width_at(yg,clean);
r.reference_width_clean=r.width_ref;
r.shift_m=yg(i1)-yg(i0);
r.peak_y_m=yg(i1);
r.peak_rel=prof(i1)/clean(i0);
% Applied phase error at band centre, averaged over channels, as a sanity number.
k0=2*pi*p.fc/p.c;
dc=echo_at(target,p.u+du,k0,p,txv,rxv);
d0=echo_at(target,p.u,k0,p,txv,rxv);
r.phase_rms_rad=sqrt(mean(abs(angle(mean(mean(dc.*conj(d0),3),2))).^2));
end

function w=width_at(g,a)
[~,im]=max(a); level=a(im)*10^(-3/20);
lo=find(a(1:im)<=level,1,'last');
k2=find(a(im:end)<=level,1);
if isempty(k2), hi=[]; else, hi=im-1+k2; end
w=NaN;
if ~isempty(lo)&&~isempty(hi)
    xl=interp1(a(lo:lo+1),g(lo:lo+1),level);
    xr=interp1(a(hi-1:hi),g(hi-1:hi),level);
    w=xr-xl;
end
end
