%% Numerically verify the one-dimensional phase-error model
% This checks the model by itself, with no imaging involved: the exact phase
% change caused by a platform position error is compared against the first-order
% expression derived in docs/error-model.md,
%
%   Phi_e(q,l,c) = -k_q * du_l * t_l * (1/d_a + 1/d_b),   t_l = y_p - u_l
%
% Three things are measured:
%   V1  how well the one-dimensional series reproduces the full Q x L x C tensor,
%   V2  how the accuracy degrades as the error grows, since the model is a
%       first-order expansion and a quadratic remainder must appear,
%   V3  whether a second-order term recovers the accuracy, and at what cost.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-model');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('One-dimensional phase-error model: numerical verification\n');
fprintf('执行：MATLAB R%s · %s · src/error_model_check.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;H=p.H;
k=2*pi*(p.fc+p.nu)/p.c;                      % Q x 1
[txm,rxm]=ndgrid(p.tx,p.rx);
txv=txm(:);rxv=rxm(:);                       % C x 1
u=p.u;                                       % N x 1

% Target set spanning the field: centre, off-axis, and low.
targets=[0 0 -1.2; 11.3 3.7 -1.2; -18.0 -4.0 1.5];

%% V1 and V2: first-order model against exact differential
amps=[0.001 0.005 0.01 0.02 0.05 0.10];
rows=cell(0,6);
for ti=1:size(targets,1)
    tgt=targets(ti,:);
    for a=amps
        du=a*u;
        [ex,lin,quad]=phase_terms(tgt,du,u,k,txv,rxv,H);
        e1=norm(lin(:)-ex(:))/norm(ex(:));
        % The quadratic correction only matters if it is measurable.
        e2=norm(lin(:)+quad(:)-ex(:))/norm(ex(:));
        rows(end+1,:)={ti,a,norm(ex(:)),e1,e2,max(abs(ex(:)))}; %#ok<AGROW>
    end
end
tbl=cell2table(rows,'VariableNames',{'target_id','error_fraction', ...
    'exact_norm','first_order_rel_error','second_order_rel_error','exact_max_rad'});
writetable(tbl,fullfile(out,'model_check.csv'));
fprintf('\nTarget  amplitude   first-order   second-order   max|Phi|\n');
for i=1:height(tbl)
    fprintf('T%d      %7.3f     %10.3e    %10.3e    %8.3f\n', ...
        tbl.target_id(i),tbl.error_fraction(i),tbl.first_order_rel_error(i), ...
        tbl.second_order_rel_error(i),tbl.exact_max_rad(i));
end

%% V3: error classes, to show the reduction is structural not parametric
% A slow drift is reproduced by few polynomial terms; vibration is not.
uN=u/max(abs(u));
classes={'constant','linear','quadratic','cubic','sine 1 cycle','sine 5 cycles', ...
         'sine 20 cycles','drift+91 Hz vibration'};
series={ones(N,1),uN,uN.^2,uN.^3,sin(pi*uN),sin(5*pi*uN),sin(20*pi*uN), ...
        sin(pi*uN)+0.05*sin(91*pi*uN)};
prows=cell(0,3);
orders=[3 5 9 15];
for ci=1:numel(classes)
    e=series{ci};
    for M=orders
        V=vander(uN);V=V(:,end-M+1:end);
        coef=V\e; resid=e-V*coef;
        prows(end+1,:)={classes{ci},M,norm(resid)/norm(e)}; %#ok<AGROW>
    end
end
pt=cell2table(prows,'VariableNames',{'error_class','poly_terms','residual_fraction'});
pt.error_class=string(pt.error_class);
writetable(pt,fullfile(out,'parametrisation.csv'));

%% Figure: relative error versus injected amplitude, and parametrisation
f=figure('Visible','off','Color','w','Position',[50 50 1050 430]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;
for ti=1:size(targets,1)
    s=tbl(tbl.target_id==ti,:);
    loglog(s.error_fraction,s.first_order_rel_error,'o-','LineWidth',1.3); hold on;
end
grid on;xlabel('position error as fraction of track half-length');
ylabel('relative error of the 1-D model');
title('Exact versus first-order');legend({'centre','off-axis','far low'},'Location','northwest');
nexttile;
for ci=1:numel(classes)
    s=pt(pt.error_class==string(classes{ci}),:);
    semilogy(s.poly_terms,s.residual_fraction,'o-','LineWidth',1.1); hold on;
end
grid on;xlabel('polynomial terms');ylabel('residual energy fraction');
title('Drift is parametric, vibration is not');legend(classes,'Location','east','FontSize',6);
exportgraphics(f,fullfile(out,'model.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'model.pdf'),'ContentType','vector');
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
 'amplitudes',amps,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_MODEL_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function [ex,lin,quad]=phase_terms(tgt,du,u,k,txv,rxv,H)
% Exact phase change from moving the platform by du, plus the first- and
% second-order terms of the same expansion.
Q=numel(k);N=numel(u);C=numel(txv);
R=H-tgt(3);
a=((tgt(1)-txv(:).').^2);      % 1 x C
b=((tgt(1)-rxv(:).').^2);
dy=(tgt(2)-u(:)).^2;           % N x 1
Aa=a+dy;Bb=b+dy;               % N x C
z=2*H*tgt(3)-tgt(3)^2;
Dpath=@(AA,BB)((AA-z)./(sqrt(R^2+AA)+H)+(BB-z)./(sqrt(R^2+BB)+H));
duN=du(:);
% Exact: recompute the path at u+du.
AaT=(tgt(1)-txv(:).').^2+(tgt(2)-(u(:)+duN)).^2;
BbT=(tgt(1)-rxv(:).').^2+(tgt(2)-(u(:)+duN)).^2;
dD=Dpath(AaT,BbT)-Dpath(Aa,Bb);            % N x C
% First order: dD/du = -(y-u)(1/d_a + 1/d_b).
t=tgt(2)-u(:);
da=sqrt((tgt(1)-txv(:).').^2+t.^2+R^2);    % N x C
db=sqrt((tgt(1)-rxv(:).').^2+t.^2+R^2);
g=-(t.*(1./da+1./db));                     % N x C
dD1=g.*duN;                                % N x C
% Second order: 0.5 du^2 * d2D/du2, where
% d2D/du2 = (1/da+1/db) - t^2(1/da^3+1/db^3)
d2=(1./da+1./db)-t.^2.*(1./da.^3+1./db.^3);
dD2=0.5*duN.^2.*d2;
ex=phase_of(k,dD);lin=phase_of(k,dD1);quad=phase_of(k,dD2);
end

function P=phase_of(k,dD)
% Q x N x C phase tensor from an N x C path differential.
P=reshape(k,1,[]).' .* reshape(dD,1,size(dD,1),size(dD,2));
end
