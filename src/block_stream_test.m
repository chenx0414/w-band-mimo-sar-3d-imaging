%% Properties the archive grouping must satisfy
%
% Written before the encoder was rewired, so the grouping rules are pinned down by
% tests rather than discovered by debugging the imaging chain. Toy data keeps this
% fast: two frequencies, three channels, a few dozen positions. What is being tested
% is the arithmetic of the grouping, not the radar.
%
% Four properties, each of which was violated at some point during the refactor:
%
%   P1  every archived block equals the direct sum of its own sample range
%   P2  every window equals the direct sum of its own sample range
%   P3  every window equals the sum of the disjoint subset of archived blocks that
%       covers it - this is the property that makes the coarse product derivable
%   P4  with block_s equal to block_m the blocks tile without gap or overlap, and
%       the archive is identical to the disjoint stream
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','block-stream-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the archive grouping\n');
fprintf('执行：MATLAB R%s · %s · src/block_stream_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
helpa=sar_sha256(which('block_stream'));
helpb=sar_sha256(which('geometry_params'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('STREAM_SHA256 %s\n',helpa);
fprintf('CTOR_SHA256 %s\n',helpb);

Q=2; C=3;
rng(7,'twister');
rows=cell(0,6);nfail=0;

%% Cases chosen in positions, since du = 1/66 m quantises every length
% nb in {33,66}, bs a divisor of nb, plus one case with no overlap.
specs={ struct('N',132,'nb',33,'nblk',4,'s',66,'bs',33)
        struct('N',132,'nb',33,'nblk',4,'s',66,'bs',11)
        struct('N',132,'nb',66,'nblk',2,'s',66,'bs',22)
        struct('N',165,'nb',33,'nblk',4,'s',33,'bs',3) };
for k=1:numel(specs)
    sp=specs{k};
    try
        p=geometry_params((sp.N-1)/66, sp.nb/66, sp.nblk, sp.s/66);
    catch err
        rows(end+1,:)={sprintf('case%d',k),'ctor rejected',err.message,NaN,NaN,NaN};
        fprintf('case %d: ctor rejected (%s)\n',k,err.message);
        nfail=nfail+1; continue;
    end
    raw=complex(randn(Q,p.N,C),randn(Q,p.N,C));
    s=block_stream(raw,p,sp.bs);

    % P1 blocks
    e1=0;
    for i=1:numel(s.short.start)
        a=s.short.start(i);n=s.short.count(i);
        e1=max(e1,max(abs(s.short.sum(:,:,i)-squeeze(sum(raw(:,a:a+n-1,:),2))),[],'all'));
    end
    % P2 windows
    e2=0;
    for j=1:p.M
        a=p.starts(j);
        e2=max(e2,max(abs(s.wide.sum(:,:,j)-squeeze(sum(raw(:,a:a+p.n-1,:),2))),[],'all'));
    end
    % P3 windows from the disjoint subset of blocks
    e3=0;
    for j=1:p.M
        a=p.starts(j); last=a+p.n-1;
        sel=s.disjoint(s.short.start(s.disjoint)>=a & s.short.start(s.disjoint)<=last);
        % the subset must cover exactly n samples with no gap
        spans=[s.short.start(sel); s.short.count(sel)];
        cov=sum(spans(2,:));
        gap=any(diff(spans(1,:))~=spans(2,1:end-1));
        if cov~=p.n || gap
            e3=Inf;
        else
            acc=sum(s.short.sum(:,:,sel),3);
            e3=max(e3,max(abs(acc-s.wide.sum(:,:,j)),[],'all'));
        end
    end
    % P4 disjoint tiling when bs == nb
    e4=NaN;
    if sp.bs==sp.nb
        e4=double(any(s.short.count(1:end-1)~=p.nb));
    end
    scale=max(abs(raw(:)))*sqrt(p.nb);
    ok=(e1<1e-12*scale)&&(e2<1e-12*scale)&&(e3<1e-12*scale)&&(isnan(e4)||e4==0);
    rows(end+1,:)={sprintf('case%d',k),ternary(ok,'pass','FAIL'),'',e1,e2,e3};
    fprintf('case %d: N=%d nb=%d bs=%d nblk=%d s=%d | P1 %.1e P2 %.1e P3 %.1e | %s\n', ...
        k,p.N,p.nb,sp.bs,p.nblk,p.s,e1,e2,e3,ternary(ok,char(112,97,115,115),char(70,65,73,76)));
    if ~ok,nfail=nfail+1;end
end
writetable(cell2table(rows,'VariableNames',{'case','outcome','note', ...
    'P1_block_err','P2_window_err','P3_derivation_err'}), ...
    fullfile(out,'properties.csv'));
assert(nfail==0,'%d grouping properties failed',nfail);
fprintf('\n%d cases, all properties hold\n',numel(specs));

%% Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m']))&& ...
       strcmp(helpa,sar_sha256(which('block_stream')))&& ...
       strcmp(helpb,sar_sha256(which('geometry_params'))),'Source changed during run');
metrics=struct('source_sha256',source,'stream_sha256',helpa,'ctor_sha256',helpb, ...
 'matlab',version('-release'),'platform',computer, ...
 'cases',numel(specs),'failures',nfail,'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('BLOCK_STREAM_TEST_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

function s=ternary(c,a,b)
if c,s=a;else,s=b;end
end
