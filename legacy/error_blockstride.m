%% How much does block overlap buy in the along-track estimate?
%
% The archive stores grouped sums. Blocks of nb positions every bs positions; bs = nb
% tiles without overlap, bs < nb makes them overlap, which costs storage and puts
% more independent observations on the same stretch of track. This script asks how
% much the displacement estimate gains, using one echo and regrouping it.
%
% The echo does not change with bs: it depends on the track, the array and the
% frequencies, not on how the archive groups them. So no cache rebuild is needed and
% the comparison is exactly like for like - same data, different grouping.
%
% Two numbers are reported per stride. The estimate error is what the least squares
% actually achieves. The floor is the best any estimator could do from that grouping,
% obtained by projecting the true displacement onto the subspace the grouping can
% represent, which for overlapping blocks is the average of the groups covering each
% position. A stride is only worth its storage if the estimate error falls towards
% the floor as the stride tightens, and if the floor itself falls.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','error-blockstride');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Block stride against along-track estimate accuracy\n');
fprintf('执行：MATLAB R%s · %s · src/error_blockstride.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);

S=load(cache,'p');p=S.p;
Q=p.Q;N=p.N;C=p.C;
k=2*pi*(p.fc+p.nu)/p.c;
[txm,rxm]=ndgrid(p.tx,p.rx);txv=txm(:);rxv=rxm(:);
target=[0 0 -1.2];                                  % TRUTH:SCENE
a_true=0.02;du_true=a_true*p.u(:);

dT=echo_at(target,p.u+du_true,k,p,txv,rxv);
d0=echo_at(target,p.u,k,p,txv,rxv);
[M]=weights(target,p,k,txv,rxv);
rawbytes=4*p.Q*p.C*p.N;
fprintf('Raw payload %d bytes; block length %d positions\n',rawbytes,p.nb);

strides=[p.nb 11 3 1];       % positions; 1 means every position, i.e. the raw echo
rows=cell(0,7);
estAll=zeros(N,numel(strides));
for si=1:numel(strides)
    bs=strides(si);
    gs=1:bs:N;
    ng=numel(gs);
    cnt=min(p.nb,N-gs+1);
    % Group the exact differential and the nominal reference the same way.
    z=complex(zeros(ng,Q,C)); b=complex(zeros(ng,Q,C));
    Mg=zeros(ng,Q,C);
    for g=1:ng
        idx=gs(g):(gs(g)+cnt(g)-1);
        z(g,:,:)=sum(dT(:,idx,:),2);
        b(g,:,:)=sum(d0(:,idx,:),2);
        Mg(g,:,:)=mean(M(:,idx,:),2);
    end
    phi=angle(z./b);
    Mv=reshape(Mg,ng,[]);pv=reshape(phi,ng,[]);
    den=sum(Mv.^2,2);lam=1e-6*max(den);
    du_g=sum(Mv.*pv,2)./(den+lam);
    % Map back by averaging every group that covers a position, so overlapping
    % groups contribute proportionally instead of the last one winning.
    du_pos=zeros(N,1);wsum=zeros(N,1);
    for g=1:ng
        idx=gs(g):(gs(g)+cnt(g)-1);
        du_pos(idx)=du_pos(idx)+du_g(g);
        wsum(idx)=wsum(idx)+1;
    end
    du_pos=du_pos./wsum;
    % The floor: the same averaging applied to the true displacement. This is the
    % best a grouping that can only report one value per block could represent.
    du_floor=zeros(N,1);ws=zeros(N,1);
    for g=1:ng
        idx=gs(g):(gs(g)+cnt(g)-1);
        du_floor(idx)=du_floor(idx)+mean(du_true(idx));
        ws(idx)=ws(idx)+1;
    end
    du_floor=du_floor./ws;
    err=norm(du_pos-du_true)/norm(du_true);
    floor=norm(du_floor-du_true)/norm(du_true);
    bytes=ng*p.Q*p.C*8;
    rows(end+1,:)={bs,p.nb/bs,ng,err,floor,max(abs(du_pos-du_true))*1e3,bytes};
    estAll(:,si)=du_pos;
    fprintf('bs %2d positions (%2dx overlap): %3d blocks, %6.1f MB | rel err %.3e | floor %.3e | max %.2f mm\n', ...
        bs,p.nb/bs,ng,bytes/1e6,err,floor,max(abs(du_pos-du_true))*1e3);
end
tbl=cell2table(rows,'VariableNames',{'block_stride_pos','overlap_factor', ...
    'blocks','relative_error','floor','max_error_mm','archive_bytes'});
writetable(tbl,fullfile(out,'blockstride.csv'));
disp(tbl);
fprintf('Raw payload for comparison: %.1f MB\n',rawbytes/1e6);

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
 'matlab',version('-release'),'platform',computer,'strides',strides, ...
 'raw_bytes',rawbytes,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ERROR_BLOCKSTRIDE_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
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

function M=weights(target,p,k,txv,rxv)
Q=p.Q;
t=(target(2)-p.u(:));
Rz=p.H-target(3);
da=sqrt((target(1)-txv(:).').^2+t.^2+Rz^2);
db=sqrt((target(1)-rxv(:).').^2+t.^2+Rz^2);
G=-t.*(1./da+1./db);
M=-reshape(k,[],1,1).*reshape(G,1,size(G,1),[]);
end
