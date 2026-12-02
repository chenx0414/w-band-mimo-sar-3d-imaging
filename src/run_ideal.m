%  %   The one entry point: ideal simulation, injection, compensation, metrics.
%  
%   Four folders hold independent, pluggable modules; this script is the only place they
%   are wired together. Reading it top to bottom is reading one experiment:
%  
%     src/ideal       error-free echo, the archive product, and the baseline reference
%     src/inject      error injection as a transformation of the ideal echo
%     src/compensate  archive construction and correction, the only ground-side path
%     src/metrics     accuracy and stability measures
%  
%   The baseline in src/ideal/ideal_baseline consumes the raw echo and exists
%   only to give the archive path something to be compared against. No experiment past the
%   injection stage may call it: a flight cannot supply the raw echo, so any correction
%   applied to it describes a system that does not exist. That rule is what the archive
%   type enforces at run time.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), ...
        fullfile(root,'src','compensate'), fullfile(root,'src','metrics'), ...
        fullfile(root,'src'));
out=fullfile(root,'output','run-ideal');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Ideal simulation, injection, compensation, metrics\n');
fprintf('执行：MATLAB R%  s · %  s · src/run_ideal.m\n',version('-release'),computer);
fprintf('Started: %  s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %  s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',11);

%  %   Ideal simulation
p = ideal_system();
tgt = p.target;
d0 = ideal_echo(p, tgt);
fprintf('Geometry: N %  d, C %  d, Q %  d, M %  d, block %  d every %  d positions\n', ...
    p.N, p.C, p.Q, p.M, p.nb, p.bs);
fprintf('Baseline echo built; raw payload %  .1f MB\n', 4*2*p.Q*p.C*p.N/1e6);

%  %   Baseline: the ideal image, which is the reference the archive is compared against
img0 = ideal_baseline(p, d0, tgt);
m0 = metrics_irf(img0.y, img0.py);
fprintf('Baseline backprojection: along-track width %  .4f m, PSLR %  .2f dB\n', ...
    m0.width_m, m0.pslr_db);

%  %   Injection and the archive path
a_true = p.du_fraction;
du = a_true*p.u;
E  = inject_apply(d0, p, 'du', du, 'velocity error from p.du_fraction');
fprintf('Injected %  s, max %  .3f m\n', E.dof, max(abs(E.profile)));

yg = p.profile_y;
A0 = archive_build(d0, p, 'no error');
Ae = archive_build(E.d, p, 'perturbed');
mClean = metrics_irf(yg, archive_profile(A0, p, tgt(1), tgt(3), yg));
mErr   = metrics_irf(yg, archive_profile(Ae, p, tgt(1), tgt(3), yg));
fprintf('Archive, no error   : width %  .4f m, PSLR %  .2f dB\n', mClean.width_m, mClean.pslr_db);
fprintf('Archive, perturbed  : width %  .4f m, PSLR %  .2f dB\n', mErr.width_m, mErr.pslr_db);

%  %   Compensation, from the archive alone
P  = compensate_estimate(Ae, p, tgt(1), tgt(3), yg, 'one pass');
Ax = archive_correct(Ae, P);
mFix = metrics_irf(yg, archive_profile(Ax, p, tgt(1), tgt(3), yg));
fprintf('Archive, compensated: width %  .4f m, PSLR %  .2f dB (phase source %  s)\n', ...
    mFix.width_m, mFix.pslr_db, P.source);

%  %   Metrics table
rows = { 'baseline backprojection', m0.width_m, m0.pslr_db, m0.islr_db, 'raw echo, comparison only'
         'archive no error',        mClean.width_m, mClean.pslr_db, mClean.islr_db, 'ground path'
         'archive perturbed',       mErr.width_m,   mErr.pslr_db,   mErr.islr_db,   'ground path'
         'archive compensated',     mFix.width_m,   mFix.pslr_db,   mFix.islr_db,   P.source };
tbl = cell2table(rows,'VariableNames',{'product','width_m','pslr_db','islr_db','note'});
writetable(tbl,fullfile(out,'products.csv'));
disp(tbl);

%  %   Figure
f=figure('Visible','off','Color','w','Position',[50 50 820 400]);
hold on;
plot(yg, archive_profile(A0,p,tgt(1),tgt(3),yg), 'k-',  'LineWidth',1.6);
plot(yg, archive_profile(Ae,p,tgt(1),tgt(3),yg), '--', 'LineWidth',1.3);
plot(yg, archive_profile(Ax,p,tgt(1),tgt(3),yg), '-.', 'LineWidth',1.6);
xline(tgt(2),':k');grid on;
xlabel('along track y (m)');ylabel('normalised');
title('Ground products from the archive');
legend({'no error','perturbed','compensated'},'Location','northeast');
exportgraphics(f,fullfile(out,'products.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'products.pdf'),'ContentType','vector');
close(f);

%  %   Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %  #ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m'])),'Source changed during run');
metrics=struct('source_sha256',source,'matlab',version('-release'), ...
 'platform',computer,'block_stride',p.bs,'width_baseline_m',m0.width_m, ...
 'width_clean_m',mClean.width_m,'width_perturbed_m',mErr.width_m, ...
 'width_compensated_m',mFix.width_m,'phase_source',P.source, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('RUN_IDEAL_COMPLETE in %  .3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end
