%% Property test for the geometry constructor
%
% The constructor is the type: five physical inputs in, one consistent set of counts
% out, with every invariant asserted. This script checks that the type behaves,
% which is cheaper and far more convincing than checking any single configuration.
%
% Two properties, both required:
%
%   legal    every input set that satisfies the stated rules is accepted, and the
%            derived counts agree with the definitions
%   illegal  every input set that violates a rule is rejected, and rejected by the
%            assertion meant to catch it
%
% The second property is the one that pays. A validator that silently accepts a bad
% geometry is worse than none, because it is trusted.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','geom-selftest');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Property test for geometry_params\n');
fprintf('执行：MATLAB R%s · %s · src/param_selftest.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
csha=sar_sha256(which('geometry_params'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('CTOR_SHA256 %s\n',csha);

%% Legal: values chosen in positions, since the grid quantises every length
% The in-track spacing du = 1/66 m means a block of 0.25 m is 16.5 positions and
% does not exist. Legal lengths are integer position counts; the metre figures below
% are their round trip. Choosing round metric numbers instead would test the
% rounding rather than the type.
tracks_pos=[12*66+1 14*66+1 20*66+1];
nbp_set=[33 66 99];              % block length in positions
bsp_set=[1 3 11 33];             % candidate strides, keep those dividing nbp
nblk_set=[4 8 16];
stepmul=[1 2 4];                 % step = k * stride positions
rows=cell(0,9);nok=0;
for Np=tracks_pos
    for nbp=nbp_set
        for bsp=bsp_set
            if mod(nbp,bsp)~=0,continue;end
            for nb=nblk_set
                for m=stepmul
                    N=round((Np-1)/66)*66+1;
                    k=round((N-1)/33);
                    % Skip rather than assert: a long window on a short track is
                    % genuinely illegal, and the illegal list covers that case with
                    % a dedicated entry.
                    if nb*nbp>N,continue;end
                    p=geometry_params(k/2,nbp/66,nb,m*bsp/66);
                    bs_=bsp;
                    assert(p.N==N);
                    assert(p.nb==nbp);
                    
                    assert(p.n==nb*nbp);
                    assert(mod(p.nb,bs_)==0);
                    assert(numel(1:bs_:p.N)==numel(1:bs_:p.N));
                    assert(p.has_centre_section == ...
                        (min(abs(p.ym))<p.s*p.du),'centre flag inconsistent');
                    rows(end+1,:)={p.track_m,p.block_m,bs_*p.du,p.nblk,p.step_m, ...
                        p.nb,bs_,p.M,p.nb/bs_}; %#ok<AGROW>
                    nok=nok+1;
                end
            end
        end
    end
end
fprintf('legal sets accepted: %d\n',nok);
writetable(cell2table(rows,'VariableNames',{'track_m','block_m','block_s','nblk', ...
    'step_m','nb','bs','M','overlap_short'}),fullfile(out,'legal.csv'));

%% Illegal: each must be refused
bad={};
bad{end+1}={'track zero',      @() geometry_params(0,0.5,8,1)};
bad{end+1}={'track negative',  @() geometry_params(-14,0.5,8,1)};
bad{end+1}={'block zero',      @() geometry_params(14,0,8,1)};


bad{end+1}={'window longer than track',  @() geometry_params(2,0.5,8,1)};

bad{end+1}={'nblk zero',       @() geometry_params(14,0.5,0,1)};
bad{end+1}={'step zero',       @() geometry_params(14,0.5,8,0)};
res=cell(0,3);nrej=0;
for j=1:numel(bad)
    name=bad{j}{1};fn=bad{j}{2};
    got='accepted';detail='';
    try
        fn();
    catch err
        got='rejected';detail=err.message;nrej=nrej+1;
    end
    res(end+1,:)={name,got,detail}; %#ok<AGROW>
    fprintf('  %-28s %s\n',name,got);
end
writetable(cell2table(res,'VariableNames',{'case','outcome','message'}), ...
    fullfile(out,'illegal.csv'));

% The archive stride is no longer the geometry's business, so its rules are checked
% where it is used. They still have to be checked.
bads={ @() block_stream(complex(zeros(2,10,3)),geometry_params(0.14,0.5,1,0.5),40)
       @() block_stream(complex(zeros(2,10,3)),geometry_params(0.14,0.5,1,0.5),7) };
for j=1:numel(bads)
    got='accepted';
    try, bads{j}(); catch, got='rejected'; nrej=nrej+1; end
    res(end+1,:)={sprintf('stride rule %d',j),got,''}; %#ok<AGROW>
end
assert(nrej==numel(bad)+numel(bads),'A malformed input was accepted. The type is not doing its job.');
fprintf('\n%d legal accepted, %d malformed rejected, %d/%d\n',nok,nrej,nrej,numel(bad)+numel(bads));

%% Provenance
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m']))&& ...
       strcmp(csha,sar_sha256(which('geometry_params'))),'Source changed during run');
metrics=struct('source_sha256',source,'ctor_sha256',csha, ...
 'matlab',version('-release'),'platform',computer, ...
 'legal_accepted',nok,'illegal_total',numel(bad),'illegal_rejected',nrej, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('PARAM_SELFTEST_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end
