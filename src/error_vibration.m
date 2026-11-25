%% Vertical vibration: amplitude, frequency, and which imaging stage survives
%
% Vibration is the varying part of height error, not a separate mechanism. Its
% phase is 2 k delta_h(u), independent of channel and of cross-track position, so
% only the along-track axis is affected: every channel sees the same phase at a
% given position, leaving the cross-track profile untouched.
%
% A sinusoidal phase of amplitude Phi displaces energy to paired echoes at
%
%     delta_y = n * lambda * R / (2 L)
%
% for n cycles across an aperture of length L, with amplitude J_n(Phi) relative to
% the mainlobe. The window has to cover delta_y or the measurement sees nothing:
% at n = 8 over 14 m the first pair lands 4.6 m away, outside a plus or minus 2 m
% window, and an earlier version of this script duly reported the case as harmless.
% Windows are therefore derived per case from that expression.
%
% Scale: 2k is 3927 rad per metre, so 2.5 um of vertical motion is 0.01 rad and
% puts paired echoes at -40 dB, while 200 um reaches the pi/4 defocus criterion.
%
% Two apertures are measured. This system images twice: the 14 m full aperture is
% the Full BP reference and the 4 m window is the on-board preview. The shorter
% integration spans less of the vibration phase but places its paired echoes
% further out, by the same expression.
%
% Predictions recorded before the run:
%   P1  Paired echoes appear at the predicted displacement and at about J_1(Phi).
%   P2  Once the window covers the displacement, the high-cycle cases degrade as
%       much as the low-cycle ones. My earlier reading that high frequency is
%       harmless was a windowing artefact.
%   P3  The 4 m aperture tolerates the same amplitude better than the 14 m one for
%       a fixed n, because less of one cycle falls inside the integration.
%   P4  Reconstructing with the true profile restores the image.
%
% Assumption A2 of the error note applies: the current height can be measured.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-vibration');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Vertical vibration: amplitude, cycles, aperture\n');
fprintf('执行：MATLAB R%s · %s · src/error_vibration.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
k=2*pi*(p.fc+p.nu)/p.c;
kc=2*pi/p.lambda;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:).';rxv=rxm(:).';
target=[0 0 -1.2];R=p.H-target(3);
Lfull=p.track_m;vflight=50;
fprintf('Full aperture %.1f m = %.3f s at %d m/s; Doppler bandwidth %.1f Hz\n', ...
    Lfull,Lfull/vflight,vflight,2*vflight/Lfull);
fprintf('Paired echo displacement n*lambda*R/(2L):\n');
for L=[Lfull 4]
    for n=[1 4]
        fprintf('  L=%4.1f m n=%d -> %6.2f m\n',L,n,n*p.lambda*R/(2*L));
    end
end

amps=[0.05 0.2 1.0];      % mm
cycles=[1 4];
aps=[Lfull 4];
npts=161;
rows=cell(0,10);
store=struct('prof',{},'yh',{},'lbl',{});

for ia=1:numel(aps)
    La=aps(ia);
    idx=abs(p.u)<=La/2+1e-9;
    taga=sprintf('%.0fm',La);
    d0=echo_vib(target,p.u,zeros(p.N,1),k,p,txv,rxv);
    for n=cycles
        [yh,dyPred]=window_for(La,n,p.lambda,R,npts);
        py=cuty(p,target,yh,d0,k,txv,rxv,zeros(p.N,1),idx);
        [wy,psy,ily,~]=sar_irf(yh,py);
        rows(end+1,:)={taga,'clean',n,wy,psy,ily,0,dyPred,0,0};
        if ia==1 && n==4
            store(end+1)=struct('prof',py/max(py),'yh',yh,'lbl','clean');
        end
        fprintf('%-4s n=%d clean: y width %.4f PSLR %.2f ISLR %.2f (window +-%.1f m, echo at %.2f m)\n', ...
            taga,n,wy,psy,ily,max(yh),dyPred);
        for A=amps
            dh=(A*1e-3)*sin(2*pi*n*p.u(:)/Lfull+pi/4);
            d=echo_vib(target,p.u,dh,k,p,txv,rxv);
            phAmp=2*kc*A*1e-3;
            py=cuty(p,target,yh,d,k,txv,rxv,zeros(p.N,1),idx);
            [wy,psy,ily,~]=sar_irf(yh,py);
            rows(end+1,:)={taga,'error',n,wy,psy,ily,A,dyPred,phAmp, ...
                psle_at(py,yh,dyPred)};
            fprintf('%-4s n=%d A=%5.2f mm Phi=%6.3f | width %7.4f PSLR %6.2f ISLR %6.2f | echo %6.1f dB\n', ...
                taga,n,A,phAmp,wy,psy,ily,psle_at(py,yh,dyPred));
            if A==0.2
                py2=cuty(p,target,yh,d,k,txv,rxv,dh,idx);
                [wy2,psy2,ily2,~]=sar_irf(yh,py2);
                rows(end+1,:)={taga,'corrected',n,wy2,psy2,ily2,A,dyPred,phAmp, ...
                    psle_at(py2,yh,dyPred)};
                fprintf('%-4s n=%d A=%5.2f mm corrected | width %7.4f PSLR %6.2f\n', ...
                    taga,n,A,wy2,psy2);
            end
            if ia==1 && n==4 && (A==0.2||A==1.0)
                store(end+1)=struct('prof',py/max(py),'yh',yh, ...
                    'lbl',sprintf('%.2f mm, %d cyc',A,n));
            end
        end
    end
end
tbl=cell2table(rows,'VariableNames',{'aperture','state','cycles','y_width_m', ...
    'y_pslr_db','y_islr_db','amplitude_mm','predicted_offset_m', ...
    'phase_amplitude_rad','echo_level_db'});
writetable(tbl,fullfile(out,'vibration.csv'));
fprintf('\n');
disp(tbl);

%% Figure: log-scale profiles showing where the energy went
f=figure('Visible','off','Color','w','Position',[40 40 1010 420]);
hold on;
c=lines(numel(store));
for j=1:numel(store)
    d=store(j);
    semilogy(d.yh,d.prof,'LineWidth',1.2,'Color',c(j,:));
end
set(gca,'YScale','log');ylim([1e-5 1.2]);
xline(0,':k');grid on;grid minor;
xlabel('along track y (m)');ylabel('normalised |amplitude|');
title(sprintf('Fourteen-metre aperture, four cycles: echoes at %+.1f m', ...
    store(1).yh(1)*0+2.2883));
legend({store.lbl},'Location','southwest','FontSize',8);
exportgraphics(f,fullfile(out,'vibration.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'vibration.pdf'),'ContentType','vector');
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
 'amplitudes_mm',amps,'cycles',cycles,'apertures_m',aps, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_VIBRATION_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function [yh,dy]=window_for(La,n,lambda,R,npts)
% The window must contain the paired echo the sinusoid will produce, otherwise the
% profile looks clean because the energy left the frame.
dy=n*lambda*R/(2*La);
half=dy+1.5;
yh=linspace(-half,half,npts).';
end

function lvl=psle_at(prof,yh,dy)
% Largest value near the predicted first paired echo, in dB below the peak.
% Reported only when the echo lands clear of the mainlobe. At one cycle across the
% fourteen-metre aperture the offset is 0.57 m, little more than one resolution
% cell, so the window there samples the mainlobe shoulder and the number means
% nothing; those cases return NaN rather than a misleading figure.
lvl=NaN;
if dy<3*0.505,return;end
mask=abs(abs(yh)-dy)<=max(0.4,0.08*dy);
if ~any(mask),return;end
lvl=20*log10(max(prof(mask))/max(prof)+eps);
end

function d=echo_vib(target,u,dh,k,p,txv,rxv)
L=numel(u);D=zeros(L,numel(txv));
dz=target(3)-dh(:);
for leg=1:2
    if leg==1, arr=txv(:).'; else, arr=rxv(:).'; end
    a=(target(1)-arr).^2+(target(2)-u(:)).^2;
    D=D+(a-2*p.H*dz+dz.^2)./(sqrt((p.H-dz).^2+a)+p.H);
end
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,L,[]));
end

function prof=cuty(p,target,yh,d,k,txv,rxv,dzRec,idx)
Q=p.Q;N=p.N;C=p.C;
wk=double(idx(:));
dzb=target(3)-dzRec(:);
ax=(target(1)-txv(:).').^2;bx=(target(1)-rxv(:).').^2;
prof=zeros(numel(yh),1);
for i=1:numel(yh)
    dy=(yh(i)-p.u(:)).^2;
    A=ax+dy;B=bx+dy;
    Dn=((A)-2*p.H*dzb+dzb.^2)./(sqrt((p.H-dzb).^2+A)+p.H) ...
      +((B)-2*p.H*dzb+dzb.^2)./(sqrt((p.H-dzb).^2+B)+p.H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C).*wk;
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(i)=abs(acc);
end
end
