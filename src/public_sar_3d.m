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
