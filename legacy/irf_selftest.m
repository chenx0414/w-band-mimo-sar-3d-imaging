%% Self-test for sar_irf against analytic responses
% sar_irf is shared infrastructure: every error experiment will report resolution,
% PSLR and ISLR through it. A helper that silently computes the wrong sidelobe
% ratio would corrupt all of them, so it is checked here against cases whose
% answers are known in closed form.
%
% Known references:
%   uniform aperture  PSLR = -13.26 dB,  -3 dB width = 0.886 x half null spacing
%   Hann weighted     PSLR = -31.47 dB
%   a monotone profile has no sidelobes, so both ratios must be NaN
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','irf-selftest');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('sar_irf self-test against analytic impulse responses\n');
fprintf('执行：MATLAB R%s · %s · src/irf_selftest.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helper=sar_sha256(which('sar_irf'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('HELPER_SHA256 %s\n',helper);

rows=cell(0,6);

% 1. Uniform aperture: sqrt-compressed sinc, first null at 0.5 m.
x=linspace(-10,10,20001)';
sincArg=x/0.5;
amp=ones(size(sincArg));nz=abs(sincArg)>1e-12;
amp(nz)=sin(pi*sincArg(nz))./(pi*sincArg(nz));
[w,ps,il,pk,ml]=sar_irf(x,abs(amp));
rows(end+1,:)={'uniform aperture',w,ps,il,0.886*0.5,-13.26}; %#ok<AGROW>
wTheory=0.886*0.5;
assert(abs(w-wTheory)<0.005,'uniform width %.4f vs theory %.4f',w,wTheory);
assert(abs(ps+13.26)<0.05,'uniform PSLR %.3f',ps);
assert(abs(pk)<1e-9,'uniform peak position %.4f',pk);
assert(abs(ml(1)+0.5)<0.01&&abs(ml(2)-0.5)<0.01,'uniform mainlobe bounds');

% 2. Hann weighted aperture: PSLR -31.47 dB.
N=65;win=0.5-0.5*cos(2*pi*(0:N-1)'/(N-1));t=((0:N-1)'-(N-1)/2);
hann=abs(exp(-1i*2*pi*x*t'/30)*win);
[w2,ps2,il2]=sar_irf(x,hann);
rows(end+1,:)={'hann aperture',w2,ps2,il2,NaN,-31.47}; %#ok<AGROW>
assert(abs(ps2+31.47)<0.2,'hann PSLR %.3f',ps2);

% 3. Monotone profile: no sidelobes exist, so ratios must be NaN not a number.
[w3,ps3,il3]=sar_irf((1:10)',(1:10)');
rows(end+1,:)={'monotone',w3,ps3,il3,NaN,NaN}; %#ok<AGROW>
assert(isnan(ps3)&&isnan(il3),'monotone profile must not report sidelobe ratios');

% 4. Known sidelobe at a known level.
x4=(-20:0.005:20)';
p4=exp(-abs(x4)/0.5)+0.1*exp(-abs(abs(x4)-3)/0.3);
[~,ps4]=sar_irf(x4,p4);
rows(end+1,:)={'injected 10% sidelobe',NaN,ps4,NaN,NaN,-20}; %#ok<AGROW>
assert(abs(ps4+20)<0.5,'synthetic sidelobe PSLR %.3f',ps4);

% 5. Real point response from the repository, to check it behaves on measured data.
[wr,psr,ilr,pkr]=real_profile_check();
rows(end+1,:)={'repository BP profile',wr,psr,ilr,0.50521,-13.26}; %#ok<AGROW>
assert(abs(wr-0.50521)<0.01,'real width %.4f',wr);
assert(abs(psr+13.26)<0.1,'real PSLR %.3f',psr);

tbl=cell2table(rows,'VariableNames',{'case','width_m','pslr_db','islr_db', ...
    'width_theory_m','pslr_theory_db'});
writetable(tbl,fullfile(out,'selftest.csv'));

f=figure('Visible','off','Color','w','Position',[50 50 900 380]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;semilogy(x,abs(amp)/max(abs(amp)),'LineWidth',1.1);grid on;ylim([1e-4 1.5]);
xlabel('x');ylabel('normalised amplitude');title('Uniform aperture (PSLR -13.26 dB)');
nexttile;semilogy(x,hann/max(hann),'LineWidth',1.1);grid on;ylim([1e-4 1.5]);
xlabel('x');ylabel('normalised amplitude');title('Hann aperture (PSLR -31.47 dB)');
exportgraphics(f,fullfile(out,'selftest.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'selftest.pdf'),'ContentType','vector');
close(f);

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
 'matlab',version('-release'),'platform',computer,'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);
fprintf('IRF_SELFTEST_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function [w,ps,il,pk]=real_profile_check()
% Clean point response built the same way the error experiments build theirs.
cache='/Volumes/wangsr/Archive/w-band-sar-study/simulation/presumming-coarse3d/complex_results.mat';
S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
tgt=[0 0 -1.2];R=H-tgt(3);
a=(tgt(1)-txv(:).').^2;b=(tgt(1)-rxv(:).').^2;
dy=(tgt(2)-p.u(:)).^2;A=a+dy;B=b+dy;z=2*H*tgt(3)-tgt(3)^2;
D=(A-z)./(sqrt(R^2+A)+H)+(B-z)./(sqrt(R^2+B)+H);
d=exp(-1i*reshape(k,1,[]).'.*reshape(D,1,N,[]));
yg=(-3:0.02:3)';
[~,ih]=min(abs(p.h-tgt(3)));hv=p.h(ih);Rh=H-hv;
ax=(0-txv(:).').^2;bx=(0-rxv(:).').^2;
prof=zeros(numel(yg),1);
for iy=1:numel(yg)
    dy2=(yg(iy)-p.u(:)).^2;A2=ax+dy2;B2=bx+dy2;
    Dn=(A2-z)./(sqrt(Rh^2+A2)+H)+(B2-z)./(sqrt(Rh^2+B2)+H);
    acc=0;
    for q=1:Q
        sec=reshape(d(q,:,:),N,C);
        acc=acc+sum(sum(sec.*exp(1i*k(q)*Dn)));
    end
    prof(iy)=abs(acc);
end
[w,ps,il,pk]=sar_irf(yg,prof);
end
