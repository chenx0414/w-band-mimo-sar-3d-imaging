%% Public coherent FMCW data -> physical three-dimensional reflectivity volume
% First-party 3DRIED source and preprocessing are documented in docs/public-data-source.md.
% Coordinates: x/y scan plane; z is distance normal to the aperture. No image is loaded as echo.
clear; clc; close all;
root = fileparts(fileparts(mfilename('fullpath')));
out = fullfile(root,'output','public-data'); if ~exist(out,'dir'), mkdir(out); end
external = '/Volumes/wangsr/w-band-sar-study';
assert(exist('/Volumes/wangsr','dir')==7,'Mount the external data volume first.');
dataDir = fullfile(external,'datasets','3dried','multiple_targets_6');
rawPath = fullfile(dataDir,'output_rawdata.mat');
volumeDir = fullfile(external,'results','public-data'); if ~exist(volumeDir,'dir'), mkdir(volumeDir); end
logPath = fullfile(out,'run.log'); if exist(logPath,'file'), delete(logPath); end
diary(logPath); diary on;
fprintf('执行：MATLAB R%s · macOS · src/public_sar_3d.m\n',version('-release'));
fprintf('Run date: %s\n',datestr(now,31));
sourceHash = sha256file([mfilename('fullpath'),'.m']);
fprintf('Source SHA256: %s\n',sourceHash);
assert(exist(rawPath,'file')==2,'Download first: python3 tools/fetch_public_sar.py');
started=tic;

%% Decode raw IQ and the acquisition metadata, one receiver, author motion correction
fprintf('Loading raw complex ADC measurements...\n');
a=load(rawPath); metadata=a.adcRawData.rfParams;
nx=407; ny=200; nf=256; dx=0.001; dy=0.002;
rawFrames=numel(a.adcRawData.data);
assert(isequal(size(a.adcRawData.data{1}),[1,4,nf]),'Unexpected ADC dimensions');
assert(~isreal(a.adcRawData.data{1}),'Raw data must preserve complex phase');
fstart=metadata.startFreq*1e9; slope=metadata.freqSlope*1e12; fs=metadata.sampleRate*1e6;
freq=fstart+slope*(0:nf-1)/fs;
echo=complex(zeros(nx,ny,nf,'single'));
for iy=1:ny
    frame=(iy-1)*nx+floor(iy/ny*43)+(1:nx);
    for ix=1:nx, echo(ix,iy,:)=a.adcRawData.data{frame(ix)}(1,1,:); end
    if mod(iy,2)==0, echo(:,iy,:)=flip(echo(:,iy,:),1); end
end
clear a;
fprintf('Read %d frames, used %d IQ aperture records; cube %d x %d x %d.\n',rawFrames,nx*ny,nx,ny,nf);
fprintf('RF: %.6f GHz start, %.9f MHz/us slope, %.3f Msps, %.6f GHz sampled bandwidth.\n',fstart/1e9,slope/1e12,fs/1e6,slope*nf/fs/1e9);

%% Stolt reconstruction: transverse FFT, uniform kz, depth FFT, transverse IFFT
% Positive measured beat-frequency convention exp(+i 4*pi*f*R/c).
% The same operator is used for measured echo and an independently generated spherical point.
cfg=struct('dx',dx,'dy',dy,'fft_xy',[512,256],'stolt_n',512,'fft_z',1024, ...
    'cone_deg',45,'z_limits',[0.35,1.30],'c',299792458);
[volume,x,y,z,operator]=reconstruct3d(echo,freq,cfg);
rawRms=sqrt(mean(abs(echo(:)).^2));
[~,rmaIndex]=max(abs(volume(:))); [rmaX,rmaY,~]=ind2sub(size(volume),rmaIndex);
bpCut=direct_depth_cut(echo,freq,cfg,x(rmaX),y(rmaY),z);
[~,bpIz]=max(abs(bpCut));
rmaCut=squeeze(abs(volume(rmaX,rmaY,:))); [~,rmaIz]=max(rmaCut);
bpError=abs(z(bpIz)-z(rmaIz));
assert(bpError<=0.02,'Direct spherical BP and RMA depth differ by over 20 mm');
fprintf('Independent measured depth check: BP %.6f m, RMA %.6f m, difference %.3f mm.\n',z(bpIz),z(rmaIz),1000*bpError);

%% Compression on measured IQ, with the same reconstruction and common amplitude scale
% Geometry-only references are fixed before examining the reconstruction.
% Blocks run along x; all y and frequencies are retained. The short last block is
% represented exactly, so no edge samples or acquisition records are discarded.
compression=measured_compression(echo,freq,cfg,volume,x,y,z,out,volumeDir,operator.seconds);
clear echo;

%% Independent spherical-wave point checks position, sign, and metric depth scale
truth=[0.024,-0.034,0.577];
[ax,ay]=ndgrid(((0:nx-1)-floor(nx/2))*dx,((0:ny-1)-floor(ny/2))*dy);
R=sqrt((ax-truth(1)).^2+(ay-truth(2)).^2+truth(3)^2);
point=complex(zeros(nx,ny,nf,'single'));
for k=1:nf, point(:,:,k)=single(exp(1i*4*pi*freq(k)*R/cfg.c)./R.^2); end
cfgPoint=cfg; cfgPoint.z_limits=[truth(3)-0.06,truth(3)+0.06];
[pointVolume,px,py,pz]=reconstruct3d(point,freq,cfgPoint);
clear point;
[~,peakIndex]=max(abs(pointVolume(:))); [pi,pj,pk]=ind2sub(size(pointVolume),peakIndex);
recovered=[px(pi),py(pj),pz(pk)]; errorMm=(recovered-truth)*1000;
assert(all(abs(errorMm)<=[2,3,5]),'Synthetic point localization failed: phase sign/axes/scale');
fprintf('Point true xyz [m]: %.4f %.4f %.4f; recovered %.4f %.4f %.4f; error [mm]: %.3f %.3f %.3f.\n',truth,recovered,errorMm);
pointDepth=squeeze(abs(pointVolume(pi,pj,:))); pointDepth=pointDepth/max(pointDepth);
clear pointVolume;

%% Quantitative measured-volume summary, full volume remains on external drive
power=abs(volume).^2; depthEnergy=squeeze(sum(power,[1,2]));
[~,izPeak]=max(depthEnergy); [~,globalPeak]=max(power(:));
[ixPeak,iyPeak,izGlobal]=ind2sub(size(power),globalPeak);
peakXYZ=[x(ixPeak),y(iyPeak),z(izGlobal)];
volumePath=fullfile(volumeDir,'multiple_targets_6_volume.mat');
save(volumePath,'volume','x','y','z','metadata','operator','cfg','truth','recovered','-v7.3');
fprintf('Measured volume %d x %d x %d, voxel [mm] %.3f %.3f %.3f; strongest xyz [m] %.4f %.4f %.4f.\n',size(volume),1000*diff(x(1:2)),1000*diff(y(1:2)),1000*diff(z(1:2)),peakXYZ);
fprintf('Maximum plane energy at z=%.4f m; volume saved: %s\n',z(izPeak),volumePath);

%% Reproducible publication figures: physical axes, common dB scale, no remapped depth
set(groot,'defaultFigureColor','w','defaultAxesFontName','Arial','defaultAxesFontSize',8, ...
    'defaultAxesLineWidth',0.8,'defaultLineLineWidth',1.3);
% Keep the complete reconstructed depth interval in the orthogonal views.
fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,21]);
tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
peak=max(abs(volume(:))); db=@(v)20*log10(max(double(v)/double(peak),1e-5));
nexttile; imagesc(x*1000,y*1000,db(max(abs(volume),[],3).')); axis image xy; caxis([-35,0]);
xlabel('x (mm)'); ylabel('y (mm)'); title('a  Maximum over depth'); colorbar;
nexttile; imagesc(x*1000,z*1000,db(squeeze(max(abs(volume),[],2)).')); axis xy; caxis([-35,0]);
xlabel('x (mm)'); ylabel('Depth z (mm)'); title('b  x-z projection'); colorbar;
nexttile; imagesc(y*1000,z*1000,db(squeeze(max(abs(volume),[],1)).')); axis xy; caxis([-35,0]);
xlabel('y (mm)'); ylabel('z (mm)'); title('c  y-z projection'); colorbar;
nexttile; imagesc(x*1000,y*1000,db(abs(volume(:,:,izPeak)).')); axis image xy; caxis([-35,0]);
xlabel('x (mm)'); ylabel('y (mm)'); title(sprintf('d  Focused section z = %.1f mm',z(izPeak)*1000)); colorbar;
nexttile;
plot(z*1000,10*log10(max(double(depthEnergy)/double(max(depthEnergy)),1e-8)),'Color',[0.05,0.30,0.50]);
xlabel('z (mm)'); ylabel('Integrated power (dB)'); title('e  Integrated depth response'); grid on; ylim([-50,2]);
nexttile; plot(pz*1000,20*log10(max(pointDepth,1e-5)),'Color',[0.05,0.30,0.50]);
xline(truth(3)*1000,'--','Known depth','LabelVerticalAlignment','bottom'); grid on; ylim([-50,2]);
xlabel('z (mm)'); ylabel('Normalized amplitude (dB)'); title(sprintf('f  Point check: %.2f mm error',errorMm(3)));
colormap(fig,parula(256));

exportgraphics(fig,fullfile(out,'fig01_public_volume.png'),'Resolution',300);
exportgraphics(fig,fullfile(out,'fig01_public_volume.pdf'),'ContentType','vector'); close(fig);

% A depth-colored 3-D point cloud is sampled from the actual volume, never a lifted 2-D image.
fig=figure('Visible','off','Units','centimeters','Position',[1,1,15,14]);
threshold=-15; sel=find(db(abs(volume))>=threshold);
if numel(sel)>35000, sel=sel(round(linspace(1,numel(sel),35000))); end
[ii,jj,kk]=ind2sub(size(volume),sel);
scatter3(x(ii)*1000,y(jj)*1000,z(kk)*1000,5,z(kk)*1000,'filled','MarkerFaceAlpha',0.65);
axis equal; grid on; view(32,24); set(gca,'ZDir','reverse');
xlabel('x (mm)'); ylabel('y (mm)'); zlabel('z: distance from aperture (mm)');
colormap(parula(256)); cb=colorbar; ylabel(cb,'Depth z (mm)');
title(sprintf('Raw-data 3-D reflectivity | voxels >= %d dB',threshold));
exportgraphics(fig,fullfile(out,'fig02_public_3d.png'),'Resolution',300);
exportgraphics(fig,fullfile(out,'fig02_public_3d.pdf'),'ContentType','vector'); close(fig);

%% Acquisition target-range region, displayed alongside the complete volume
roiRange=[0.50,0.70]; roiIndex=find(z>=roiRange(1)&z<=roiRange(2));
roi=volume(:,:,roiIndex); roiDepth=z(roiIndex);
fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,10]);
tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
nexttile; imagesc(x*1000,y*1000,db(max(abs(roi),[],3).')); axis image xy;
caxis([-35,0]); colormap(gca,parula(256)); cb=colorbar; ylabel(cb,'dB / full-volume peak');
xlabel('x (mm)'); ylabel('y (mm)'); title('a  Depth interval: 500-700 mm');
nexttile; sel=find(db(abs(roi))>=-18);
if numel(sel)>18000, sel=sel(round(linspace(1,numel(sel),18000))); end
[ii,jj,kk]=ind2sub(size(roi),sel);
scatter3(x(ii)*1000,y(jj)*1000,roiDepth(kk)*1000,4,roiDepth(kk)*1000,'filled');
axis equal; grid on; view(35,25); set(gca,'ZDir','reverse');
xlabel('x (mm)'); ylabel('y (mm)'); zlabel('Depth z (mm)');
caxis(roiRange*1000); colormap(gca,parula(256)); cb=colorbar; ylabel(cb,'Depth (mm)');
title('b  Same region: voxels above -18 dB');
exportgraphics(fig,fullfile(out,'fig03_public_target_roi.png'),'Resolution',300);
exportgraphics(fig,fullfile(out,'fig03_public_target_roi.pdf'),'ContentType','vector'); close(fig);

%% Provenance and quantitative evidence
m=struct;
m.source_sha256=sourceHash; m.run_date=datestr(now,31); m.matlab_version=version;
m.dataset='3DRIED Multiple_Targets (6)'; m.dataset_doi='10.3390/rs13173366';
m.data_url='https://drive.google.com/file/d/1qt5Y5xUGdbtxSxYyu7-eczoOSD9KuOQc/view';
m.data_path=rawPath; m.data_sha256=sha256file(rawPath); info=dir(rawPath);m.data_bytes=info.bytes;
m.raw_frames=rawFrames; m.raw_frame_size=[1,4,256]; m.source_cube_size=[nx,ny,nf];
m.selected_receiver=1; m.complex_iq=true; m.aperture_extent_m=[(nx-1)*dx,(ny-1)*dy];
m.display_target_range_m=roiRange;
m.first_sample_rf_assumption='77 GHz, consistent with author nominal 78.8 GHz center; ADC startTime unavailable';
m.range_calibration='No additional hardware range-bias or ADC start-time calibration supplied; nominal metadata coordinates';
m.sample_rate_hz=fs; m.start_frequency_hz=fstart; m.frequency_slope_hz_per_s=slope;
m.sampled_bandwidth_hz=slope*nf/fs; m.nominal_range_resolution_m=cfg.c/(2*m.sampled_bandwidth_hz);
m.raw_iq_rms=double(rawRms);m.reconstruction=operator;
m.compression=compression;
m.direct_bp_check=struct('xy_m',[x(rmaX),y(rmaY)],'rma_peak_z_m',z(rmaIz), ...
    'bp_peak_z_m',z(bpIz),'peak_difference_m',bpError,'passed',true);
m.volume_shape=size(volume);m.voxel_spacing_m=[diff(x(1:2)),diff(y(1:2)),diff(z(1:2))];
m.volume_bounds_m=[x(1),x(end);y(1),y(end);z(1),z(end)];
m.peak_xyz_m=peakXYZ; m.depth_energy_peak_m=z(izPeak);
m.synthetic_point=struct('truth_xyz_m',truth,'recovered_xyz_m',recovered,'error_mm',errorMm,'passed',true);
m.volume_path=volumePath; info=dir(volumePath);m.volume_bytes=info.bytes;
m.elapsed_seconds=toc(started);
fid=fopen(fullfile(out,'metrics.json'),'w'); fprintf(fid,'%s\n',jsonencode(m,'PrettyPrint',true)); fclose(fid);
fprintf('PUBLIC_3D_COMPLETE | %.1f s | data sha256 %s\n',m.elapsed_seconds,m.data_sha256);
diary off;

function cut=direct_depth_cut(E,f,cfg,x0,y0,z)
    % Independent spherical-path BP: no Stolt interpolation or transverse FFT.
    [nx,ny,nf]=size(E); nfft=2048;
    [ax,ay]=ndgrid(((0:nx-1)-floor(nx/2))*cfg.dx,((0:ny-1)-floor(ny/2))*cfg.dy);
    weight=edgewindow(nx,0.2)*edgewindow(ny,0.2).'; weight=double(weight(:));
    E=reshape(E,nx*ny,nf); wf=.5-.5*cos(2*pi*(0:nf-1)/(nf-1));
    dr=cfg.c/(2*nfft*(f(2)-f(1))); cut=zeros(numel(z),1);
    for first=1:512:nx*ny
        jj=first:min(first+511,nx*ny); nr=numel(jj);
        profile=fft(double(E(jj,:)).*wf,nfft,2).'/sum(wf);
        R=sqrt((x0-reshape(ax(jj),1,[])).^2+(y0-reshape(ay(jj),1,[])).^2+z(:).^2);
        index=R/dr+1; low=floor(index); frac=index-low;
        ix=low+(0:nr-1)*nfft;
        sample=profile(ix).*(1-frac)+profile(ix+1).*frac;
        cut=cut+sum(sample.*exp(-1i*4*pi*f(1)*R/cfg.c).*weight(jj).',2);
    end
    cut=cut/sum(weight);
end

function [vol,x,y,z,meta]=reconstruct3d(E,f,cfg)
    % RMA for positive-phase dechirped data. Every retained voxel sums all frequencies.
    t=tic; [nx,ny,nf]=size(E); nxp=cfg.fft_xy(1); nyp=cfg.fft_xy(2);
    k=4*pi*f/cfg.c;
    kx=2*pi*((0:nxp-1)-floor(nxp/2))/(nxp*cfg.dx);
    ky=2*pi*((0:nyp-1)-floor(nyp/2))/(nyp*cfg.dy);
    radius=min(k)*sind(cfg.cone_deg);
    qmin=sqrt(min(k)^2-radius^2); qmax=max(k);
    q=linspace(qmin,qmax,cfg.stolt_n); dq=q(2)-q(1);
    zall=(0:cfg.fft_z-1)*2*pi/(cfg.fft_z*dq);
    keep=find(zall>=cfg.z_limits(1)&zall<=cfg.z_limits(2)); z=zall(keep);
    x=((0:nxp-1)-floor(nxp/2))*cfg.dx; y=((0:nyp-1)-floor(nyp/2))*cfg.dy;
    A=complex(zeros(nxp,nyp,nf,'single'));
    ix=(1:nx)+floor(nxp/2)-floor(nx/2); iy=(1:ny)+floor(nyp/2)-floor(ny/2);
    % Raised-cosine edge taper preserves the central 80% of the aperture.
    wx=edgewindow(nx,0.2); wy=edgewindow(ny,0.2); wf=single(0.5-0.5*cos(2*pi*(0:nf-1)/(nf-1)));
    for it=1:nf
        plane=complex(zeros(nxp,nyp,'single'));
        plane(ix,iy)=E(:,:,it).*(wx*wy.')*wf(it);
        A(:,:,it)=fftshift(fft2(ifftshift(plane)));
    end
    clear E;
    V=complex(zeros(nxp,nyp,numel(keep),'single'));
    for jy=1:nyp
        S=complex(zeros(nxp,cfg.stolt_n,'single'));
        for jx=1:nxp
            kt2=kx(jx)^2+ky(jy)^2;
            if kt2<=radius^2
                kz=sqrt(k.^2-kt2);
                S(jx,:)=interp1(kz,reshape(A(jx,jy,:),1,nf),q,'linear',0);
            end
        end
        Z=fft(S,cfg.fft_z,2);
        % Restore the physical phase removed by the FFT's zero-based kz index.
        V(:,jy,:)=reshape(Z(:,keep).*single(exp(-1i*qmin*z)),nxp,1,[]);
    end
    clear A;
    vol=complex(zeros(size(V),'single'));
    for iz=1:numel(keep), vol(:,:,iz)=fftshift(ifft2(ifftshift(V(:,:,iz)))); end
    meta=struct('method','3D range migration with Stolt interpolation','phase_sign','exp(+i 4 pi f R / c)', ...
        'frequency_samples',nf,'fft_xy',cfg.fft_xy,'stolt_samples',cfg.stolt_n,'depth_fft',cfg.fft_z, ...
        'depth_carrier_restored',true,'spectral_cone_deg',cfg.cone_deg,'range_window','Hann','aperture_taper_fraction',0.2, ...
        'kz_interval_rad_per_m',[qmin,qmax],'seconds',toc(t));
    fprintf('RMA: %d x %d x %d volume, %.2f seconds.\n',size(vol),meta.seconds);
end
function w=edgewindow(n,alpha)
    u=(0:n-1)'/(n-1); w=ones(n,1,'single');
    l=u<alpha/2; r=u>1-alpha/2;
    w(l)=single(0.5*(1-cos(2*pi*u(l)/alpha)));
    w(r)=single(0.5*(1-cos(2*pi*(1-u(r))/alpha)));
end
function h=sha256file(path)
    md=java.security.MessageDigest.getInstance('SHA-256');
    fid=fopen(path,'rb'); assert(fid>=0,'Cannot read hash source'); done=onCleanup(@()fclose(fid));
    while ~feof(fid), b=fread(fid,1048576,'*uint8'); md.update(b); end
    h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end


function report=measured_compression(E,f,cfg,full,x,y,z,out,volumeDir,fullRmaSeconds)
    [nx,ny,nf]=size(E); n=16;
    methods={'Full','Raw','Ref-K1','Ref-K4','Bank-K4'};
    ranks=[16,1,1,4,4];
    % All reference coordinates are design inputs; no measured peak is used.
    reference=[0,0,.60]; bank=[-.15,0,.60;-.05,0,.60;.05,0,.60;.15,0,.60];
    ax=((0:nx-1)-floor(nx/2))*cfg.dx; ay=((0:ny-1)-floor(ny/2))*cfg.dy;
    roi=find(z>=.50&z<=.70);
    en=sum(abs(double(E(:))).^2); fn=norm(double(full(:)));
    fullroi=full(:,:,roi); frn=norm(double(fullroi(:)));
    [~,ip]=max(abs(full(:))); [ix,iy,iz]=ind2sub(size(full),ip);
    cuts=zeros(numel(z),numel(methods)); cuts(:,1)=abs(squeeze(full(ix,iy,:)));
    projections=zeros(numel(x),numel(y),numel(methods),'single');
    projections(:,:,1)=max(abs(full(:,:,roi)),[],3);
    thresholds=[-12,-15,-18]; thresholdCount=zeros(numel(methods),numel(thresholds));
    peak=double(max(abs(full(:))));
    rows=cell(1,numel(methods));
    rows{1}=struct('method','Full','block_length',1,'rank',1,'coefficient_fraction',1, ...
        'measurement_energy_fraction',1,'full_volume_complex_nrmse',0,'roi_complex_nrmse',0, ...
        'projection_seconds',0,'rma_seconds',fullRmaSeconds,'peak_z_m',z(iz),'peak_shift_mm',0, ...
        'peak_displacement_mm',0,'coefficient_path','');
    for q=1:numel(thresholds), thresholdCount(1,q)=nnz(abs(full)>=peak*10^(thresholds(q)/20)); end
    for m=2:numel(methods)
        K=ranks(m); tic;
        restored=complex(zeros(size(E),'single'));
        nfull=floor(nx/n); tail=nx-nfull*n;
        coefficients=complex(zeros(nfull*K+tail,ny,nf,'single'));
        uv=linspace(-1,1,n).'; [P,~]=qr(uv.^(0:K-1),0);
        coeffStart=1;
        for first=1:n:nx
            ids=first:min(first+n-1,nx); nb=numel(ids);
            if nb<n
                restored(ids,:,:)=E(ids,:,:);
                coefficients(coeffStart:coeffStart+nb-1,:,:)=E(ids,:,:);
                coeffStart=coeffStart+nb; continue
            end
            if m==2
                B=reshape(E(ids,:,:),n,[]); Z=P'*double(B);
                restored(ids,:,:)=reshape(single(P*Z),n,ny,nf);
                coefficients(coeffStart:coeffStart+K-1,:,:)=reshape(single(Z),K,ny,nf);
            elseif m<=4
                RR=sqrt((ax(ids).'-reference(1)).^2+(ay-reference(2)).^2+reference(3)^2);
                for jf=1:nf
                    ph=exp(1i*4*pi*f(jf)/cfg.c*RR);
                    B=double(E(ids,:,jf)); Z=P'*(conj(ph).*B);
                    restored(ids,:,jf)=single(ph.*(P*Z));
                    coefficients(coeffStart:coeffStart+K-1,:,jf)=single(Z);
                end
            else
                % Q spans all four reference responses. QR removes overlap;
                % storing four independent streams without QR would double-count information.
                for jy=1:ny
                    RR=sqrt((ax(ids).'-bank(:,1).').^2+(ay(jy)-bank(:,2).').^2+bank(:,3).'.^2);
                    for jf=1:nf
                        H=exp(1i*4*pi*f(jf)/cfg.c*RR); [Q,~]=qr(H,0);
                        Z=Q'*double(E(ids,jy,jf));
                        restored(ids,jy,jf)=single(Q*Z);
                        coefficients(coeffStart:coeffStart+K-1,jy,jf)=single(Z);
                    end
                end
            end
            coeffStart=coeffStart+K;
        end
        projectionSeconds=toc;
        fraction=numel(coefficients)/numel(E);
        energy=sum(abs(double(coefficients(:))).^2)/en;
        assert(energy<=1+2e-6,'Compression must be a contraction');
        path=fullfile(volumeDir,['compressed_',methods{m},'.mat']);
        save(path,'coefficients','reference','bank','n','K','ax','ay','f','-v7.3');
        clear coefficients;
        [V,~,~,~,op]=reconstruct3d(restored,f,cfg); clear restored;
        nr=norm(double(V(:))-double(full(:)))/fn;
        vr=V(:,:,roi); nroi=norm(double(vr(:))-double(fullroi(:)))/frn;
        [~,idx]=max(abs(V(:))); [jx,jy,jz]=ind2sub(size(V),idx);
        cuts(:,m)=abs(squeeze(V(ix,iy,:)));
        projections(:,:,m)=max(abs(vr),[],3);
        for q=1:numel(thresholds), thresholdCount(m,q)=nnz(abs(V)>=peak*10^(thresholds(q)/20)); end
        rows{m}=struct('method',methods{m},'block_length',n,'rank',K, ...
            'coefficient_fraction',fraction,'measurement_energy_fraction',energy, ...
            'full_volume_complex_nrmse',nr,'roi_complex_nrmse',nroi, ...
            'projection_seconds',projectionSeconds,'rma_seconds',op.seconds, ...
            'peak_z_m',z(jz),'peak_shift_mm',1000*(z(jz)-z(iz)), ...
            'peak_displacement_mm',1000*norm([x(jx)-x(ix),y(jy)-y(iy),z(jz)-z(iz)]), ...
            'coefficient_path',path);
        fprintf('PUBLIC_COMPRESS %s fraction %.5f energy %.5f full-error %.6g roi-error %.6g projection %.2fs RMA %.2fs\n', ...
            methods{m},fraction,energy,nr,nroi,projectionSeconds,op.seconds);
        clear V vr;
    end
    T=struct2table([rows{:}]); writetable(T,fullfile(out,'compression_metrics.csv'));
    writetable(array2table([z(:),cuts],'VariableNames',{'depth_m','Full','Raw','RefK1','RefK4','BankK4'}),fullfile(out,'compression_depth_cuts.csv'));
    fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,21]);
    tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
    for m=1:5
        nexttile; imagesc(x*1000,y*1000,20*log10(max(double(projections(:,:,m).')/peak,1e-6)));
        axis image xy; caxis([-35,0]); colorbar; xlabel('x (mm)'); ylabel('y (mm)');
        title(sprintf('%c  %s: 500-700 mm','a'+m-1,methods{m}),'Interpreter','none');
    end
    nexttile; semilogy(2:5,T.full_volume_complex_nrmse(2:5),'o-', ...
        2:5,T.roi_complex_nrmse(2:5),'s-'); grid on;
    xticks(2:5); xticklabels(methods(2:5)); xtickangle(25); ylabel('Complex image NRMSE');
    title('f  Error vs identical full-data RMA'); legend({'Full depth interval','500-700 mm ROI'},'Location','best');
    exportgraphics(fig,fullfile(out,'fig04_public_compression.png'),'Resolution',300);
    exportgraphics(fig,fullfile(out,'fig04_public_compression.pdf'),'ContentType','vector'); close(fig);
    colors=[.10,.24,.40;.56,.25,.58;.12,.57,.53;.32,.62,.82;.91,.61,.16];
    fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,12]);
    tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
    nexttile; hold on;
    for m=1:5, plot(z*1000,20*log10(max(cuts(:,m)/peak,1e-6)),'Color',colors(m,:)); end
    ylim([-50,1]); grid on; xlabel('z (mm)'); ylabel('Relative amplitude (dB)');
    title(sprintf('a  Depth cut: x=%.0f, y=%.0f mm',1000*x(ix),1000*y(iy)));
    legend(methods,'Location','southoutside','NumColumns',3,'Interpreter','none','FontSize',6);
    nexttile; hold on;
    for m=1:5, plot(thresholds,thresholdCount(m,:),'o-','Color',colors(m,:)); end
    set(gca,'YScale','log'); grid on; xlabel('Display threshold (dB)'); ylabel('Voxel count');
    title('b  Display-threshold sensitivity');
    nexttile; hold on; for m=1:5,plot(m,T.measurement_energy_fraction(m),'o','Color',colors(m,:));end; yline(.9,'--');
    ylim([0,1.03]); grid on; xticks(1:5); xticklabels(methods); xtickangle(25);
    ylabel('Energy fraction'); title('c  Measured energy retention');
    nexttile; hold on; for m=2:5,plot(T.coefficient_fraction(m),T.roi_complex_nrmse(m),'o','Color',colors(m,:));end
    for m=2:5,text(T.coefficient_fraction(m)+.01,T.roi_complex_nrmse(m),methods{m},'FontSize',7);end
    grid on; xlim([0,.5]); xlabel('Stored coefficient fraction'); ylabel('ROI complex NRMSE'); title('d  Storage-fidelity trade-off');
    exportgraphics(fig,fullfile(out,'fig05_public_compression_cuts.png'),'Resolution',300);
    exportgraphics(fig,fullfile(out,'fig05_public_compression_cuts.pdf'),'ContentType','vector'); close(fig);
    report=struct('rows',[rows{:}],'block_axis','x','block_length',n,'tail_samples_kept_exact',mod(nx,n), ...
        'fixed_reference_xyz_m',reference,'bank_reference_xyz_m',bank, ...
        'reference_selection','Geometry-only inputs fixed before examining measured image', ...
        'compression_model','Block orthonormal Q: coefficients Q^H E, lift Q coefficients, same RMA', ...
        'full_grid_lift',true,'claims_backend_acceleration',false, ...
        'timing_interpretation','Observational single-run wall times; not speedup benchmarks. Shared host may run parallel workloads; load and warm-up differ across runs.', ...
        'threshold_db',thresholds,'threshold_voxel_counts',thresholdCount, ...
        'threshold_reference','Common full-volume maximum; display only, all-voxel error is unthresholded', ...
        'cut_xy_m',[x(ix),y(iy)],'roi_depth_m',[.50,.70]);
end
