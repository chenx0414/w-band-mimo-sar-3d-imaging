%% Streamed fixed-point sums, per-window preview and ground-only reconstruction
clear; close all; clc;
root = fileparts(fileparts(mfilename('fullpath')));
disk = '/Volumes/wangsr/Archive/w-band-sar-study/simulation';
cache = fullfile(disk,'presumming-coarse3d','complex_results.mat');
assert(isfile(cache),'Run presumming_coarse3d first');
parent = fullfile(disk,'air-ground');
if ~isfolder(parent), mkdir(parent); end
source = sar_sha256([mfilename('fullpath') '.m']);
ground_source = sar_sha256(which('ground_from_sums'));
helper_source = sar_sha256(which('sar_sha256'));
s = load(cache,'p'); p = s.p;
cache_hash = sar_sha256(cache);
inputs_hash = hash_text(jsonencode(run_fingerprint(p)));
dest = fullfile(root,'output','air-ground');
% Reuse the newest run directory whose recorded inputs match this cache and
% geometry, so a re-run overwrites in place instead of leaving another copy.
[big,reused] = select_run_dir(parent,cache_hash,inputs_hash);
force = strcmp(getenv('SAR_FORCE_RERUN'),'1');
% If that directory already holds a complete product built from this exact
% source and cache, republish it rather than recomputing. The stored hashes are
% re-verified first, so a stale or partially written directory cannot skip.
if reused && ~force && republish_existing(big,dest,source,cache_hash)
    try
        index_run(fileparts(disk),big,source,struct('name',{},'sha256',{}));
    catch err
        fprintf('INDEX_SKIP %s\n',err.message);
    end
    cleanup_runs(parent,big,fileparts(disk));
    fprintf('Airborne preview and ground imaging: reused %s without recomputing\n',big);
    fprintf('Set SAR_FORCE_RERUN=1 to rebuild.\n');
    fprintf('AIR_GROUND_COMPLETE\n');
    return
end
% A reused directory may still hold artifacts from a previous source. Clear the
% report so the artifact scan below sees only what this run produces.
if reused && isfolder(fullfile(big,'report'))
    stale = dir(fullfile(big,'report'));
    for j=1:numel(stale)
        if ~stale(j).isdir, delete(fullfile(big,'report',stale(j).name)); end
    end
end
out = fullfile(big,'report'); mkdir(out);
diary(fullfile(out,'run.log'));
try
fprintf('Airborne preview and ground imaging from integer sums\n');
fprintf('执行：MATLAB R%s · %s · src/air_ground_demo.m\n',version('-release'),computer);
fprintf('SOURCE_SHA256 %s\n',source);
fprintf('External products: %s\n',big);
if reused
    fprintf('RUN_DIR reused in place (recomputing: source or inputs changed)\n');
else
    fprintf('RUN_DIR new\n');
end
rawbytes = 4*p.Q*p.C*p.N;
% Block length and the number of blocks inside one window both come from the
% geometry recorded by presumming_coarse3d, so a longer track or window propagates.
B = p.nb; scale = 1024;
% The archive stride is an encoding decision, not part of the echo geometry, so it
% is set here rather than travelling in p. Eleven positions is 0.167 m, threefold
% overlap, chosen from the blockstride sweep: it halves the displacement estimate
% error for three times the storage, and beyond it the estimate stops following its
% own floor.
bs = 11;
% The window is a whole number of blocks, so its sum is exactly the sum of the
% blocks already written to the short archive. An earlier definition carried a
% stray +1 to 265 samples against 264 in eight blocks, which forced the coarse
% product to be computed beside the fine one instead of from it.
assert(p.n == p.nblk*B && mod(p.s,B)==0,'Window must be a whole number of blocks');
nshort = numel(1:bs:p.N);
pred = table([p.M;nshort],[p.n;B],[p.s;B], ...
    [p.M;nshort]*8*p.Q*p.C,[p.s;B]/2, ...
    'VariableNames',{'records','max_pulses','stride_pulses','payload_bytes','continuous_reduction'});
writetable(pred,fullfile(out,'predictions.csv'));
section = section_geometry(p);
rawfile = matfile(cache);
names = {'point','five'};
modes = {'wide','short'};
preview = cell(2,1); weighted = cell(2,1); ground = cell(2,2);
archives = cell(2,2); bytes = zeros(2,2); ground_s = zeros(2,2);
row_s = zeros(p.M,2); interval_s = zeros(p.M,2);
total_air_s = zeros(2,1);
[w,concentration] = reference_weights(p);
for scene = 1:2
    % Replay driver holds the source in host RAM; the encoder consumes one position at a time.
    raw = rawfile.D(:,:,:,scene);
    [preview{scene},stems,row_s(:,scene),interval_s(:,scene),total_air_s(scene)] = ...
        flight(raw,p,B,bs,scale,section,big,names{scene}, ...
               scene==2 && strcmp(getenv('SAR_LIVE_PREVIEW'),'1'));
    for mode = 1:2
        manifest = [stems{mode} '.json'];
        verify_integer_records(raw,manifest);
        tick = tic;
        [ground{scene,mode},x,y,h] = ground_from_sums(manifest);
        ground_s(scene,mode) = toc(tick);
        archives{scene,mode} = manifest;
        f = dir([stems{mode} '.bin']); header = dir(manifest);
        bytes(scene,mode) = f.bytes+header.bytes;
        assert(f.bytes==pred.payload_bytes(mode));
    end
    weighted{scene} = weighted_reference(raw,p,w,scale,section);
    clear raw
end
ref = load(cache,'Ic','Ib','cutB','xd','yd','hd');
preview_err = zeros(2,1);
for scene = 1:2
    truth_preview = ref.Ic(:,:,:,scene);
    preview_err(scene) = norm(preview{scene}(:)-truth_preview(:))/norm(truth_preview(:));
end
assert(all(preview_err < 1e-3),'Fixed-point preview disagrees with floating-point baseline');
ix0 = find(x==0); ih0 = find(h==0); ixpair = find(x==-12);
coarse_cut = @(volume,ix) reshape(abs(volume(ix,:,ih0)),[],1);
axis_y = {p.ym,p.ym,y,y,ref.yd};
point = {coarse_cut(preview{1},ix0),coarse_cut(weighted{1},ix0), ...
         coarse_cut(ground{1,1},ix0),coarse_cut(ground{1,2},ix0), ...
         abs(ref.cutB(numel(ref.xd)+(1:numel(ref.yd)),1))};
offset = numel(ref.xd)+numel(ref.yd)+numel(ref.hd);
pair = {coarse_cut(preview{2},ixpair),coarse_cut(weighted{2},ixpair), ...
        coarse_cut(ground{2,1},ixpair),coarse_cut(ground{2,2},ixpair), ...
        abs(ref.cutB(offset+(1:numel(ref.yd)),2))};
labels = {'Preview';'DPSS preview';'Ground 4 m sums';'Ground 0.5 m blocks';'Full BP'};
for j = 1:numel(labels)
    g = axis_y{j}(:); a = point{j}(:);
    gain(j,1) = a(nearest(g,0));
    width(j,1) = center_width(g,a);
    central_point_peaks(j,1) = count_strong_peaks(g,a,0);
    [split(j,1),left(j,1),right(j,1),dip(j,1),clear_pair(j,1)] = score_pair(g,pair{j});
end
assert(all(abs(gain(3:4)-1)<1e-3),'Ground unit gain check failed');
assert(all(central_point_peaks(3:4)==1),'Ground model splits the isolated central point');
quality = table(labels,gain,width,central_point_peaks,split,left,right,dip,clear_pair,'VariableNames', ...
    {'method','center_gain','center_3db_width_m','single_strong_peaks','two_peaks','left_m','right_m','valley_db','clear_pair'});
writetable(quality,fullfile(out,'quality.csv'));
cost = table(modes',pred.records,repmat(rawbytes,2,1),bytes(2,:)',rawbytes./bytes(2,:)', ...
    pred.continuous_reduction,ground_s(2,:)','VariableNames', ...
    {'archive','records','raw_iq_bytes','archive_bytes','segment_reduction','continuous_reduction','ground_host_s'});
writetable(cost,fullfile(out,'costs.csv'));
timing = table(p.ym,(p.starts(:)+p.n-2)*p.du/50,row_s(:,2),interval_s(:,2), ...
    'VariableNames',{'center_m','arrival_at_50mps_s','section_host_s','replay_interval_host_s'});
writetable(timing,fullfile(out,'preview_timing.csv'));
stress_cases(out,big,p,B,bs,scale,section);
plots(out,labels,axis_y,point,pair,x,h,p.ym,y,preview{2},ground{2,1},ground{2,2},ref.Ib(:,:,:,2));
save(fullfile(big,'images.mat'),'preview','weighted','ground','x','y','h','-v7.3');
art = dir(out); artifacts = struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext] = fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1) = struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name)));
    end
end
assert(strcmp(source,sar_sha256([mfilename('fullpath') '.m'])) && ...
    strcmp(ground_source,sar_sha256(which('ground_from_sums'))) && ...
    strcmp(helper_source,sar_sha256(which('sar_sha256'))),'Source changed during run');
metrics = struct('source_sha256',source,'ground_sha256',ground_source, ...
    'hash_helper_sha256',helper_source,'cache_sha256',cache_hash, ...
    'inputs_sha256',inputs_hash, ...
    'matlab',version('-release'),'platform',computer,'manifests',{archives},'external_run',big, ...
    'preview_relative_error',preview_err,'filter_concentration_rect_dpss',concentration, ...
    'host_flight_replay_s',total_air_s,'artifacts',{artifacts});
jsonwrite(fullfile(out,'metrics.json'),metrics);
disp(quality); disp(cost);
% Publish the log with its completion marker only after figures, tables and metadata exist.
if ~isfolder(dest), mkdir(dest); end
lock = java.io.File(fullfile(parent,'publish.lock'));
assert(lock.mkdir(),'Another run is publishing');
guard = onCleanup(@() lock.delete());
if isfile(fullfile(dest,'run.log')), delete(fullfile(dest,'run.log')); end
for j=1:numel(artifacts)
    name = artifacts(j).name; copyfile(fullfile(out,name),fullfile(dest,name));
    assert(strcmp(sar_sha256(fullfile(dest,name)),artifacts(j).sha256));
end
copyfile(fullfile(out,'metrics.json'),fullfile(dest,'metrics.json'));
% Register the run before closing the log so the outcome lands in run.log, which
% also keeps the completion marker the last line. Registering must not turn a
% finished experiment into a failure: a missing, read-only or malformed index
% only reports its own skip reason.
try
    index_run(fileparts(disk),big,source,artifacts);
catch err
    fprintf('INDEX_SKIP %s\n',err.message);
end
fprintf('AIR_GROUND_COMPLETE\n'); diary off;
copyfile(fullfile(out,'run.log'),fullfile(dest,'run.log')); clear guard
cleanup_runs(parent,big,fileparts(disk));
catch err
    diary off; clear guard; rethrow(err);
end

function [preview,stems,section_s,interval_s,total_s] = flight(raw,p,B,bs,scale,geo,big,name,live)
stems = {fullfile(big,[name '_wide']),fullfile(big,[name '_short'])};
wide = fopen([stems{1} '.bin'],'wb','ieee-le'); assert(wide>=0);
close_wide = onCleanup(@() fclose(wide));
short = fopen([stems{2} '.bin'],'wb','ieee-le'); assert(short>=0);
close_short = onCleanup(@() fclose(short));
starts = {p.starts,1:bs:p.N};
counts = {repmat(p.n,1,p.M),min(B,p.N-starts{2}+1)};
acc = zeros(2,p.Q,p.C,'int32');
history = zeros(2,p.Q,p.C,p.nblk,'int32');
running = acc; slot = 1; winIdx = 1;
preview = zeros(numel(p.x),p.M,numel(p.h));
section_s = zeros(p.M,1); interval_s = section_s;
if live
    fig = figure('Name','Flight replay','Visible','on');
    im = imagesc(p.x,p.ym,nan(p.M,numel(p.x))); axis xy; colorbar;
    caxis([-35 5]); xlabel('Cross track (m)'); ylabel('Along track (m)');
end
% The grouping comes from block_stream, which block_stream_test pins on toy data:
% every block is the direct sum of its own samples, every window likewise, and every
% window equals the sum of the disjoint subset of archived blocks that covers it.
% The loop that used to live here duplicated that arithmetic in a form that could
% only be debugged through the imaging chain, and twice was not.
% Quantise once, then let block_stream group the integers. Summing after rounding is
% what the archive format means; summing the float echo and rounding once would give
% a different, and wrongly exact, result.
iqall=zeros(2,p.Q,p.C,p.N,'int32');
for pulse=1:p.N
    iqall(:,:,:,pulse)=quantize(reshape(raw(:,pulse,:),p.Q,p.C),scale);
end
cq=complex(squeeze(iqall(1,:,:,:)),squeeze(iqall(2,:,:,:)));   % Q x C x N
cq=permute(cq,[1 3 2]);                                       % Q x N x C
S=block_stream(cq,p,bs);
for i=1:numel(S.short.start)
    pkt=zeros(2,p.Q,p.C,'int32');
    pkt(1,:,:)=int32(real(S.short.sum(:,:,i)));
    pkt(2,:,:)=int32(imag(S.short.sum(:,:,i)));
    write_iq(short,pkt);
end
clock=tic;
for index=1:p.M
    pkt=zeros(2,p.Q,p.C,'int32');
    pkt(1,:,:)=int32(real(S.wide.sum(:,:,index)));
    pkt(2,:,:)=int32(imag(S.wide.sum(:,:,index)));
    write_iq(wide,pkt);
    tick=tic;
    z=complex(real(S.wide.sum(:,:,index)),imag(S.wide.sum(:,:,index)))/(scale*p.n);
    preview(:,index,:)=apply_section(z,p,geo);
    section_s(index)=toc(tick);
    if live && isgraphics(fig)
        a=max(abs(preview),[],3).';
        a(index+1:end,:)=NaN;
        set(im,'CData',20*log10(max(a,1e-6)));
        title(sprintf('Acquired %d of %d sections',index,p.M)); drawnow;
    end
end
interval_s(:)=toc(clock)/p.M;
clear close_wide close_short
total_s = toc(clock);
for mode = 1:2
    [~,base] = fileparts(stems{mode});
    m = struct('format','SAR-SUM-IQ32LE-v1','payload',[base '.bin'], ...
        'counts_per_unit',scale,'starts',starts{mode},'counts',counts{mode}, ...
        'positions',p.N,'u_first',p.u(1),'du',p.du,'tx',p.tx,'rx',p.rx, ...
        'hz',p.fc+p.nu,'H',p.H,'c',p.c,'x',p.x,'h',p.h, ...
        'y_min',min(p.ym),'y_max',max(p.ym),'sha256',sar_sha256([stems{mode} '.bin']));
    jsonwrite([stems{mode} '.json'],m);
end
end

function iq = quantize(sample,scale)
v = round(scale*[real(sample(:)).';imag(sample(:)).']);
assert(all(v(:)>=-8192 & v(:)<=8191),'14-bit I/Q clipped');
iq = reshape(int32(v),2,size(sample,1),size(sample,2));
end

function write_iq(fid,iq)
assert(fwrite(fid,iq,'int32')==numel(iq),'Incomplete packet write');
end

function verify_integer_records(raw,manifest)
m = jsondecode(fileread(manifest));
fid = fopen(fullfile(fileparts(manifest),m.payload),'rb','ieee-le');
assert(fid>=0); guard = onCleanup(@() fclose(fid));
Q = size(raw,1); C = size(raw,3);
for j = 1:numel(m.starts)
    data = raw(:,m.starts(j)+(0:m.counts(j)-1),:);
    expected = [reshape(sum(round(m.counts_per_unit*real(data)),2),1,[]); ...
                reshape(sum(round(m.counts_per_unit*imag(data)),2),1,[])];
    assert(isequal(expected,fread(fid,[2,Q*C],'int32=>double')),'Integer sum mismatch');
end
assert(isempty(fread(fid,1)));
end

function geo = section_geometry(p)
[x,h] = ndgrid(p.x,p.h); [tx,rx] = ndgrid(p.tx,p.rx);
R = p.H-h(:);
at = (x(:)-tx(:).').^2; ar = (x(:)-rx(:).').^2;
d = at./(sqrt(R.^2+at)+R)+ar./(sqrt(R.^2+ar)+R)-2*h(:);
dr = p.c/(2*p.F*(p.nu(2)-p.nu(1)));
bin = d/(2*dr)+p.F/2+1;
base = floor(bin); assert(all(base(:)>=1 & base(:)<p.F));
geo.ids = base+(0:p.C-1)*p.F;
geo.frac = bin-base; geo.phase = exp(1i*p.kc*d);
geo.bins = mod(-(p.Q-1)/2:(p.Q-1)/2,p.F)+1;
end

function image = apply_section(z,p,geo)
spectrum = complex(zeros(p.F,p.C)); spectrum(geo.bins,:) = z;
r = fftshift(ifft(spectrum,[],1),1)*p.F/p.Q;
samples = r(geo.ids).*(1-geo.frac)+r(geo.ids+1).*geo.frac;
image = reshape(mean(samples.*geo.phase,2),numel(p.x),numel(p.h));
end

function [w,concentration] = reference_weights(p)
% Principal eigenvector maximizes energy below output Nyquist at fixed support.
lag = (1:p.n)'-(1:p.n);
K = ones(p.n)/p.s; nz = lag~=0;
K(nz) = sin(pi*lag(nz)/p.s)./(pi*lag(nz));
[V,D] = eig(K,'vector'); [~,i] = max(D); w = V(:,i)/sum(V(:,i));
box = ones(p.n,1)/p.n;
concentration = [box'*K*box/(box'*box),w'*K*w/(w'*w)];
end

function volume = weighted_reference(raw,p,w,scale,geo)
volume = zeros(numel(p.x),p.M,numel(p.h));
for m=1:p.M
    samples = raw(:,p.starts(m)+(0:p.n-1),:);
    quantized = complex(round(scale*real(samples)),round(scale*imag(samples)))/scale;
    z = reshape(sum(quantized.*w.',2),p.Q,p.C);
    volume(:,m,:) = apply_section(z,p,geo);
end
end

function width = center_width(g,a)
center = nearest(g,0); level = a(center)*10^(-3/20);
lo = find(a(1:center)<=level,1,'last');
hi = center-1+find(a(center:end)<=level,1);
width = NaN;
if ~isempty(lo) && ~isempty(hi)
    left = interp1(a(lo:lo+1),g(lo:lo+1),level);
    right = interp1(a(hi-1:hi),g(hi-1:hi),level);
    width = right-left;
end
end

function count = count_strong_peaks(y,a,center)
peaks = find(a(2:end-1)>a(1:end-2) & a(2:end-1)>=a(3:end))+1;
nearby = peaks(abs(y(peaks)-center)<=1.25);
count = sum(a(nearby)>=max(a)*10^(-6/20));
end

function [ok,left,right,dip,clear_pair] = score_pair(y,a)
peaks = find(a(2:end-1)>a(1:end-2) & a(2:end-1)>=a(3:end))+1;
lo = peaks(abs(y(peaks)+0.5)<=0.25); hi = peaks(abs(y(peaks)-0.5)<=0.25);
ok = false; clear_pair = false; left = NaN; right = NaN; dip = NaN;
if isempty(lo) || isempty(hi), return; end
[~,i] = max(a(lo)); lo = lo(i); [~,i] = max(a(hi)); hi = hi(i);
left = y(lo); right = y(hi);
dip = 20*log10(min(a([lo,hi]))/min(a(lo:hi)));
ok = dip>0;
clear_pair = dip>=3 && min(a([lo,hi]))>=max(a)*10^(-6/20);
end

function stress_cases(out,big,p,B,bs,scale,geo)
% Off-grid truth and one fixed complex noise realization across runs.
% Never pass the scoring column, locations, amplitudes or order into ground reconstruction.
phases = [0,0,90,180]; amp = [0,0.7,0.7,0.7];
names = {'single','phase0','phase90','phase180'};
[tx,rx] = ndgrid(p.tx,p.rx);
true_x = 7.7; true_h = -1; left_y = -0.37; right_y = 0.63;
noise_std = 0.5;
rows = cell(0,10);
for test = 1:4
    rng(20261119,'twister');
    raw = complex(zeros(p.Q,p.N,p.C));
    for c=1:p.C
        first = echo_legpair(true_x,left_y,true_h,p,tx(c),rx(c));
        second = echo_legpair(true_x,right_y,true_h,p,tx(c),rx(c));
        noise = (randn(p.Q,p.N)+1i*randn(p.Q,p.N))*noise_std/sqrt(2);
        raw(:,:,c) = first + amp(test)*exp(1i*pi*phases(test)/180)*second + noise;
    end
    [preview,stems] = flight(raw,p,B,bs,scale,geo,big,names{test},false);
    clear raw
    methods = {'preview','wide','short'};
    for j=1:3
        if j==1
            v=preview; x=p.x; y=p.ym; h=p.h;
        else
            [v,x,y,h]=ground_from_sums([stems{j-1} '.json']);
        end
        [~,ix]=min(abs(x-true_x)); [~,ih]=min(abs(h-true_h));
        a=reshape(abs(v(ix,:,ih)),[],1); y=y(:);
        strong=count_strong_peaks(y,a,(left_y+right_y)/2);
        [ok,lo,hi,dip,clear_pair]=score_pair(y-(left_y+right_y)/2,a);
        rows(end+1,:)={names{test},methods{j},amp(test),phases(test),ok, ...
            lo+(left_y+right_y)/2,hi+(left_y+right_y)/2,dip,strong,clear_pair}; %#ok<AGROW>
    end
end
writetable(cell2table(rows,'VariableNames',{'scene','method','second_amplitude', ...
    'phase_deg','passes_pair_test','left_m','right_m','valley_db','local_peaks_above_minus6db','clear_pair'}), ...
    fullfile(out,'stress.csv'));
end

function echo = echo_legpair(x,y,h,p,tx,rx)
R=p.H-h; dy=(p.u.'-y).^2;
at=(x-tx)^2+dy; ar=(x-rx)^2+dy;
delta=at./(sqrt(R^2+at)+R)+ar./(sqrt(R^2+ar)+R)-2*h;
echo=exp(-1i*p.k*delta);
end

function plots(out,labels,axes_y,point,pair,x,h,ym,y,preview,wide,short,bp)
f = figure('Visible','off','Color','w','Position',[50 50 1050 420]);
tiledlayout(1,2,'Padding','compact','TileSpacing','compact');
colors = lines(5); styles = {'-o','--s','-.','-','--'};
for panel=1:2
    nexttile; hold on;
    if panel==1, cuts = point; else, cuts = pair; end
    for j = 1:5
        plot(axes_y{j},cuts{j},styles{j},'Color',colors(j,:),'LineWidth',1.4,'MarkerSize',4);
    end
    grid on; xlabel('Along track (m)'); ylabel('Absolute amplitude');
    if panel==1
        title('Central point response'); legend(labels,'Location','northeast','FontSize',8);
    else
        xline(-0.5,':k'); xline(0.5,':k'); title('Five-point scene: 1 m pair'); xlim([-2,2]);
    end
end
export_pair(f,out,'profiles');
f = figure('Visible','off','Color','w','Position',[50 50 1030 640]);
tiledlayout(2,2,'Padding','compact','TileSpacing','compact');
sets = {preview,wide,short,bp}; ys = {ym,y,y,ym};
titles = {'Airborne preview','Ground from 4 m sums','Ground from 0.5 m blocks', ...
    sprintf('Full BP (%d displayed rows)', numel(ym))};
peak = max(cellfun(@(a) max(abs(a(:))),sets));
for j=1:4
    nexttile;
    imagesc(x,ys{j},20*log10(max(max(abs(sets{j}),[],3).'/peak,1e-6)));
    axis xy; caxis([-25,0]); cb=colorbar; ylabel(cb,'dB');
    xlabel('Cross track (m)'); ylabel('Along track (m)'); title(titles{j});
end
sgtitle(sprintf('Five-point volume, maximum over height %.1f to %.1f m',min(h),max(h)));
export_pair(f,out,'projections');
end

function export_pair(f,out,name)
exportgraphics(f,fullfile(out,[name '.png']),'Resolution',150);
exportgraphics(f,fullfile(out,[name '.pdf']),'ContentType','vector');
close(f);
end

function fp=run_fingerprint(p)
% Everything that changes what a run produces. The cache itself is hashed
% separately; this covers the geometry the script derives from the cache.
fp=struct('track_m',p.track_m,'win_m',p.win_m,'step_m',p.step_m, ...
    'block_m',p.block_m,'N',p.N,'M',p.M,'nb',p.nb,'C',p.C,'Q',p.Q, ...
    'x',p.x,'h',p.h,'fc',p.fc,'B',p.B,'H',p.H);
end

function h=hash_text(s)
% Small SHA-256 over a string, so a fingerprint can be compared with one call.
f=tempname; fid=fopen(f,'w'); fprintf(fid,'%s',s); fclose(fid);
h=sar_sha256(f); delete(f);
end

function [big,reused]=select_run_dir(parent,cache_hash,inputs_hash)
% Reuse an existing run directory only when its recorded cache and inputs match
% exactly. The new directory is created only when nothing matches, so a dry
% lookup never leaves an empty directory behind.
reused=false; big='';
d=dir(parent); d=d([d.isdir] & ~startsWith({d.name},'.'));
stamps=zeros(0,1); names={};
for j=1:numel(d)
    mf=fullfile(parent,d(j).name,'report','metrics.json');
    if ~isfile(mf), continue; end
    try
        m=jsondecode(fileread(mf));
    catch
        continue
    end
    % Older metrics carry no inputs hash; treat those as unusable for reuse.
    if ~isfield(m,'inputs_sha256') || ~isfield(m,'cache_sha256'), continue; end
    if strcmp(m.cache_sha256,cache_hash) && strcmp(m.inputs_sha256,inputs_hash)
        stamps(end+1,1)=d(j).datenum; names{end+1}=d(j).name; %#ok<AGROW>
    end
end
if isempty(names)
    big=tempname(parent); mkdir(big);
    return
end
[~,i]=max(stamps);
big=fullfile(parent,names{i}); reused=true;
end

function ok=republish_existing(big,dest,source,cache_hash)
% Republish a finished product only if every recorded artifact still hashes to
% its recorded value and the source and cache are unchanged. Returns false at
% the first discrepancy so the caller falls through to a full recompute.
ok=false;
mf=fullfile(big,'report','metrics.json');
if ~isfile(mf), return; end
try
    m=jsondecode(fileread(mf));
catch
    return
end
if ~isfield(m,'source_sha256') || ~strcmp(m.source_sha256,source), return; end
if ~isfield(m,'cache_sha256') || ~strcmp(m.cache_sha256,cache_hash), return; end
if ~isfield(m,'artifacts') || isempty(m.artifacts), return; end
if ~isfolder(dest), mkdir(dest); end
for j=1:numel(m.artifacts)
    a=m.artifacts(j);
    src=fullfile(big,'report',a.name);
    if ~isfile(src), return; end
    if ~strcmp(sar_sha256(src),a.sha256), return; end
    copyfile(src,fullfile(dest,a.name));
    if ~strcmp(sar_sha256(fullfile(dest,a.name)),a.sha256), return; end
end
copyfile(mf,fullfile(dest,'metrics.json'));
log=fullfile(big,'report','run.log');
if isfile(log), copyfile(log,fullfile(dest,'run.log')); end
ok=true;
end

function cleanup_runs(parent,keep,disk)
% Delete superseded run directories, never the one this run used. Default keeps
% two most recent in addition to the active one; SAR_KEEP_RUNS overrides, and 0
% disables deletion entirely so nothing is removed without an explicit choice.
keep_n=str2double(getenv('SAR_KEEP_RUNS'));
if isnan(keep_n), keep_n=2; end
if keep_n<0, keep_n=0; end
d=dir(parent); d=d([d.isdir] & ~startsWith({d.name},'.'));
if isempty(d), return; end
stamps=[d.datenum]; order=sort(stamps,'descend');
% Protect the active directory and the newest keep_n others.
protected={};
% Newest first, with the active directory pinned to the front so it is never
% considered for deletion regardless of its timestamp.
[~,act]=fileparts(keep);
[~,ord]=sort([d.datenum],'descend');
actIdx=find(strcmp({d.name},act),1);
if ~isempty(actIdx), ord=[actIdx, ord(ord~=actIdx)]; end
ndel=max(0,numel(d)-keep_n-1);
removed=0; freed=0; gone={};
for j=1:ndel
    victim=fullfile(parent,d(ord(end-j+1)).name);
    if isfolder(victim) && ~strcmp(victim,keep)
        s=dir(fullfile(victim,'**','*'));
        bytes=sum([s(~[s.isdir]).bytes]);
        try
            rmdir(victim,'s');
            removed=removed+1; freed=freed+bytes; gone{end+1}=d(ord(end-j+1)).name; %#ok<AGROW>
        catch err
            fprintf('CLEANUP_SKIP %s\n',err.message);
        end
    end
end
if removed>0
    fprintf('CLEANUP removed %d run(s), %.0f MiB freed (keep %d + active)\n', ...
        removed,freed/2^20,keep_n);
end
try
    idx=fullfile(disk,'INDEX.md');
    if isfile(idx)
        t=fileread(idx);
        for j=1:numel(gone)
            t=regexprep(t,['\| `' gone{j} '/`[^\n]*\n'],'');
        end
        fid=fopen(idx,'w'); fprintf(fid,'%s',t); fclose(fid);
    end
catch err
    fprintf('CLEANUP_INDEX_SKIP %s\n',err.message);
end
end

function index_run(storage,big,source,artifacts,repo)
% Append or refresh one row in the disk index so no run directory becomes an orphan.
% The run is already published at this point, so a missing or read-only index must
% not turn a finished experiment into a failure. repo is optional: it locates the
% metrics.json that marks the active run, and defaults to this file's repository.
index = fullfile(storage,'INDEX.md');
begin = '<!-- BEGIN air-ground runs (auto-generated by src/air_ground_demo.m) -->';
finish = '<!-- END air-ground runs -->';
if ~isfile(index)
    fprintf('INDEX_SKIP absent: %s\n',index); return
end
text = fileread(index);
head = strfind(text,begin); tail = strfind(text,finish);
if numel(head)~=1 || numel(tail)~=1 || tail<head
    fprintf('INDEX_SKIP no managed block\n'); return
end
[~,tag] = fileparts(big);
files = dir(fullfile(big,'**','*'));
files = files(~[files.isdir] & ~startsWith({files.name},'.'));
size_bytes = sum([files.bytes]);
% Count the report artifacts this run published. Deriving it from the report
% directory keeps the row correct when the caller passes a count instead of the
% artifact struct, as a backfill does.
produced = 0;
report = fullfile(big,'report');
if isfolder(report)
    r = dir(report);
    visible = ~[r.isdir] & ~startsWith({r.name},'.');
    [~,~,ext] = cellfun(@fileparts,{r.name},'UniformOutput',false);
    produced = sum(visible & ismember(ext,{'.csv','.png','.pdf'}));
end
% The published artifact list is the authority when the caller supplies it;
% the directory count then only guards against a mismatch.
if isstruct(artifacts) && ~isempty(artifacts)
    if numel(artifacts)~=produced
        fprintf('INDEX_NOTE report lists %d artifacts, directory has %d\n', ...
            numel(artifacts),produced);
    end
    produced = numel(artifacts);
end
counts_per_unit = 0;
manifest = fullfile(big,'five_wide.json');
if isfile(manifest), counts_per_unit = jsondecode(fileread(manifest)).counts_per_unit; end
% Active means the published metrics of the repository name this directory.
if nargin<5
    repo = fileparts(fileparts(mfilename('fullpath')));
end
published = fullfile(repo,'output','air-ground','metrics.json');
active = false;
if isfile(published)
    try %#ok<CTCH>
        active = strcmp(jsondecode(fileread(published)).external_run,big);
    catch
        active = false;
    end
end
if active, state = '`ACTIVE`'; else, state = '可删'; end
row = sprintf('| `%s/` | %s | `%s` | %s | %d 个产物, %d counts/unit, %s |', ...
    tag, human_size(size_bytes), source(1:8), datestr(now,31), produced, ...
    counts_per_unit, state);
% Rebuild the block from existing rows plus this one, replaced in place if present.
lines = regexp(text,'\r?\n','split');
before = find(contains(lines,begin),1);
after = find(contains(lines,finish),1);
rows = lines(before+1:after-1); rows = rows(:);
rows = rows(startsWith(rows,'| `')); rows = rows(:);
% At most one row may be active, so a new run clears the marker the previous one
% left behind. Updating only this row would let stale ACTIVE labels accumulate.
rows = regexprep(rows,'`ACTIVE`','可删');
keep = rows(~startsWith(rows,['| `' tag '/`'])); keep = keep(:);
touched = strjoin([keep; {row}],'\n');
out = [lines(1:before).'; regexp(touched,'\r?\n','split').'; lines(after:end).'];
try
    fid = fopen(index,'w');
    assert(fid>=0,'cannot open index');
    fprintf(fid,'%s\n',out{:});
    fclose(fid);
    fprintf('INDEX_ROW %s\n',tag);
catch err
    fprintf('INDEX_SKIP %s\n',err.message);
end
end

function d = human_size(bytes)
if bytes>=1024^3
    d = sprintf('%.1fG',bytes/1024^3);
elseif bytes>=1024^2
    d = sprintf('%.0fM',bytes/1024^2);
else
    d = sprintf('%.1fK',bytes/1024);
end
end

function jsonwrite(file,value)
fid = fopen(file,'w'); assert(fid>=0);
guard = onCleanup(@() fclose(fid));
s = jsonencode(value); assert(fwrite(fid,s,'char')==numel(s));
end

function i=nearest(axis,value)
% Index of the axis entry closest to value. Section centres sit half a sample off
% the nominal grid when the window holds an even number of positions, so exact
% equality against zero no longer resolves to a single entry.
[~,i]=min(abs(axis(:)-value));
end
