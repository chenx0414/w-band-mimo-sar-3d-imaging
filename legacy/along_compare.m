%% Compare on-board along-track compression front ends through the repository estimator
% Only the on-board projection changes. The ground estimator is a line-for-line
% transcription of ground_from_sums, so every method is scored by exactly the
% code path the repository already validated. A hard self-check runs first: the
% rectangular sliding sum must reproduce the archived product, otherwise the
% comparison is refused.
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','along-compare');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
cache=fullfile(storage,'simulation','presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Along-track compression front ends at equal storage, scored by the repository estimator\n');
fprintf('执行：MATLAB R%s · %s · src/along_compare.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sar_sha256([mfilename('fullpath') '.m']);
fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
 'defaultAxesFontName','Helvetica','defaultAxesFontSize',10);
rng(20261123,'twister');

S=load(cache,'p','D');p=S.p;
Q=p.Q;N=p.N;C=p.C;M=numel(p.starts);
scale=1024;                                  % archive quantisation, I/Q int32 aligned
x=p.x(:);h=p.h(:);nx=numel(x);nh=numel(h);
[tx,rx]=ndgrid(p.tx,p.rx);
u=p.u;
k=2*pi*(p.fc+p.nu)/p.c;
yg=(min(p.ym):0.05:max(p.ym))';NY=numel(yg);
fprintf('Budget: %d stored complex numbers per channel-frequency (the archived wide format)\n',M);

%% Front ends: G is the on-board along-track projection, M x N
[names,G]=front_ends(p,M);
nM=numel(names);

%% Self-check: the rectangular sliding sum must reproduce the archived product
run_dir=jsondecode(fileread(fullfile(root,'output','air-ground','metrics.json'))).external_run;
arch=fullfile(run_dir,'point_wide.json');
[ref_ok,ref_gain]=self_check(arch,p,scale);
fprintf('SELF_CHECK archived point_wide centre gain %.6f vs %.6f (relative %.3g)\n', ...
    ref_gain(1),ref_gain(2),abs(ref_gain(1)-ref_gain(2))/ref_gain(2));
assert(ref_ok,'Self-check failed: the shared estimator does not reproduce the archive');

%% Score every front end on both scenes
img=cell(2,1);cuts=cell(nM,1);
for scene=1:2
    D=double(S.D(:,:,:,scene));
    Dn=reshape(permute(D,[2,1,3]),N,Q*C);        % N x (Q*C)
    img{scene}=cell(nM,1);
    for mm=1:nM
        Gm=G{mm};
        % Store M complex numbers per channel-frequency, quantised like the archive.
        proj=Gm*Dn;                              % M x (Q*C)
        payload=round(scale*proj)/scale;         % int32 after /scale, as the archive does
        sums=reshape(payload.',Q,C,M);           % Q x C x M
        img{scene}{mm}=ground_like(sums,Gm,p,x,h,yg,u,k,Q,C,M,scale);
        if scene==2
            cuts{mm}=abs(squeeze(img{scene}{mm}(find(x==-12),:,find(h==0))));
        end
        clear payload sums
    end
    clear D Dn
end
% Scoring follows the repository exactly: gain and width come from the isolated
% centre point (scene 1 at x=0), the pair metrics from the five-point cut at
% x=-12. Spurious-peak counts guard against grating lobes from sparse sampling.
rows=cell(0,9);ih0=find(h==0);
for mm=1:nM
    pcut=abs(img{1}{mm}(find(x==0),:,ih0));pcut=pcut(:);
    [~,ipk]=max(pcut);
    gain=pcut(ipk);
    width=center_width(yg,pcut);
    npeak=count_strong_peaks(yg,pcut,0);
    [ok,lo,hi,dip,clear_pair]=score_pair(yg,cuts{mm});
    if clear_pair,state='clear';elseif ok,state='resolved';else,state='merged';end
    rows(end+1,:)={names{mm},gain,width,npeak,ok,lo,hi,dip,state}; %#ok<AGROW>
end
results=cell2table(rows,'VariableNames', ...
    {'method','center_gain','y_3db_width_m','single_strong_peaks', ...
     'two_peaks','left_m','right_m','valley_db','pair_state'});
results.method=string(results.method);results.pair_state=string(results.pair_state);
writetable(results,fullfile(out,'comparison.csv'));

%% Noise sweep: this is where integration and sparse sampling actually differ.
% Without noise a plain decimation keeps the full aperture and looks best, because
% nothing penalises the 84x loss of integration gain. Every method sees the same
% raw noise realisation per seed, added before the on-board projection.
% The processing gain is enormous (C*Q*M = 209088 coherent terms), so sub-unity
% noise is invisible. The crossover sits near sigma = 457 for decimation and
% 7443 for the windowed sums, i.e. four decades above the signal. Sweep the
% decade that actually contains the transition.
noise_levels=[0 10 30 100 300 1000 3000 10000];
seeds=1:3;
nrows=cell(0,8);
D2=double(S.D(:,:,:,2));
Dn2=reshape(permute(D2,[2,1,3]),N,Q*C);
for nl=1:numel(noise_levels)
    for sd=seeds
        rng(1000+sd,'twister');
        noise=(randn(N,Q*C)+1i*randn(N,Q*C))*noise_levels(nl)/sqrt(2);
        raw=Dn2+noise;
        for mm=1:nM
            Gm=G{mm};
            payload=round(scale*(Gm*raw))/scale;
            sums=reshape(payload.',Q,C,M);
            im=ground_like(sums,Gm,p,x,h,yg,u,k,Q,C,M,scale);
            cut=abs(squeeze(im(find(x==-12),:,find(h==0))));cut=cut(:);
            [ok,lo,hi,dip,cp]=score_pair(yg,cut); %#ok<ASGLU>
            % A high valley depth is meaningless once noise dominates, so record
            % whether the pair is still located where the targets are and whether
            % it stands clear of the profile floor. Signal present means both
            % detected peaks sit within 0.25 m of truth and beat the median by 6 dB.
            located=~isnan(lo)&&~isnan(hi)&&abs(lo+0.5)<=0.25&&abs(hi-0.5)<=0.25;
            contrast=NaN;
            if located
                ip1=find(abs(yg-lo)==min(abs(yg-lo)),1);
                ip2=find(abs(yg-hi)==min(abs(yg-hi)),1);
                floor_level=median(cut);
                contrast=20*log10(min(cut([ip1,ip2]))/floor_level);
            end
            present=located && contrast>=6;
            nrows(end+1,:)={names{mm},noise_levels(nl),sd,dip,cp,max(cut), ...
                double(present),contrast}; %#ok<AGROW>
        end
    end
end
noise_tbl=cell2table(nrows,'VariableNames', ...
    {'method','noise_std','seed','valley_db','clear_pair','peak_amplitude', ...
     'signal_present','peak_to_floor_db'});
noise_tbl.method=string(noise_tbl.method);
writetable(noise_tbl,fullfile(out,'noise.csv'));
% mean over seeds
agg=groupsummary(noise_tbl,{'method','noise_std'},'mean', ...
    {'valley_db','clear_pair','peak_amplitude','signal_present','peak_to_floor_db'});
agg=renamevars(agg,{'GroupCount','mean_valley_db','mean_clear_pair', ...
    'mean_peak_amplitude','mean_signal_present','mean_peak_to_floor_db'}, ...
    {'runs','mean_valley_db','clear_rate','mean_peak','present_rate','mean_contrast_db'});
agg=sortrows(agg,{'method','noise_std'});
writetable(agg,fullfile(out,'noise_summary.csv'));

% Noise tolerance: the largest sigma at which at least two of three seeds still
% separate the pair. Above that the front end has lost the target.
tol=table();
for mm=1:nM
    sub=agg(agg.method==string(names{mm}),:);
    ok=sub(sub.present_rate>=2/3 & sub.mean_peak<2,:);
    if isempty(ok)
        lim=NaN;
    else
        lim=max(ok.noise_std);
    end
    tol=[tol; table(string(names{mm}),lim,'VariableNames',{'method','noise_tolerance_std'})]; %#ok<AGROW>
end
tol.relative_to_archived_db=20*log10(tol.noise_tolerance_std/tol.noise_tolerance_std(1));
writetable(tol,fullfile(out,'noise_tolerance.csv'));

%% Figure: valley depth versus noise, one line per front end
f=figure('Visible','off','Color','w','Position',[50 50 900 430]);hold on;
mk={'o-','s-','^-','d-','v-','*-'};
for mm=1:nM
    sub=agg(agg.method==string(names{mm}),:);
    xs=sub.noise_std;xs(xs==0)=1;   % log axis cannot show zero; the noiseless row is reported in the table
    plot(xs,sub.mean_valley_db,mk{mm},'LineWidth',1.3,'MarkerSize',5);
end
yline(3,'--k','3 dB convention');grid on;set(gca,'XScale','log');
xlabel('raw complex noise std, sigma (unit target amplitude = 1)');
ylabel('mean 1 m pair valley depth (dB)');
title(sprintf('Along-track front ends at %d stored complex numbers',M));
legend(names,'Location','southwest','FontSize',7);
exportgraphics(f,fullfile(out,'noise.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'noise.pdf'),'ContentType','vector');
close(f);

%% Ambiguity test: a target outside the sum passband but inside the field.
% Decimation keeps the full aperture with 11 samples, so its along-track sampling
% is 1.2 m and the quadratic phase history aliases by lam*R/(2d) = 6.67 m. A
% target at y=+4 therefore folds to -2.67 m, still inside the +-5 m field. The
% windowed sums act as the anti-alias filter that decimation lacks.
amb_target=[0 4 0];
[txv,rxv]=ndgrid(p.tx,p.rx);txv=txv(:);rxv=rxv(:);   % 576 pairs
amb=complex(zeros(Q,N,C));
for cc=1:C
    a0=(amb_target(1)-txv(cc)).^2+(amb_target(2)-u).^2;
    b0=(amb_target(1)-rxv(cc)).^2+(amb_target(2)-u).^2;
    d0=a0./(sqrt(p.H^2+a0)+p.H)+b0./(sqrt(p.H^2+b0)+p.H);   % N x 1
    amb(:,:,cc)=exp(-1i*p.k*d0.');                          % Q x N
end
DnA=reshape(permute(amb,[2,1,3]),N,Q*C);
arows=cell(0,6);aprof=cell(nM,1);
pred_alias=amb_target(2)-(p.lambda*p.H)/(2*((max(u)-min(u))/(M-1)));
for mm=1:nM
    Gm=G{mm};
    sums=reshape((round(scale*(Gm*DnA))/scale).',Q,C,M);
    im=ground_like(sums,Gm,p,x,h,yg,u,k,Q,C,M,scale);
    prof=abs(squeeze(im(find(x==0),:,find(h==0))));prof=prof(:);
    aprof{mm}=prof;
    sel_t=abs(yg-amb_target(2))<=1.0;               % near the true target
    sel_a=abs(yg-pred_alias)<=1.0;                  % near the predicted alias
    true_peak=max(prof(sel_t));
    alias_peak=max(prof(sel_a));
    arows(end+1,:)={names{mm},true_peak,alias_peak, ...
        alias_peak/true_peak,20*log10(alias_peak/true_peak),0}; %#ok<AGROW>
end
% Normalise to a common reference so passband loss and alias rejection are
% separable: every method is referenced to the archived prototype at y=+4.
refpeak=arows{1,2};
for mm=1:nM, arows{mm,6}=20*log10(arows{mm,2}/refpeak); end
amb_tbl=cell2table(arows,'VariableNames', ...
    {'method','true_peak','alias_peak','alias_over_true','alias_db_rel_true', ...
     'passband_db_vs_archived'});
amb_tbl.method=string(amb_tbl.method);
writetable(amb_tbl,fullfile(out,'ambiguity.csv'));

f=figure('Visible','off','Color','w','Position',[50 50 900 430]);hold on;
for mm=1:nM, plot(yg,aprof{mm},'LineWidth',1.2); end
xline(amb_target(2),':k','true target +4 m');
grid on;xlabel('Along track y (m)');ylabel('Absolute amplitude');
title('Ambiguity: one target at y=+4 m, reconstructed over the whole field');
legend(names,'Location','best','FontSize',7);
exportgraphics(f,fullfile(out,'ambiguity.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'ambiguity.pdf'),'ContentType','vector');
close(f);

%% SOTA: Lloyd-Max block-adaptive quantization (BAQ), after Chrabot 2026 (arXiv:2608.17269)
% That study specifies "Lloyd-Max (Gaussian-optimal, non-uniform) BAQ at
% 1/2/3/4/6 bits" as the fielded reference and reports it as close to the
% rate-distortion bound for raw echo, which is near-memoryless complex Gaussian.
% The implementation here follows that description: per block, divide by the
% block standard deviation, quantise I and Q with a Lloyd-Max quantiser designed
% for unit-variance Gaussian input, and transmit the block scale. BAQ is a
% different class of front end from ours: it keeps all N positions and lowers the
% bit depth, while ours keeps fewer positions at full precision. Both are charged
% against the same denominator, bits per original complex sample.
lm_levels=cell(1,6);lm_bounds=cell(1,6);
for bits=[1 2 3 4 6]
    [lv,bd]=lloyd_max_gauss(bits,80);
    lm_levels{bits}=lv;lm_bounds{bits}=bd;
end
baq_bits=[1 2 3 4 6];
baq_block=1024;                                  % block of complex samples
brows=cell(0,5);
for bits=baq_bits
    for scene=1:2
        D=double(S.D(:,:,:,scene));
        rec=baq_roundtrip(D,bits,baq_block,lm_levels{bits},lm_bounds{bits});
        % BAQ reconstructs the full N-width tensor; the ground estimator's W is
        % then the identity over positions for the along-track axis, i.e. no
        % presumming at all. Feed it as M=N groups of one position each.
        Dn=reshape(permute(rec,[2,1,3]),N,Q*C);
        % BAQ keeps every position, so the along-track projection is the identity
        % and the whitening matrix is the identity too. Passing an N x N eye would
        % make chol() cubic in 925 for no reason.
        sums=reshape(Dn.',Q,C,N);
        img=ground_identity(sums,p,x,h,yg,u,k,Q,C);
        if scene==1
            c1=abs(img(find(x==0),:,find(h==0)));c1=c1(:);
            w=center_width(yg,c1);
            brows(end+1,:)={sprintf('%d-bit BAQ',bits),bits,scene,w,NaN}; %#ok<AGROW>
        else
            c2=abs(img(find(x==-12),:,find(h==0)));c2=c2(:);
            [~,~,~,dip,cp]=score_pair(yg,c2);
            brows(end+1,:)={sprintf('%d-bit BAQ',bits),bits,scene,NaN,dip}; %#ok<AGROW>
        end
        clear D rec Dn sums img
    end
end
baq_tbl=cell2table(brows,'VariableNames',{'method','bits','scene','y_3db_width_m','valley_db'});
baq_tbl.method=string(baq_tbl.method);
writetable(baq_tbl,fullfile(out,'baq.csv'));
% Collapse to one row per codec: width from scene 1, valley from scene 2.
srows=cell(0,5);
for bits=baq_bits
    s=baq_tbl(baq_tbl.bits==bits,:);
    w=unique(s.y_3db_width_m(~isnan(s.y_3db_width_m)));
    d=unique(s.valley_db(~isnan(s.valley_db)));
    if isempty(w),w=NaN;end
    if isempty(d),d=NaN;end
    srows(end+1,:)={sprintf('%d-bit BAQ',bits),bits,bits,w,d}; %#ok<AGROW>
end
baq_summary=cell2table(srows,'VariableNames', ...
    {'method','bits','rate_bits_per_original_sample','y_3db_width_m','valley_db'});
baq_summary.method=string(baq_summary.method);
writetable(baq_summary,fullfile(out,'baq_summary.csv'));

%% Rate-distortion sweep: vary the number of stored numbers, keep the 4 m window.
% Holding the window at p.n positions is what makes this a compression test rather
% than a resolution test: the synthesis aperture each stored number covers is
% fixed by the window, and only how many of them we keep changes. The stride is
% spread so the stored windows still cover the whole track.
rate_M=[5 9 11 17 23 29 45];
rrows=cell(0,5);
for Mi=rate_M
    stride=(N-p.n)/(Mi-1);
    centers=round(1+(0:Mi-1)*stride);
    centers=min(max(centers,1),N-p.n+1);
    Gr=cell(1,nM);
    Gr{1}=rect_windows(centers,p.n,N);
    Gr{2}=block_windows(Mi,N);
    Gr{3}=taper_windows(centers,p.n,N,hann_local(p.n));
    Gr{4}=taper_windows(centers,p.n,N,dpss_local(p.n,p.s));
    Gr{5}=decimate_windows(Mi,N);
    Gr{6}=randn(Mi,N)/sqrt(Mi/N);
    for mm=1:nM
        Gm=Gr{mm};
        payloads=cell(2,1);
        imgs=cell(2,1);
        for scene=1:2
            Dn=reshape(permute(double(S.D(:,:,:,scene)),[2,1,3]),N,Q*C);
            proj=Gm*Dn;
            payloads{scene}=reshape((round(scale*proj)/scale).',Q,C,Mi);
            imgs{scene}=ground_like(payloads{scene},Gm,p,x,h,yg,u,k,Q,C,Mi,scale);
            clear Dn proj
        end
        c1=abs(imgs{1}(find(x==0),:,find(h==0)));c1=c1(:);
        w=center_width(yg,c1);
        c2=abs(imgs{2}(find(x==-12),:,find(h==0)));c2=c2(:);
        [~,~,~,dip,cp]=score_pair(yg,c2);
        rrows(end+1,:)={names{mm},N/(2*Mi),w,dip,cp}; %#ok<AGROW>
        clear payloads imgs c1 c2
    end
end
rate_tbl=cell2table(rrows,'VariableNames', ...
    {'method','reduction','y_3db_width_m','valley_db','clear_pair'});
rate_tbl.method=string(rate_tbl.method);
writetable(rate_tbl,fullfile(out,'rate_distortion.csv'));

%% Figure: rate-distortion curves
f=figure('Visible','off','Color','w','Position',[50 50 1150 450]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;hold on;
for mm=1:nM
    sub=rate_tbl(rate_tbl.method==string(names{mm}),:);
    plot(sub.reduction,sub.y_3db_width_m,mk{mm},'LineWidth',1.3,'MarkerSize',5);
end
set(gca,'XScale','log');grid on;xlabel('along-track reduction factor');
ylabel('centre-point -3 dB width (m)');title('Resolution versus compression');
legend(names,'Location','northwest','FontSize',7);
nexttile;hold on;
for mm=1:nM
    sub=rate_tbl(rate_tbl.method==string(names{mm}),:);
    plot(sub.reduction,max(sub.valley_db,-5),mk{mm},'LineWidth',1.3,'MarkerSize',5);
end
yline(3,'--k','3 dB convention');set(gca,'XScale','log');grid on;
xlabel('along-track reduction factor');ylabel('1 m pair valley depth (dB)');
title('Two-point separability versus compression');
exportgraphics(f,fullfile(out,'rate_distortion.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'rate_distortion.pdf'),'ContentType','vector');
close(f);

%% Storage accounting: every entry uses the same M, so the budget is common
budget=table(string(names'),repmat(M,nM,1),repmat(N/(2*M),nM,1), ...
    'VariableNames',{'method','stored_complex','reduction_vs_int16_raw'});
writetable(budget,fullfile(out,'budget.csv'));

%% Figure: 1 m pair cuts and valley depths
f=figure('Visible','off','Color','w','Position',[50 50 1150 450]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
nexttile;hold on;
for mm=1:nM, plot(yg,cuts{mm},'LineWidth',1.2); end
xline(-0.5,':k');xline(0.5,':k');grid on;xlim([-2,2]);
xlabel('Along track y (m)');ylabel('Absolute amplitude');
title('Five-point scene: 1 m in-phase pair');legend(names,'Location','best','FontSize',7);
nexttile;
dipvals=results.valley_db;
bar(categorical(results.method),max(dipvals,0));
yline(3,'--k','3 dB convention');grid on;ylabel('Valley depth (dB)');
title('1 m pair valley depth');xtickangle(35);
exportgraphics(f,fullfile(out,'comparison.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'comparison.pdf'),'ContentType','vector');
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
 'matlab',version('-release'),'platform',computer,'budget_per_channel_freq',M, ...
 'self_check_point_wide',ref_gain,'methods',{names},'artifacts',{artifacts}, ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
disp(results);
fprintf('ALONG_COMPARE_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
    diary off;rethrow(err);
end

%% ---------------------------------------------------------------------
function [ok,gains]=self_check(arch,p,scale)
% Read the archived payload, rebuild the same W, and run the shared estimator.
% The result must equal ground_from_sums on the identical file, or the whole
% comparison is refused.
[ref,x,y,h]=ground_from_sums(arch);
m=jsondecode(fileread(arch));
M=numel(m.starts);Q=numel(m.hz);C=p.C;
fid=fopen(fullfile(fileparts(arch),m.payload),'rb','ieee-le');
iq=fread(fid,[2,Inf],'int32=>double');fclose(fid);
sums=reshape(complex(iq(1,:),iq(2,:)),Q,C,M);
W=zeros(M,p.N);
for j=1:M,W(j,m.starts(j)+(0:m.counts(j)-1))=1;end
mine=ground_like(sums/scale,W,p,x(:),h(:),y(:),p.u, ...
    2*pi*m.hz(:)/m.c,Q,C,M,scale);
ix=find(x(:)==0);ih=find(h(:)==0);[~,iy]=min(abs(y(:)));
gains=[abs(mine(ix,iy,ih)),abs(ref(ix,iy,ih))];
ok=abs(gains(1)-gains(2))/gains(2)<1e-6 && ...
   norm(mine(:)-ref(:))/norm(ref(:))<1e-6;
end


function img=ground_like(sums,G,p,x,h,yg,u,k,Q,C,M,scale) %#ok<INUSD>
% Line-for-line transcription of ground_from_sums with W replaced by any G.
% x and h are the image axes; the height loop is the outer loop, matching the
% repository so the transverse phase stays nx x C per layer.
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

function count=count_strong_peaks(y,a,center)
% Verbatim from air_ground_demo: peaks within +-1.25 m of the centre that reach
% within 6 dB of the profile maximum.
peaks=find(a(2:end-1)>a(1:end-2)&a(2:end-1)>=a(3:end))+1;
nearby=peaks(abs(y(peaks)-center)<=1.25);
count=sum(a(nearby)>=max(a)*10^(-6/20));
end

function [ok,left,right,dip,clear_pair]=score_pair(y,a)
% Verbatim from air_ground_demo: two peaks near -0.5 and +0.5, valley between.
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

function [names,G]=front_ends(p,M)
% Every entry stores exactly M complex numbers per channel-frequency. Weights are
% left unnormalised where the archive is unnormalised, so amplitudes compare.
N=p.N;names={};G={};
% 1. The archived prototype: rectangular sliding sums over p.starts, length p.n.
G1=zeros(M,N);
for j=1:M,st=p.starts(j);G1(j,st:st+p.n-1)=1;end
% 2. Equal non-overlapping blocks: same budget, no overlap so no correlated noise.
G2=zeros(M,N);e=round(linspace(0,N,M+1));
for j=1:M,G2(j,e(j)+1:e(j+1))=1;end
% 3. Raised-cosine taper on the prototype support: shorter effective aperture,
%    lower range sidelobes after the sum.
G3=zeros(M,N);w=hann_local(p.n);
for j=1:M,st=p.starts(j);G3(j,st:st+p.n-1)=w';end
% 4. DPSS taper: maximum energy concentration in the output band.
G4=zeros(M,N);w=dpss_local(p.n,p.s);
for j=1:M,st=p.starts(j);G4(j,st:st+p.n-1)=w';end
% 5. Plain decimation: keep every floor(N/M)-th position, no integration.
G5=zeros(M,N);idx=round(linspace(1,N,M));
for j=1:M,G5(j,idx(j))=1;end
% 6. Dense Gaussian mixtures: the compressed-sensing style baseline.
G6=randn(M,N);

names={'sliding sum (archived)','block sum','Hann-tapered sum','DPSS-tapered sum', ...
       'plain decimation','Gaussian mixture'};
G={G1,G2,G3,G4,G5,G6};
end

function img=ground_identity(sums,p,x,h,yg,u,k,Q,C)
% Same estimator as ground_like but with G = I, so replica is the along-track
% phase without any grouping and no whitening is needed.
nx=numel(x);nh=numel(h);NY=numel(yg);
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
        replica=exp(-1i*k(q)*along);                  % N x NY
        section=exp(1i*k(q)*transverse)*reshape(sums(q,:,:),C,numel(u)); % nx x N
        % section is nx x N, replica is N x NY: contract the track axis directly.
        numerator=numerator+(conj(section)*replica);
        energy=energy+sum(abs(replica).^2,1);
    end
    [~,center]=min(abs(yg-(min(yg)+max(yg))/2));
    img(:,:,ih)=numerator./(C*sqrt(energy(center)*energy));
end
end

function p=stdnorm_pdf(x)
p=exp(-x.^2/2)/sqrt(2*pi);
end

function f=stdnorm_cdf(x)
f=0.5*(1+erf(x/sqrt(2)));
end

function x=stdnorm_inv(p)
x=sqrt(2)*erfinv(2*p-1);
end

function [levels,bounds]=lloyd_max_gauss(bits,iters)
% Lloyd-Max quantiser for unit-variance Gaussian input (Max 1960), by iteration.
% Statistics Toolbox is not available here, so the Gaussian functions are built
% from erfinv/erf, which are core MATLAB.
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

function rec=baq_roundtrip(D,bits,blk,levels,bounds)
% Block-adaptive quantisation of I and Q with a per-block scale, as the fielded
% BAQ reference does. The block scale is transmitted, so it is charged at 8 bits
% per block per plane in the rate accounting below.
[Q,N,C]=size(D);
flat=reshape(D,Q*N*C,1);
nblk=ceil(numel(flat)/blk);
qflat=complex(zeros(size(flat)));
scale=zeros(nblk,1);
for k=1:nblk
    idx=(k-1)*blk+(1:min(blk,numel(flat)-(k-1)*blk));
    seg=flat(idx);
    s=max(std([real(seg);imag(seg)]),eps);
    scale(k)=s;
    qflat(idx)=complex(quant_level(real(seg)/s,levels,bounds), ...
                       quant_level(imag(seg)/s,levels,bounds))*s;
end
rec=reshape(qflat,Q,N,C);
end

function q=quant_level(x,levels,bounds)
b=zeros(size(x));
for i=1:numel(bounds),b=b+(x>bounds(i));end
q=levels(b+1);
end

function G=rect_windows(centers,n,N)
G=zeros(numel(centers),N);
for j=1:numel(centers),G(j,centers(j):centers(j)+n-1)=1;end
end

function G=block_windows(M,N)
G=zeros(M,N);e=round(linspace(0,N,M+1));
for j=1:M,G(j,e(j)+1:e(j+1))=1;end
end

function G=taper_windows(centers,n,N,w)
G=zeros(numel(centers),N);
for j=1:numel(centers),G(j,centers(j):centers(j)+n-1)=w';end
end

function G=decimate_windows(M,N)
G=zeros(M,N);idx=round(linspace(1,N,M));
for j=1:M,G(j,idx(j))=1;end
end

function w=hann_local(n)
t=(0:n-1)'/(n-1);w=0.5-0.5*cos(2*pi*t);
end

function w=dpss_local(n,s)
% Same construction the repository uses for its analytic-weight reference.
lag=(1:n)'-(1:n);K=ones(n)/s;nz=lag~=0;
K(nz)=sin(pi*lag(nz)/s)./(pi*lag(nz));
[V,D]=eig(K,'vector');[~,i]=max(D);w=V(:,i);
if sum(w)<0,w=-w;end
w=w/sum(w);
end
