%% What the ground can actually do: correct grouped sums, not individual positions
%
% Every error experiment so far corrects the full echo at full per-position
% resolution and then backprojects. A flight archives grouped sums, so the ground has
% one number per group and can only rotate that number by one phase. This measures
% what that costs, on the real geometry and the real error, through the real archive
% type, with no imaging and no raw echo reaching the ground-side correction.
%
% The question is narrow and has been open since the archive-granularity floor was
% computed: the floor says a block-constant representation can carry the error only to
% within 3.56 percent at onefold overlap or 1.31 percent at threefold. That was a
% property of the representation. Here it is applied for real and the data-domain loss
% is measured, so the floor can be checked rather than trusted.
%
% The phase is taken from truth in this script. That isolates the granularity loss
% from the estimation error, which is a separate question already studied in
% error_estimate. An ideal estimate is the best case for the archive, so the numbers
% below are a lower bound on what a real system would see.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-ground-correction');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Ground-side correction: what block-constant phase costs\n');
fprintf('执行：MATLAB R%s · %s · src/error_ground_correction.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
h1=sar_sha256(which('archive_type'));h2=sar_sha256(which('archive_correct'));
h3=sar_sha256(which('block_stream'));h4=sar_sha256(which('geometry_params'));
fprintf('ARCHIVE_SHA256 %s\n',h1);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
target=[0 0 -1.2];                                  % TRUTH:SCENE
a_true=0.02; du_true=a_true*p.u(:);

dErr=echo_at(target,p.u+du_true,k,p,txv,rxv);       % the flight
dNom=echo_at(target,p.u,k,p,txv,rxv);               % no error, for scoring

%% The best a block-constant phase can do, and what the ideal per-position does
strides=[p.nb 11 3];
rows=cell(0,6);
for bs=strides
    A=archive_type(groups(dErr,p,bs), 1:bs:p.N, ...
        min(p.nb,p.N-(1:bs:p.N)+1), p.N, sprintf('err bs=%d',bs));
    A0=archive_type(groups(dNom,p,bs), 1:bs:p.N, ...
        min(p.nb,p.N-(1:bs:p.N)+1), p.N, sprintf('nom bs=%d',bs));
    % Truth per-position phase, and the group mean of it: the most favourable
    % block-constant phase that exists. Anything worse is the estimator's fault, not
    % the archive's.
    phiTrue=angle(dErr.*conj(dNom));                % Q x N x C
    thm=zeros(1,A.M);
    for i=1:A.M
        idx=A.starts(i):(A.starts(i)+A.counts(i)-1);
        g=mean(reshape(phiTrue(:,idx,:),p.Q,[]),2);
        thm(i)=mean(g);
    end
    % CONTROL: the phase here comes from a known reference, so this measures the
    % archive's fidelity bound, not a result a flight can produce. The 'control' word
    % is the acknowledgement archive_correct requires.
    B=archive_correct(A,phase_estimate(thm,'truth','ground correction bound'),'control');
    % The ideal: correct every position, then group.
    ideal=zeros(size(B.sums));
    for i=1:A.M
        idx=A.starts(i):(A.starts(i)+A.counts(i)-1);
        ideal(:,:,i)=sum(dErr(:,idx,:).*exp(-1i*phiTrue(:,idx,:)),2);
    end
    % Denominators for a relative measure.
    nUncorr=norm(A.sums(:)-A0.sums(:))/norm(A0.sums(:));
    nGround=norm(B.sums(:)-ideal(:))/norm(ideal(:));
    nIdeal =0; % by construction
    rows(end+1,:)={bs,p.nb/bs,A.M,nUncorr,nGround,20*log10(nGround/nUncorr)};
    fprintf('bs %2d (%2dx overlap), %3d groups: uncorrected mismatch %.3e | ground-corrected %.3e (%.1f dB better)\n', ...
        bs,p.nb/bs,A.M,nUncorr,nGround,20*log10(nGround/nUncorr));
end
tbl=cell2table(rows,'VariableNames',{'block_stride_pos','overlap','groups', ...
    'mismatch_before','mismatch_ground_corrected','improvement_db'});
writetable(tbl,fullfile(out,'ground_correction.csv'));
disp(tbl);
fprintf('\nThe comparison is against the ideal per-position correction, grouped.\n');
fprintf('That ideal needs 925 positions, so it is not achievable in flight; it is\n');
fprintf('the reference against which the group-constant operation is judged.\n');

%% Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m']))&& ...
       strcmp(h1,sar_sha256(which('archive_type')))&& ...
       strcmp(h2,sar_sha256(which('archive_correct'))),'Source changed during run');
metrics=struct('source_sha256',source,'archive_sha256',h1,'correct_sha256',h2, ...
 'block_stream_sha256',h3,'ctor_sha256',h4,'matlab',version('-release'), ...
 'platform',computer,'strides',strides,'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_GROUND_CORRECTION_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function s=groups(d,p,bs)
Q=p.Q;C=p.C;
st=1:bs:p.N; ct=min(p.nb,p.N-st+1);
s=zeros(Q,C,numel(st));
for i=1:numel(st)
    s(:,:,i)=sum(d(:,st(i):st(i)+ct(i)-1,:),2);
end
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
