%% Measured 3DRIED: y-window complex sums -> x-z sections -> coarse 3-D volume
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','public-coarse3d');
big='/Volumes/wangsr/w-band-sar-study/results/public-coarse3d';
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
fprintf('执行：MATLAB R%s · %s · src/public_coarse3d.m\n',version('-release'),computer);
fprintf('3DRIED measured 3D supplement: indoor mechanical scan, NOT airborne nadir\n');
fprintf('Started: %s\n',datestr(now,30));
hash=sha256file([mfilename('fullpath'),'.m']);fprintf('SOURCE_SHA256 %s\n',hash);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
    'defaultAxesFontSize',10,'defaultAxesFontName','Helvetica','defaultLineLineWidth',1.4);
raw='/Volumes/wangsr/w-band-sar-study/datasets/3dried/multiple_targets_6/output_rawdata.mat';
p.c=299792458;p.nx=407;p.ny_original=200;p.ny=196;p.nf=256;p.dx=.001;p.dy=.002;
p.n=21;p.step=5;p.starts=1:p.step:p.ny-p.n+1;p.M=numel(p.starts);
p.ax=((0:p.nx-1)-floor(p.nx/2))*p.dx;
p.ay=((0:p.ny-1)-floor(p.ny_original/2))*p.dy;
p.y=p.ay(p.starts)+(p.n-1)*p.dy/2;p.x=-.15:.01:.15;p.z=.50:.01:.70;
p.nfft=4096;p.raybatch=128;p.voxelbatch=1024;
p.scope='Indoor near-field mechanical aperture, receiver 1. Last 4 y rows excluded from BOTH methods.';
p.normalization='Uniform spatial averages; same frequency Hann. Maps use max peak across BOTH volumes; no per-method scaling. Cuts use BP grid peak without amplitude clipping.';
p.frequency_assumption='First RF sample = metadata startFreq; ADC startTime is absent. Positive measured phase exp(+i 4*pi*f*R/c), as previously verified against 3DRIED author coordinates.';
p.coarse_definition='Mean same-frequency samples over each y block, x-z focusing at that block center, stack 36 sections; no sum over block centers.';
assert(p.M==36 && p.starts(end)+p.n-1==p.ny);

%% Read the actual complex ADC; author serpentine correction retains original row indexing
tick=tic;a=load(raw);metadata=a.adcRawData.rfParams;
assert(isequal(size(a.adcRawData.data{1}),[1,4,p.nf]) && ~isreal(a.adcRawData.data{1}));
p.f=metadata.startFreq*1e9+metadata.freqSlope*1e12*(0:p.nf-1)/(metadata.sampleRate*1e6);
p.df=p.f(2)-p.f(1);p.fc=p.f(1)+p.nf/2*p.df;p.wf=(.5-.5*cos(2*pi*(0:p.nf-1)/(p.nf-1))).';
p.qf=(-p.nf/2:p.nf/2-1)';p.dr=p.c/(2*p.nfft*p.df);p.rfirst=-p.nfft/2*p.dr;
E=complex(zeros(p.nx,p.ny,p.nf,'single'));
for j=1:p.ny
    frames=(j-1)*p.nx+floor(j/p.ny_original*43)+(1:p.nx);
    for i=1:p.nx,E(i,j,:)=a.adcRawData.data{frames(i)}(1,1,:);end
    if mod(j,2)==0,E(:,j,:)=flip(E(:,j,:),1);end
end
clear a;load_s=toc(tick);
fprintf('RAW: %d x %d x %d complex samples, last 4 scan rows excluded; %.2f s load\n',size(E),load_s);

%% Scalar predictions written before measured or synthetic image calculations
lambda_min=p.c/max(p.f);L=(p.n-1)*p.dy;Rmin=min(p.z);
edge=(L/2)^2/(hypot(Rmin,L/2)+Rmin);
pred=struct('window_length_m',L,'step_m',p.step*p.dy,'windows',p.M, ...
    'max_window_at_Rmin_m',sqrt(Rmin*lambda_min+lambda_min^2/16), ...
    'center_edge_phase_highest_f_rad',4*pi*edge/lambda_min, ...
    'book_nominal_scale_at_Rmin_m',sqrt(Rmin*lambda_min)/2, ...
    'range_resolution_no_taper_m',p.c/(2*p.nf*p.df), ...
    'mean_range_coarse_y_scale_m',(p.c/p.fc)*mean(p.z)/(2*L), ...
    'mean_range_full_y_scale_m',(p.c/p.fc)*mean(p.z)/(2*(p.ny-1)*p.dy), ...
    'payload_fraction',p.M/p.ny);
assert(pred.center_edge_phase_highest_f_rad<pi/2);
writetable(struct2table(pred),fullfile(out,'predictions.csv'));
fprintf('PREDICTIONS_WRITTEN: 4 cm window, phase %.6f rad, %d output sections\n',pred.center_edge_phase_highest_f_rad,p.M);
[X,Y,Z]=ndgrid(p.x,p.y,p.z);Q=[X(:),Y(:),Z(:)];
[XX,ZZ]=ndgrid(p.x,p.z);Qxz=[XX(:),ZZ(:)];
[AX,AY]=ndgrid(p.ax,p.ay);ax=AX(:);ay=AY(:);D=reshape(E,[],p.nf);clear E;

%% Independently generated spherical point: same signs, axes, and range interpolation
diagclock=tic;truth=[.02,0,.60];
Rt=sqrt((ax-truth(1)).^2+(ay-truth(2)).^2+truth(3)^2);
Ep=single(exp(1i*(4*pi/p.c)*Rt*p.f));
Zp=sliding_mean(reshape(Ep,p.nx,p.ny,p.nf),p);
[Ip,~]=sections(Zp,Qxz,p);
Vp=permute(reshape(Ip,numel(p.x),numel(p.z),p.M),[1,3,2]);
[~,ip]=max(abs(Vp(:)));recovered_coarse=Q(ip,:);
[xt,yt,zt]=ndgrid(truth(1)+(-.004:.002:.004),truth(2)+(-.004:.002:.004),truth(3)+(-.01:.005:.01));
Qt=[xt(:),yt(:),zt(:)];[Bp,~]=backproject(Ep,ax,ay,Qt,p,'synthetic local cube');
[~,ib]=max(abs(Bp));recovered_bp=Qt(ib,:);
assert(max(abs(recovered_coarse-truth))<1e-10 && max(abs(recovered_bp-truth))<1e-10);
assert(abs(Bp(ib)-1)<.004);
checkQ=[truth;truth+[.002,0,0];truth+[0,.002,0];truth+[0,0,.01]];
[approx,~]=backproject(Ep,ax,ay,checkQ,p,'synthetic frequency check');
exact=direct_frequency(Ep,ax,ay,checkQ,p);
interpolation_error=norm(approx-exact)/norm(exact);assert(interpolation_error<.004);
clear Ep Zp Ip Vp Rt;
diagnostic_s=toc(diagclock);
fprintf('SYNTHETIC VERIFIED: coarse and BP at true [%.3f %.3f %.3f] m; interpolation error %.4g\n',truth,interpolation_error);

%% Actual measured coarse sections: only y averaging, then per-section x-z focusing
tick=tic;Zm=sliding_mean(reshape(D,p.nx,p.ny,p.nf),p);sum_s=toc(tick);
[Ic,ccost]=sections(Zm,Qxz,p);
C=permute(reshape(Ic,numel(p.x),numel(p.z),p.M),[1,3,2]);
fprintf('COARSE COMPLETE: %d x %d x %d, %.2f s including frontend\n',size(C),sum_s+ccost.total_s);

%% Independent raw-data Full BP on exactly the same voxel grid
[Ib,bcost]=backproject(D,ax,ay,Q,p,'measured Full BP');B=reshape(Ib,size(X));
[bp_peak,kb]=max(abs(B(:)));peak=Q(kb,:);[~,kc]=max(abs(C(:)));coarse_peak=Q(kc,:);
display_peak=max([abs(C(:));abs(B(:))]);
% Dense BP profiles make its sub-grid main lobes visible; coarse y retains 36 samples.
xd=(min(p.x):.0005:max(p.x))';yd=(min(p.y):.001:max(p.y))';zd=(.50:.001:.70)';
Qcut=[xd,repmat(peak(2),numel(xd),1),repmat(peak(3),numel(xd),1); ...
    repmat(peak(1),numel(yd),1),yd,repmat(peak(3),numel(yd),1); ...
    repmat(peak(1),numel(zd),1),repmat(peak(2),numel(zd),1),zd];
cutclock=tic;[Bcut,~]=backproject(D,ax,ay,Qcut,p,'dense reference cuts');
idx_x=1:numel(xd);idx_y=numel(xd)+(1:numel(yd));idx_z=numel(xd)+numel(yd)+(1:numel(zd));
[~,mx]=min(abs(p.x-peak(1)));[~,my]=min(abs(p.y-peak(2)));[~,mz]=min(abs(p.z-peak(3)));
cut_s=toc(cutclock);

%% Dense x-y comparison at a fixed layer chosen by BP plane-integrated energy
% This extra view is diagnostic: x and y are 2 mm for BP, but coarse y still
% contains only the 36 physically acquired sliding-window output positions.
plane_energy=squeeze(sum(sum(abs(B).^2,1),2));[~,izplane]=max(plane_energy);
zplane=p.z(izplane);xp=min(p.x):.002:max(p.x);yp=min(p.y):.002:max(p.y);
[XP,YP]=ndgrid(xp,yp);Qplane=[XP(:),YP(:),repmat(zplane,numel(XP),1)];
planeclock=tic;[Bplane,plane_bcost]=backproject(D,ax,ay,Qplane,p,'dense x-y reference plane');
Bplane=reshape(Bplane,size(XP));
[Cplane,plane_ccost]=sections(Zm,[xp(:),repmat(zplane,numel(xp),1)],p);
plane_s=toc(planeclock);plane_scale=max([abs(Cplane(:));abs(Bplane(:))]);
fprintf('DENSE PLANE: z=%.3f m selected by BP energy; BP %d x %d, coarse %d x %d, %.2f s\n', ...
    zplane,size(Bplane),size(Cplane),plane_s);

%% Payload and operation counts keep acquisition, image grid, and diagnostics separate
V=numel(C);raw_count=numel(D);coarse_count=numel(Zm);
costs=struct('raw_complex_samples',raw_count,'output_complex_samples',coarse_count, ...
    'payload_fraction',coarse_count/raw_count,'raw_complex_single_bytes',raw_count*8, ...
    'output_complex_single_bytes',coarse_count*8,'common_voxels',V, ...
    'raw_retained_y_rows',p.ny,'original_y_rows',p.ny_original,'excluded_y_rows',p.ny_original-p.ny, ...
    'coarse_image_complex_values',V,'full_bp_image_complex_values',V, ...
    'frontend_complex_additions_and_subtractions',(p.ny-1+p.M)*p.nx*p.nf, ...
    'frontend_complex_scalings',p.M*p.nx*p.nf, ...
    'coarse_range_ffts',p.nx*p.M,'bp_range_ffts',p.nx*p.ny,'fft_length',p.nfft, ...
    'coarse_ray_voxel_evaluations',V*p.nx,'bp_ray_voxel_evaluations',V*p.nx*p.ny, ...
    'coarse_unique_geometry_evaluations',size(Qxz,1)*p.nx, ...
    'frontend_s',sum_s,'coarse_fft_s',ccost.fft_s,'coarse_geometry_apply_s',ccost.apply_s, ...
    'coarse_total_s',sum_s+ccost.total_s,'bp_fft_s',bcost.fft_s,'bp_geometry_apply_s',bcost.apply_s, ...
    'bp_total_s',bcost.total_s,'load_s',load_s,'synthetic_diagnostic_s',diagnostic_s,'dense_cuts_s',cut_s, ...
    'dense_plane_diagnostic_s',plane_s,'dense_plane_bp_s',plane_bcost.total_s, ...
    'dense_plane_coarse_s',plane_ccost.total_s,'dense_bp_plane_pixels',numel(Bplane), ...
    'dense_coarse_plane_pixels',numel(Cplane));
quality=struct('coarse_peak_xyz_m',coarse_peak,'bp_grid_peak_xyz_m',peak, ...
    'coarse_peak_over_bp_grid_peak',max(abs(C(:)))/bp_peak,'shared_display_peak',display_peak, ...
    'same_grid_magnitude_relative_difference',norm(abs(C(:))-abs(B(:)))/norm(abs(B(:))), ...
    'synthetic_true_xyz_m',truth,'synthetic_coarse_peak_xyz_m',recovered_coarse, ...
    'synthetic_bp_peak_xyz_m',recovered_bp,'synthetic_range_interpolation_relative_error',interpolation_error, ...
    'dense_plane_z_m',zplane,'dense_plane_step_xy_m',.002,'dense_plane_coarse_y_step_m',p.step*p.dy, ...
    'dense_plane_coarse_peak_over_bp_peak',max(abs(Cplane(:)))/max(abs(Bplane(:))), ...
    'interpretation','Measured magnitude differences are not ground-truth errors. Coarse and BP have different along-y resolution and phase responses.');
writetable(struct2table(costs),fullfile(out,'costs.csv'));
writetable(struct2table(rmfield(quality,'interpretation')),fullfile(out,'quality.csv'));
writetable(table(p.y(:),abs(squeeze(C(mx,:,mz))).',abs(squeeze(B(mx,:,mz))).', ...
    'VariableNames',{'y_m','coarse_amplitude','bp_same_grid_amplitude'}),fullfile(out,'y_profile.csv'));

%% Shared-scale orthogonal projections and selected actual y sections
f=figure('Position',[100,100,1250,730]);tiledlayout(2,3,'TileSpacing','compact','Padding','compact');
for method=1:2
    if method==1,T=C;name='Coarse: 36 sections';else,T=B;name='Full BP: 196 raw rows';end
    nexttile;map(p.x,p.y,max(abs(T),[],3).',display_peak);xlabel('x (m)');ylabel('y (m)');title([name,': max over z']);
    nexttile;map(p.x,p.z,squeeze(max(abs(T),[],2)).',display_peak);xlabel('x (m)');ylabel('z (m)');title('Max over y');
    nexttile;map(p.y,p.z,squeeze(max(abs(T),[],1)).',display_peak);xlabel('y (m)');ylabel('z (m)');title('Max over x');
end
save_plot(f,out,'measured_projections');
f=figure('Position',[100,100,1150,420]);tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
for method=1:2
    nexttile;if method==1,T=C;name='Coarse volume';else,T=B;name='Raw Full BP volume';end
    pick=find(abs(T)>=display_peak*10^(-24/20));
    if numel(pick)>12000,pick=pick(round(linspace(1,numel(pick),12000)));end
    scatter3(X(pick),Y(pick),Z(pick),9,20*log10(abs(T(pick))/display_peak),'filled');
    caxis([-24,0]);cb=colorbar;cb.Label.String='dB / shared volume maximum';view(35,24);grid on;
    xlim([min(p.x),max(p.x)]);ylim([min(p.y),max(p.y)]);zlim([min(p.z),max(p.z)]);
    xlabel('x (m)');ylabel('y (m)');zlabel('z (m)');title([name,': common -24 dB threshold']);
end
save_plot(f,out,'measured_volumes');
f=figure('Position',[100,100,1300,380]);tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile;plot(p.x,abs(C(:,my,mz))/bp_peak,'o-',xd,abs(Bcut(idx_x))/bp_peak,'k');xlabel('x (m)');title('x cut at BP grid peak');
nexttile;plot(p.y,abs(squeeze(C(mx,:,mz)))/bp_peak,'o-',yd,abs(Bcut(idx_y))/bp_peak,'k');xlabel('y (m)');title('Actual coarse samples and dense BP');
nexttile;plot(p.z,abs(squeeze(C(mx,my,:)))/bp_peak,'o-',zd,abs(Bcut(idx_z))/bp_peak,'k');xlabel('z (m)');title('z cut at BP grid peak');
for j=1:3,nexttile(j);grid on;ylabel('Amplitude / BP grid peak');legend('Coarse grid','Dense raw BP');end
save_plot(f,out,'measured_cuts');
f=figure('Position',[100,100,1100,370]);tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile;bar([raw_count,coarse_count]/1e6);xticklabels({'Raw','Window outputs'});ylabel('Million complex samples');title('Frequency-domain payload');grid on;
nexttile;bar([costs.bp_ray_voxel_evaluations,costs.coarse_ray_voxel_evaluations]/1e6);set(gca,'YScale','log');xticklabels({'Full BP','Coarse'});ylabel('Million ray-voxel evaluations');title('Same output grid');grid on;
nexttile;bar([costs.bp_total_s,costs.coarse_total_s]);xticklabels({'Full BP','Coarse + sums'});ylabel('Seconds');title('One-run measured compute time');grid on;
save_plot(f,out,'measured_costs');
f=figure('Position',[100,100,1130,480]);tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
nexttile;map(xp,p.y,abs(Cplane).',plane_scale);axis image;
xlabel('x (m)');ylabel('y (m)');title(sprintf('Coarse: x 2 mm, y 10 mm; z=%.2f m',zplane));
nexttile;map(xp,yp,abs(Bplane).',plane_scale);axis image;
xlabel('x (m)');ylabel('y (m)');title(sprintf('Raw Full BP: x/y 2 mm; z=%.2f m',zplane));
save_plot(f,out,'measured_dense_plane');

%% Retain full complex volumes externally; record exact source and actual environment
cache=fullfile(big,'complex_results.mat');save(cache,'p','metadata','C','B','D','Zm','Bcut', ...
    'xd','yd','zd','Bplane','Cplane','xp','yp','zplane','quality','costs','-v7.3');
metrics=struct('source_sha256',hash,'matlab_release',version('-release'),'platform',computer, ...
    'raw_file',raw,'raw_sha256','53ddd14c11ab7303a64f00d95c0eff02eccc22129bf68f296dd9a557423ae138', ...
    'settings',p,'prediction',pred,'quality',quality,'costs',costs,'complex_cache',cache,'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('PUBLIC_COARSE3D_COMPLETE in %.3f s; payload %.6f, BP %.2f s, coarse %.2f s\n', ...
    metrics.total_seconds,costs.payload_fraction,costs.bp_total_s,costs.coarse_total_s);diary off;

function Z=sliding_mean(E,p)
    prefix=cat(2,complex(zeros(p.nx,1,p.nf,'like',E)),cumsum(E,2));
    Z=(prefix(:,p.starts+p.n,:)-prefix(:,p.starts,:))/p.n;
end
function P=range_profiles(E,p)
    spec=complex(zeros(p.nfft,size(E,1)));
    spec(mod(p.qf,p.nfft)+1,:)=double(E.').*p.wf;
    P=fftshift(fft(spec,[],1),1)/sum(p.wf);
end
function [I,cost]=sections(Z,Q,p)
    tick=tic;I=complex(zeros(size(Q,1),p.M));fft_s=0;apply_s=0;
    for first=1:p.raybatch:p.nx
        ids=first:min(first+p.raybatch-1,p.nx);nr=numel(ids);tt=tic;
        E=reshape(Z(ids,:,:),nr*p.M,p.nf);P=reshape(range_profiles(E,p),p.nfft,nr,p.M);fft_s=fft_s+toc(tt);tt=tic;
        R=sqrt((Q(:,1)-p.ax(ids)).^2+Q(:,2).^2);
        ind=(R-p.rfirst)/p.dr+1;lo=floor(ind);w=ind-lo;
        assert(all(lo(:)>=1 & lo(:)<p.nfft));ix=lo+(0:nr-1)*p.nfft;
        carrier=exp(-1i*4*pi*p.fc*R/p.c);
        for m=1:p.M
            v=P(:,:,m);v=v(ix).*(1-w)+v(ix+1).*w;
            I(:,m)=I(:,m)+sum(v.*carrier,2)/p.nx;
        end
        apply_s=apply_s+toc(tt);
    end
    cost=struct('fft_s',fft_s,'apply_s',apply_s,'total_s',toc(tick));
end
function [I,cost]=backproject(E,ax,ay,Q,p,label)
    tick=tic;I=complex(zeros(size(Q,1),1));fft_s=0;apply_s=0;nrays=size(E,1);
    for first=1:p.raybatch:nrays
        ids=first:min(first+p.raybatch-1,nrays);nr=numel(ids);tt=tic;
        P=range_profiles(E(ids,:),p);fft_s=fft_s+toc(tt);tt=tic;
        for st=1:p.voxelbatch:size(Q,1)
            rows=st:min(st+p.voxelbatch-1,size(Q,1));q=Q(rows,:);
            R=sqrt((q(:,1)-ax(ids).').^2+(q(:,2)-ay(ids).').^2+q(:,3).^2);
            ind=(R-p.rfirst)/p.dr+1;lo=floor(ind);w=ind-lo;
            assert(all(lo(:)>=1 & lo(:)<p.nfft));ix=lo+(0:nr-1)*p.nfft;
            v=P(ix).*(1-w)+P(ix+1).*w;
            I(rows)=I(rows)+sum(v.*exp(-1i*4*pi*p.fc*R/p.c),2)/nrays;
        end
        apply_s=apply_s+toc(tt);
        if mod(first-1,p.raybatch*100)==0,fprintf('%s %.1f%%, %.1f s\n',label,100*(first+nr-1)/nrays,toc(tick));end
    end
    cost=struct('fft_s',fft_s,'apply_s',apply_s,'total_s',toc(tick));
end
function I=direct_frequency(E,ax,ay,Q,p)
    I=complex(zeros(size(Q,1),1));
    for j=1:size(Q,1)
        for first=1:512:size(E,1)
            ids=first:min(first+511,size(E,1));
            R=sqrt((Q(j,1)-ax(ids)).^2+(Q(j,2)-ay(ids)).^2+Q(j,3)^2);
            K=exp(-1i*(4*pi/p.c)*R*p.f).*p.wf.';
            I(j)=I(j)+sum(sum(double(E(ids,:)).*K))/(size(E,1)*sum(p.wf));
        end
    end
end
function map(x,y,V,scale)
    imagesc(x,y,20*log10(max(V/scale,1e-5)));axis xy;caxis([-35,0]);cb=colorbar;cb.Label.String='dB / shared volume maximum';
end
function save_plot(f,out,name)
    exportgraphics(f,fullfile(out,[name,'.png']),'Resolution',160);
    exportgraphics(f,fullfile(out,[name,'.pdf']),'ContentType','vector');close(f);
end
function h=sha256file(path)
    md=java.security.MessageDigest.getInstance('SHA-256');fid=fopen(path,'rb');assert(fid>=0);
    while ~feof(fid),md.update(fread(fid,1048576,'*uint8'));end
    fclose(fid);h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
