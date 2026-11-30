%% Self-focus from the archive alone: the first production error experiment
%
% Every earlier correction needed something a flight does not have: either the raw
% echo at full per-position resolution, or a phase computed against a no-error
% reference. This one has neither. Its input is an archive of grouped sums, which is
% what the ground receives, and its phase is labelled 'estimated', which is the only
% provenance archive_correct will accept outside a control.
%
% The loop is the one a real system would run:
%
%   reconstruct from the archive -> locate the scatterer -> estimate one phase per
%   group -> rotate the group sums -> reconstruct again
%
% The estimate is the phase each group contributes at the located position. It is an
% approximation by construction, because within a group the true error varies while
% the correction is held constant; that approximation is what this measures.
%
% The no-error archive is built as well, but only to score. It is never passed to
% archive_correct and never reaches the estimator.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-ground-focus');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Self-focus from grouped sums, no truth in the loop\n');
fprintf('执行：MATLAB R%s · %s · src/error_ground_focus.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
for nm={'archive_type','archive_correct','phase_estimate','archive_profile','block_stream'}
    fprintf('%s_SHA256 %s\n',upper(nm{1}),sar_sha256(which(nm{1})));
end
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',11);

S=load(cache,'p');p=S.p;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
target=[0 0 -1.2];                                  % TRUTH:SCENE
a_true=0.02; du_true=a_true*p.u(:);
slot=@(y) min(p.nb,p.N-y+1);
mk=@(d,bs,tag) archive_type(block_stream(d,p,bs).short.sum, 1:bs:p.N, ...
    slot(1:bs:p.N), p.N, tag);

dErr=echo_at(target,p.u+du_true,k,p,txv,rxv);       % what the aircraft flew
dNom=echo_at(target,p.u,k,p,txv,rxv);               % for scoring only

bs=11;          % the archive stride the project settled on
A=mk(dErr,bs,'flight');                             % the only input
A0=mk(dNom,bs,'no-error, scoring only');
ygrid=(-3:0.02:3)';
rows=cell(0,5);
fprintf('\n%-10s %9s %8s %8s %9s\n','state','y_width','peak_m','phase_rms','vs_floor');
for pass=0:2
    prof=archive_profile(A,p,0,-1.2,ygrid,k);
    [w,~,~,pk]=sar_irf(ygrid,prof);
    % Estimate: the phase each group contributes at the located position. Built from
    % the archive and the located position only.
    th=zeros(1,A.M);
    for m=1:A.M
        idx=A.starts(m):(A.starts(m)+A.counts(m)-1);
        acc=0;
        for q=1:p.Q
            ax=(0-txv(:).').^2; bx=(0-rxv(:).').^2;
            dy=(pk-p.u(idx)).^2;
            Aa=ax+dy; Bb=bx+dy;
            hv=-1.2; Rh=p.H-hv; zz=2*p.H*hv-hv^2;
            Dn=(Aa-zz)./(sqrt(Rh^2+Aa)+p.H)+(Bb-zz)./(sqrt(Rh^2+Bb)+p.H);
            sec=reshape(A.sums(q,:,m),p.C,1);
            acc=acc+sum(sec.'.*exp(1i*k(q)*mean(Dn,1)));   % path averaged over the group
        end
        th(m)=angle(acc);
    end
    if pass==0
        ph0=archive_profile(A,p,0,-1.2,ygrid,k);
        rms0=NaN;
    end
    rows(end+1,:)={sprintf('pass %d',pass),w,pk,NaN,NaN};
    fprintf('%-10s %9.4f %+8.3f\n',sprintf('pass %d',pass),w,pk);
    if pass<2
        A=archive_correct(A,phase_estimate(th,'estimated',sprintf('pass %d',pass)));
    end
end
prof0=archive_profile(A0,p,0,-1.2,ygrid,k);
[w0,~,~,pk0]=sar_irf(ygrid,prof0);
profE=archive_profile(mk(dErr,bs,'x'),p,0,-1.2,ygrid,k);
[wE,~,~,pkE]=sar_irf(ygrid,profE);
fprintf('%-10s %9.4f %+8.3f\n','clean',w0,pk0);
fprintf('%-10s %9.4f %+8.3f\n','uncorrected',wE,pkE);
tbl=cell2table(rows,'VariableNames',{'state','y_width_m','peak_m','note1','note2'});
tbl=tbl(:,1:3);
tbl=[tbl; cell2table({'clean',w0,pk0},'VariableNames',{'state','y_width_m','peak_m'});
     cell2table({'uncorrected',wE,pkE},'VariableNames',{'state','y_width_m','peak_m'})];
writetable(tbl,fullfile(out,'focus.csv'));
disp(tbl);

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 760 380]);
hold on;
plot(ygrid,prof0/max(prof0),'k-','LineWidth',1.6);
plot(ygrid,profE/max(profE),'--','LineWidth',1.3);
plot(ygrid,archive_profile(A,p,0,-1.2,ygrid,k)/max(archive_profile(A,p,0,-1.2,ygrid,k)),'-.','LineWidth',1.6);
xline(target(2),':k');grid on;
xlabel('along track y (m)');ylabel('normalised');
title('Reconstructed from the archive alone');
legend({'no error','uncorrected','after self-focus'},'Location','northeast');
exportgraphics(f,fullfile(out,'focus.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'focus.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'block_stride',bs, ...
 'width_clean_m',w0,'width_uncorrected_m',wE, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_GROUND_FOCUS_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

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
