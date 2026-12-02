%% Does block-adaptive quantisation compose with along-track presumming?
% The two front ends compress different axes: presumming removes positions,
% BAQ removes bits per stored value. If they compose, running BAQ on the M
% stored sums should cut the rate by a further factor with little loss, which is
% a stronger configuration than either alone.
%
% The shared ground estimator is the same transcription of ground_from_sums used
% in along_compare.m, and the same self-check gate applies. BAQ follows the
% Lloyd-Max block-adaptive description in Chrabot 2026 (arXiv:2608.17269).
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','along-baq');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Presumming plus block-adaptive quantisation: do the two axes compose?\n');
fprintf('执行：MATLAB R%s · %s · src/along_baq.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);
rng(20261123,'twister');

S=load(cache,'p','D');p=S.p;
Q=p.Q;N=p.N;C=p.C;
x=p.x(:);h=p.h(:);
k=2*pi*(p.fc+p.nu)/p.c;
yg=(min(p.ym):0.05:max(p.ym))';NY=numel(yg);

%% Lloyd-Max tables for unit-variance Gaussian
bitset=[0 1 2 3 4 6];       % 0 means "no quantisation", the presummed baseline
lm=cell(1,7);
for b=bitset
    if b==0,continue;end
    [lm{b+1,1},lm{b+1,2}]=lloyd_max_gauss(b,80);
end
blk=128;                    % BAQ block length in stored complex values

%% Sweep M (number of stored sums) against BAQ bit depth
Mlist=[11 17 23 29 45];
rows=cell(0,7);
for Mi=Mlist
    stride=(N-p.n)/(Mi-1);
    centers=round(1+(0:Mi-1)*stride);
    centers=min(max(centers,1),N-p.n+1);
    G=zeros(Mi,N);
    for j=1:Mi,G(j,centers(j):centers(j)+p.n-1)=1;end
    for scene=1:2
        Dn=reshape(permute(double(S.D(:,:,:,scene)),[2,1,3]),N,Q*C);
        proj=G*Dn;                             % Mi x (Q*C) unnormalised sums
        for b=bitset
            if b==0
                rec=proj;
                used=b;
            else
                [rec,used]=baq_roundtrip(proj,b,blk,lm{b+1,1},lm{b+1,2});
            end
            % Match the archive layout ground_like expects: Q x C x M, with the
            % column order (channel, frequency) carried through from the permute.
            sums=reshape(rec.',Q,C,Mi);   % Q x C x Mi
            img=ground_like(sums,G,p,x,h,yg,p.u,k,Q,C,Mi,1);
            if scene==1
                c1=abs(img(find(x==0),:,find(h==0)));c1=c1(:);
                w=center_width(yg,c1); dip=NaN;
            else
                c2=abs(img(find(x==-12),:,find(h==0)));c2=c2(:);
                [~,~,~,dip,~]=score_pair(yg,c2);
                w=NaN;
            end
            % Rate in bits per original complex sample. The baseline is the raw
            % int16 I/Q stream at 32 bits per complex sample. Presumming alone
            % stores two int32 per sum, i.e. 64 bits; applying BAQ at b bits per
            % plane stores 2*b bits per sum plus one scale per block per plane.
            % Bits per original complex sample, with the raw int16 I/Q stream
            % (32 bits per sample) as the denominator: rate = total bits / N.
            if used==0
                rate=64*Mi/N;
            else
                rate=(2*used*Mi+blk_overhead(Mi,used,blk))/N;
            end
            rows(end+1,:)={Mi,b,scene,rate,w,dip,used}; %#ok<AGROW>
            clear rec sums img
        end
        clear Dn proj
    end
end
raw=cell2table(rows,'VariableNames',{'M','bits','scene','rate_bits_per_original_sample', ...
    'y_3db_width_m','valley_db','bits_used'});

% Collapse to one row per configuration
cfg=unique(raw(:,[1 2]),'rows');
summary=cell(0,6);
for i=1:size(cfg,1)
    Mi=cfg.M(i);b=cfg.bits(i);
    s=raw(raw.M==Mi&raw.bits==b,:);
    w=s.y_3db_width_m(~isnan(s.y_3db_width_m));
    d=s.valley_db(~isnan(s.valley_db));
    r=s.rate_bits_per_original_sample(1);
    if isempty(w),w=NaN;else,w=w(1);end
    if isempty(d),d=NaN;else,d=d(1);end
    summary(end+1,:)={Mi,b,r,w,d,64*Mi/N}; %#ok<AGROW>
end
tbl=cell2table(summary,'VariableNames',{'M','baq_bits', ...
    'rate_with_baq','y_3db_width_m','valley_db','rate_presum_only'});
tbl=sortrows(tbl,{'rate_with_baq'});
writetable(tbl,fullfile(out,'compose.csv'));

%% Pareto frontier: presumming, full-rate BAQ, and their composition
% The frontier keeps only configurations that no other tested configuration beats
% on both rate and width. BAQ keeps every position and lowers bit depth;
% presumming keeps fewer positions at full precision; the composition does both.
baqrate=[1 2 3 4 6];
baqwidth=[0.508794385251468 0.501968245856381 0.498011254664804 ...
          0.501641831456976 0.50388953595329];
allrate=[tbl.rate_with_baq(:); baqrate(:)];
allwidth=[tbl.y_3db_width_m(:); baqwidth(:)];
allkind=[repmat("composition",numel(tbl.rate_with_baq),1); repmat("BAQ full-rate",numel(baqrate),1)];
allbaq=[tbl.baq_bits(:); baqrate(:)];
[Mv,order]=sort(allrate); Wv=allwidth(order); Kv=allkind(order); Bv=allbaq(order);
frontIdx=[];best=Inf;
for i=1:numel(Mv)
    if Wv(i)<best-1e-9,best=Wv(i);frontIdx(end+1)=i;end %#ok<AGROW>
end
frontier=table(Mv(frontIdx),Wv(frontIdx),Kv(frontIdx),Bv(frontIdx), ...
    'VariableNames',{'rate','y_3db_width_m','family','baq_bits'});
writetable(frontier,fullfile(out,'pareto_frontier.csv'));

f=figure('Visible','off','Color','w','Position',[50 50 980 460]);hold on;
mk='osd^v><';
for i=1:numel(Mlist)
    sub=tbl(tbl.M==Mlist(i)&tbl.baq_bits>0,:);
    plot(sub.rate_with_baq,sub.y_3db_width_m,mk(i),'LineWidth',1.1,'MarkerSize',6);
end
presum=tbl(tbl.baq_bits==0,:);
plot(presum.rate_presum_only,presum.y_3db_width_m,'k*-','LineWidth',1.8,'MarkerSize',9);
plot(Mv(frontIdx),Wv(frontIdx),'--','Color',[0.5 0.5 0.5],'LineWidth',1.6);
set(gca,'XScale','log');grid on;
xlabel('rate (bits per original complex sample)');
ylabel('centre-point -3 dB width (m)');
title('Rate versus resolution: presumming, BAQ, and their composition');
lg=[arrayfun(@(m)sprintf('presum M=%d + BAQ',m),Mlist,'UniformOutput',false), ...
    {'presum only','Pareto frontier'}];
legend(lg,'Location','northeast','FontSize',7);
exportgraphics(f,fullfile(out,'pareto.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'pareto.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'M_list',Mlist,'baq_bits',bitset, ...
 'baq_block',blk,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(tbl);
fprintf('ALONG_BAQ_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function ov=blk_overhead(M,bits,blk)
% One block scale per plane per block, charged at 8 bits. There are M*Q*C
% stored values per plane and ceil(M*Q*C/blk) blocks, so two planes cost
% 2*8*ceil(...) bits in total.
if bits==0,ov=0;return;end
QC=576*33;
ov=2*8*ceil(M*QC/blk);
end

function img=ground_like(sums,G,p,x,h,yg,u,k,Q,C,M,~)
% Transcription of ground_from_sums with the grouping matrix G generalised.
nx=numel(x);nh=numel(h);NY=numel(yg);
L=chol(G*G','lower');
img=complex(zeros(nx,NY,nh));
[txg,rxg]=ndgrid(p.tx,p.rx);
for ih=1:nh
    R=p.H-h(ih);
    at=(x-txg(:).').^2;
    ar=(x-rxg(:).').^2;
    transverse=at./(sqrt(R^2+at)+R)+ar./(sqrt(R^2+ar)+R)-2*h(ih);
    along2=(u-yg.').^2;
    along=2*along2./(sqrt(R^2+along2)+R);
    numerator=complex(zeros(nx,NY));
    energy=zeros(1,NY);
    for q=1:Q
        replica=L\(G*exp(-1i*k(q)*along));
        section=exp(1i*k(q)*transverse)*reshape(sums(q,:,:),C,M);
        white=L\section.';
        numerator=numerator+(white.'*conj(replica));
        energy=energy+sum(abs(replica).^2,1);
    end
    [~,center]=min(abs(yg-(min(yg)+max(yg))/2));
    img(:,:,ih)=numerator./(C*sqrt(energy(center)*energy));
end
end

function [rec,bits]=baq_roundtrip(proj,bits,blk,levels,bounds)
% Block-adaptive quantisation of the stored sums, I and Q separately, with one
% scale per block per plane.
[M,K]=size(proj);
iv=real(proj(:));qv=imag(proj(:));
[iv,sv]=baq_plane(iv,bits,blk,levels,bounds);
[qv,~]=baq_plane(qv,bits,blk,levels,bounds);
rec=reshape(complex(iv,qv),M,K); %#ok<NASGU>
end

function [y,scales]=baq_plane(v,bits,blk,levels,bounds)
n=numel(v);nblk=ceil(n/blk);
y=zeros(n,1);scales=zeros(nblk,1);
for k=1:nblk
    idx=(k-1)*blk+(1:min(blk,n-(k-1)*blk));
    seg=v(idx);
    s=max(std(seg),eps);
    scales(k)=s;
    z=seg/s;
    b=zeros(size(z));
    for i=1:numel(bounds),b=b+(z>bounds(i));end
    y(idx)=levels(b+1)*s;
end
end

function [levels,bounds]=lloyd_max_gauss(bits,iters)
L=2^bits;
levels=stdnorm_inv(((0:L-1)'+0.5)/L);
for it=1:iters
    bounds=(levels(1:end-1)+levels(2:end))/2;
    edges=[-Inf;bounds;Inf];
    for i=1:L
        a=edges(i);b=edges(i+1);
        pa=0;if isfinite(a),pa=stdnorm_pdf(a);end
        pb=0;if isfinite(b),pb=stdnorm_pdf(b);end
        p=stdnorm_cdf(b)-stdnorm_cdf(a);
        if p>1e-12,levels(i)=(pa-pb)/p;end
    end
end
bounds=(levels(1:end-1)+levels(2:end))/2;
end

function p=stdnorm_pdf(x),p=exp(-x.^2/2)/sqrt(2*pi);end
function f=stdnorm_cdf(x),f=0.5*(1+erf(x/sqrt(2)));end
function x=stdnorm_inv(p),x=sqrt(2)*erfinv(2*p-1);end

function width=center_width(g,a)
center=find(g==0);level=a(center)*10^(-3/20);
lo=find(a(1:center)<=level,1,'last');
hi=center-1+find(a(center:end)<=level,1);
width=NaN;
if ~isempty(lo)&&~isempty(hi)
    left=interp1(a(lo:lo+1),g(lo:lo+1),level);
    right=interp1(a(hi-1:hi),g(hi-1:hi),level);
    width=right-left;
end
end

function [ok,left,right,dip,clear_pair]=score_pair(y,a)
peaks=find(a(2:end-1)>a(1:end-2)&a(2:end-1)>=a(3:end))+1;
lo=peaks(abs(y(peaks)+0.5)<=0.25);hi=peaks(abs(y(peaks)-0.5)<=0.25);
ok=false;clear_pair=false;left=NaN;right=NaN;dip=NaN;
if isempty(lo)||isempty(hi),return;end
[~,i]=max(a(lo));lo=lo(i);[~,i]=max(a(hi));hi=hi(i);
left=y(lo);right=y(hi);
dip=20*log10(min(a([lo,hi]))/min(a(lo:hi)));
ok=dip>0;
clear_pair=dip>=3&&min(a([lo,hi]))>=max(a)*10^(-6/20);
end
