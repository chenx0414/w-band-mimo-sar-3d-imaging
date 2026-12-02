%% Properties of the archive type and its ground-side correction
%
% The error experiments have been correcting the full echo at full per-position
% resolution. No flight archives that: the ground holds grouped sums, 85 numbers per
% channel and frequency rather than 925, so a correction applied per position cannot
% be performed from flight data at all. The result was a set of corrected images the
% ground could not produce.
%
% A validator nobody is forced to use would not have prevented it, so the guard is a
% type: archive_correct refuses anything that archive_type did not build. These
% properties check that the guard actually guards, and that the operation it guards
% is the one the ground would really perform.
%
%   P1  archive_correct rejects a raw Q x N x C echo
%   P2  archive_correct rejects a struct that merely looks like an archive
%   P3  archive_type rejects bookkeeping that does not describe a real archive
%   P4  a zero phase is exactly the identity
%   P5  a phase constant over the whole track commutes with grouping: rotating the
%       group sums equals rotating each position and then summing
%   P6  a phase that varies inside a group does not commute, and the size of the
%       mismatch is recorded - this is the approximation the ground has to live with
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','archive-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the archive type\n');
fprintf('执行：MATLAB R%s · %s · src/archive_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
h1=sar_sha256(which('archive_type'));
h2=sar_sha256(which('archive_correct'));
h3=sar_sha256(which('phase_estimate'));
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('TYPE_SHA256 %s\n',h1);
fprintf('CORRECT_SHA256 %s\n',h2);
fprintf('PHASE_SHA256 %s\n',h3);

Q=2; C=3; N=60;
rng(11,'twister');
raw=complex(randn(Q,N,C),randn(Q,N,C));
starts=1:10:N; counts=min(20,N-starts+1);
sums=zeros(Q,C,numel(starts));
for i=1:numel(starts)
    sums(:,:,i)=sum(raw(:,starts(i):starts(i)+counts(i)-1,:),2);
end
A=archive_type(sums,starts,counts,N,'selftest');

rows=cell(0,3); nfail=0;
rec=@(name,outcome,note)deal(name,outcome,note);

%% P1 raw echo is refused
outcome='accepted'; note='';
try, archive_correct(raw,0); catch err, outcome='rejected'; note=err.message; end
rows(end+1,:)={ 'P1 raw echo refused', outcome, note };
fprintf('P1 raw echo: %s\n',outcome);
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end

%% P2 a struct that merely looks like an archive is refused
fake=struct('sums',sums,'starts',starts,'counts',counts);
outcome='accepted'; note='';
try, archive_correct(fake,0); catch err, outcome='rejected'; note=err.message; end
rows(end+1,:)={ 'P2 lookalike refused', outcome, note };
fprintf('P2 lookalike: %s\n',outcome);
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end
fake2=fake; fake2.kind='sar-archive-wrong';
outcome='accepted';
try, archive_correct(fake2,0); catch err, outcome='rejected'; end
rows(end+1,:)={ 'P2b wrong kind refused', outcome, '' };
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end

%% P3 bad bookkeeping is refused
bad={ {'group past the end', @() archive_type(sums,starts,counts+100,N,'x')}, ...
      {'zero count',        @() archive_type(sums,starts,0*counts+0,N,'x')}, ...
      {'unordered starts',  @() archive_type(sums,fliplr(starts),fliplr(counts),N,'x')}, ...
      {'count mismatch',    @() archive_type(sums,starts(1:end-1),counts,N,'x')} };
for j=1:numel(bad)
    outcome='accepted';
    try, bad{j}{2}(); catch, outcome='rejected'; end
    rows(end+1,:)={ ['P3 ' bad{j}{1}], outcome, '' };
    fprintf('P3 %-20s %s\n',bad{j}{1},outcome);
    if ~strcmp(outcome,'rejected'),nfail=nfail+1;end
end

%% P3c provenance: a bare vector and a truth-sourced phase are both refused
outcome='accepted'; note='';
try, archive_correct(A, zeros(1,A.M)); catch err, outcome='rejected'; note=err.message; end
rows(end+1,:)={'P3c bare phase vector refused',outcome,note};
fprintf('P3c bare phase vector: %s\n',outcome);
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end
Pt=phase_estimate(zeros(1,A.M),'truth','selftest');
outcome='accepted'; note='';
try, archive_correct(A,Pt); catch err, outcome='rejected'; note=err.message; end
rows(end+1,:)={'P3d truth phase refused in production',outcome,note};
fprintf('P3d truth phase, production mode: %s\n',outcome);
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end
outcome='accepted';
try, archive_correct(A,Pt,'control'); catch, outcome='rejected'; end
rows(end+1,:)={'P3e truth phase allowed as control',outcome,''};
fprintf('P3e truth phase, control mode:    %s\n',outcome);
if ~strcmp(outcome,'accepted'),nfail=nfail+1;end
outcome='accepted';
try, phase_estimate(zeros(1,A.M),'whatever','x'); catch, outcome='rejected'; end
rows(end+1,:)={'P3f unknown source refused',outcome,''};
if ~strcmp(outcome,'rejected'),nfail=nfail+1;end

%% P4 zero phase is the identity
B=archive_correct(A,phase_estimate(zeros(1,A.M),'estimated','zero'));
e4=max(abs(B.sums(:)-A.sums(:)));
fprintf('P4 zero phase identity: max deviation %.3e\n',e4);
rows(end+1,:)={'P4 zero phase identity','error',sprintf('%.3e',e4)};
if e4~=0,nfail=nfail+1;end

%% P5 a track-constant phase commutes with grouping
th=0.37;
B=archive_correct(A,phase_estimate(repmat(th,1,A.M),'estimated','const'));
ref=zeros(size(sums));
for i=1:numel(starts)
    seg=raw(:,starts(i):starts(i)+counts(i)-1,:).*exp(-1i*th);
    ref(:,:,i)=sum(seg,2);
end
e5=max(abs(B.sums(:)-ref(:)));
fprintf('P5 constant phase commutes: max deviation %.3e\n',e5);
rows(end+1,:)={'P5 constant phase commutes','error',sprintf('%.3e',e5)};
if e5>1e-12*max(abs(ref(:))),nfail=nfail+1;end

%% P6 a phase varying inside a group does not commute, and by how much
% This is the approximation the ground is stuck with, measured rather than assumed.
vph=reshape(linspace(0,2*pi,N),1,N,1);        % one cycle across the track
mixed=zeros(size(sums));
for i=1:numel(starts)
    seg=raw(:,starts(i):starts(i)+counts(i)-1,:).*exp(-1i*vph(:,starts(i):starts(i)+counts(i)-1,:));
    mixed(:,:,i)=sum(seg,2);
end
thm=zeros(1,numel(starts));
for i=1:numel(starts)
    thm(i)=mean(vph(1,starts(i):starts(i)+counts(i)-1,1));   % phase held per group
end
Bm=archive_correct(A,phase_estimate(reshape(thm,1,[]),'estimated','mixed'));
ref=zeros(size(sums));
for i=1:numel(starts)
    ref(:,:,i)=sum(raw(:,starts(i):starts(i)+counts(i)-1,:),2)*exp(-1i*thm(i));
end
e6=norm(Bm.sums(:)-mixed(:))/norm(mixed(:));
fprintf('P6 varying phase inside a group: relative mismatch %.3e (this is the cost)\n',e6);
rows(end+1,:)={'P6 in-group variation costs','relative',sprintf('%.3e',e6)};
% Not a failure: the mismatch is the point. It must be reported, not asserted away.

%% Summary
tbl=cell2table(rows,'VariableNames',{'property','outcome','value'});
writetable(tbl,fullfile(out,'properties.csv'));
assert(nfail==0,'%d properties failed',nfail);
fprintf('\n%d properties pass; in-group phase variation costs %.2f percent\n', ...
    height(tbl)-1, 100*e6);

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
       strcmp(h2,sar_sha256(which('archive_correct')))&& ...
       strcmp(h3,sar_sha256(which('phase_estimate'))),'Source changed during run');
metrics=struct('source_sha256',source,'type_sha256',h1,'correct_sha256',h2,'phase_sha256',h3, ...
 'matlab',version('-release'),'platform',computer,'failures',nfail, ...
 'in_group_cost_relative',e6,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('ARCHIVE_TEST_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end
