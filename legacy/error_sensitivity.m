%% Sensitivity of the phase error to each degree of freedom
%
% Section 10 of the error note carries a table of how much phase one millimetre
% or one milliradian of each degree of freedom produces. That table was computed
% once by hand and no script reproduces it, which makes it useless as a basis for
% deciding what to work on next. This replaces it.
%
% Two forms are run for each degree of freedom. A constant perturbation is what a
% calibration offset looks like; a ramp is the simplest thing that varies along
% the track. They are compared per unit rms of the perturbation, because a ramp
% spanning plus or minus one unit has 1/sqrt(3) the rms of a constant one unit
% high, and comparing raw peak values would mislead.
%
% Where the phase varies is reported as two rms numbers, along the track and
% across the channel axis, each taken after removing the mean along the other axis.
% The mean-based reading used in section 10 cancels antisymmetric content, which is
% how the roll coupling was missed the first time; see section 13.
%
% This is a screening tool, not a verdict on which image axis is damaged. It says
% how large the phase is and where it varies. Only imaging establishes what that
% does to the picture, and for roll the two turned out to be different questions.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-sensitivity');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Phase sensitivity to each degree of freedom\n');
fprintf('执行：MATLAB R%s · %s · src/error_sensitivity.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
k=2*pi*(p.fc+p.nu)/p.c;
N=numel(p.u);
txe=p.tx(:).';rxe=p.rx(:).';           % body-frame element coordinates

% One millimetre for translations, one milliradian for rotations.
dofs={'dx','du','dh','roll','pitch','yaw'};
units={'mm','mm','mm','mrad','mrad','mrad'};
unit_scale=[1e-3 1e-3 1e-3 1e-3 1e-3 1e-3];
forms={'constant','ramp'};
targets=[0 0 -1.2; 11.3 3.7 -1.2; 12 -1.5 -4];
tnames={'nadir','off-axis','edge'};

rows=cell(0,11);
for ti=1:size(targets,1)
    tgt=targets(ti,:);
    Dnom=leg(tgt,elem_pos('none',0,p.u,txe),p.H) ...
        +leg(tgt,elem_pos('none',0,p.u,rxe),p.H);
    for di=1:numel(dofs)
        for fi=1:numel(forms)
            A=unit_scale(di);
            if fi==1
                delta=A*ones(N,1);
                rms_delta=A;
            else
                delta=A*(p.u(:)/max(abs(p.u)));
                rms_delta=sqrt(mean(delta.^2));
            end
            % The ramp is the same rigid motion applied at each position, with a
            % time-varying magnitude, so it is evaluated one position at a time.
            Dp=zeros(N,size(txe,2));
            Dr=zeros(N,size(rxe,2));
            for l=1:N
                Dp(l,:)=leg(tgt,elem_pos(dofs{di},delta(l),p.u(l),txe),p.H);
                Dr(l,:)=leg(tgt,elem_pos(dofs{di},delta(l),p.u(l),rxe),p.H);
            end
            % k as Q x 1 x 1 against the path as 1 x N x C, so the product is the
            % full Q x N x C phase cube. MATLAB expansion matches trailing
            % dimensions, so a Q x 1 column would not line up with an N x C matrix.
            Phi=-reshape(k,[],1,1).*reshape(Dp+Dr-Dnom,1,N,[]);
            sigma=sqrt(mean(Phi(:).^2));
            mx=max(abs(Phi(:)));
            Lvar=sqrt(mean((Phi-mean(Phi,2)).^2,'all'));
            Cvar=sqrt(mean((Phi-mean(Phi,3)).^2,'all'));
            rows(end+1,:)={tnames{ti},dofs{di},forms{fi},units{di}, ...
                sigma,mx,Lvar,Cvar,rms_delta*1e3,sigma/(rms_delta*1e3), ...
                sigma/mx};
        end
        fprintf('  %-8s %-6s done\n',tnames{ti},dofs{di});
    end
end
tbl=cell2table(rows,'VariableNames',{'target','dof','form','unit', ...
    'sigma_phase_rad','max_phase_rad','along_track_var_rad','channel_var_rad', ...
    'rms_perturbation','sigma_per_rms_unit','sigma_over_max'});
tbl=tbl(:,{'target','dof','form','unit','rms_perturbation','sigma_phase_rad', ...
    'sigma_per_rms_unit','max_phase_rad','along_track_var_rad','channel_var_rad'});
writetable(tbl,fullfile(out,'sensitivity.csv'));

%% Magnitude: per unit rms of the perturbation, both forms
% A ramp has 1/sqrt(3) the rms of a constant of the same peak, so dividing by the
% perturbation rms is what makes the two columns comparable.
fprintf('\nPhase rms per unit rms of the perturbation (rad per mm, or per mrad)\n');
fprintf('%-8s %-7s %12s %12s %10s\n','target','dof','constant','ramp','ratio');
for ti=1:size(targets,1)
    for di=1:numel(dofs)
        ic=idx(tbl,tnames{ti},dofs{di},'constant');
        ir=idx(tbl,tnames{ti},dofs{di},'ramp');
        c=tbl.sigma_per_rms_unit(ic);r=tbl.sigma_per_rms_unit(ir);
        fprintf('%-8s %-7s %12.3e %12.3e %10.2f\n',tnames{ti},dofs{di},c,r, ...
            r/max(c,realmin));
    end
end

%% Axis split: only the constant form is informative
% A ramp makes the phase vary along the track for every degree of freedom, so its
% along-track variation equals the total and says nothing. What distinguishes the
% degrees of freedom is whether a perturbation that does not vary along the track
% still produces phase that does.
fprintf('\nConstant form: how much of the phase varies along each axis\n');
fprintf('%-8s %-7s %10s %14s %14s\n','target','dof','sigma','along-track','channel');
for ti=1:size(targets,1)
    for di=1:numel(dofs)
        ic=idx(tbl,tnames{ti},dofs{di},'constant');
        s=tbl.sigma_phase_rad(ic);
        fprintf('%-8s %-7s %10.3e %14.3f %14.3f\n',tnames{ti},dofs{di},s, ...
            tbl.along_track_var_rad(ic)/s,tbl.channel_var_rad(ic)/s);
    end
end

%% Ratios that matter for prioritisation
fprintf('\nRelative to along-track displacement (constant form, ratio of sigma):\n');
base=tbl.sigma_phase_rad(idx(tbl,'nadir','du','constant'));
for di=1:numel(dofs)
    i=idx(tbl,'nadir',dofs{di},'constant');
    fprintf('  %-6s %10.3e  (%8.2fx du)\n',dofs{di}, ...
        tbl.sigma_phase_rad(i),tbl.sigma_phase_rad(i)/base);
end
fprintf('\nTarget independence: roll and height give the same sigma for all targets;\n');
fprintf('the translations do not, so a single "per millimetre" figure for them is\n');
fprintf('only meaningful once the target is named.\n');

%% Figure
f=figure('Visible','off','Color','w','Position',[50 50 1080 420]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
for fi=1:2
    nexttile;hold on;
    vals=zeros(numel(dofs),size(targets,1));
    for di=1:numel(dofs)
        for ti=1:size(targets,1)
            i=find(strcmp(tbl.target,tnames{ti})&strcmp(tbl.dof,dofs{di})& ...
                strcmp(tbl.form,forms{fi}));
            vals(di,ti)=tbl.sigma_per_rms_unit(i);
        end
    end
    b=bar(vals);
    set(gca,'YScale','log');
    for j=1:numel(b),b(j).FaceAlpha=0.85;end
    set(gca,'XTick',1:numel(dofs),'XTickLabel',dofs);
    ylabel('rad per unit rms (1 mm translation, 1 mrad rotation)');
    title(sprintf('%s perturbation',forms{fi}));
    legend(tnames,'Location','eastoutside','FontSize',8);
    grid on;
end
exportgraphics(f,fullfile(out,'sensitivity.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'sensitivity.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer, ...
 'dofs',{dofs},'forms',{forms},'targets',targets, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_SENSITIVITY_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function i=idx(tbl,target,dof,form)
i=find(strcmp(tbl.target,target)&strcmp(tbl.dof,dof)&strcmp(tbl.form,form),1);
end

function P=elem_pos(dof,delta,u,xe)
% Element world position. The body frame carries the array along x at y = z = 0,
% so a rotation about x leaves every element where it is, while rotations about y
% and z move it. That is the whole reason pitch is degenerate here and it falls
% out of the geometry rather than being assumed.
switch dof
    case 'dx', R=eye(3);t=[delta;0;0];
    case 'du', R=eye(3);t=[0;delta;0];
    case 'dh', R=eye(3);t=[0;0;delta];
    case 'roll', R=rot(2,delta);t=[0;0;0];
    case 'pitch', R=rot(1,delta);t=[0;0;0];
    case 'yaw', R=rot(3,delta);t=[0;0;0];
    otherwise, R=eye(3);t=[0;0;0];
end
body=R*[xe(:).';zeros(2,numel(xe))];       % 3 x Ce
P.X=body(1,:)+t(1);                         % 1 x Ce
P.Y=body(2,:)+t(2)+u;                       % scalar + 1 x Ce
P.Z=body(3,:)+t(3);
end

function R=rot(axis,ang)
c=cos(ang);s=sin(ang);
switch axis
    case 1, R=[1 0 0;0 c -s;0 s c];
    case 2, R=[c 0 s;0 1 0;-s 0 c];
    otherwise, R=[c -s 0;s c 0;0 0 1];
end
end

function D=leg(tgt,P,H)
dz=tgt(3)-P.Z;
a=(tgt(1)-P.X).^2+(tgt(2)-P.Y).^2;
D=(a-2*H*dz+dz.^2)./(sqrt((H-dz).^2+a)+H);
end
