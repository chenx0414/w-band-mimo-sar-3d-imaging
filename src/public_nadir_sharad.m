%% SHARAD real near-nadir two-dimensional unfocused and full-BP comparison
% PDS EDR voltage, not a pre-focused radargram. See docs/public-nadir-sharad.md.
clear; close all; clc;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','public-nadir-sharad');
big='/Volumes/wangsr/w-band-sar-study/results/public-nadir-sharad';
dat='/Volumes/wangsr/w-band-sar-study/datasets/nadir-search/sharad';
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);diary on;
fprintf('SHARAD real near-nadir: unfocused and full BP\n');
fprintf('执行：MATLAB R%s · %s · src/public_nadir_sharad.m\n',version('-release'),computer);
fprintf('Single-channel 2D; received EDR already contains four-pulse onboard sums.\n');
hash=sha256([mfilename('fullpath'),'.m']);
fprintf('SOURCE_SHA256 %s\n',hash);
p=struct('c',299792458,'fc',20e6,'B',10e6,'fs',80e6/3,'PRI',1428e-6, ...
    'electronic_delay',11.98e-6,'oversample',4,'record_center',2276);
p.lambda=p.c/p.fc;
p.fmax=p.fc+p.B/2;p.lambda_min=p.c/p.fmax;

%% Read the primary binary products and check their ancillary fields
tick=tic;
stem='e_0168901_002_ss19_700_a';
raw=readbytes(fullfile(dat,[stem,'_s.dat']),3786);
aux=readbytes(fullfile(dat,[stem,'_a.dat']),267);
assert(size(raw,2)==4551 && size(aux,2)==4551);
mode=bitand(raw(23,:),15);pri=bitshift(raw(23,:),-4);
assert(all(mode==0) && all(pri==1) && all(raw(27,:)==51));
assert(all(be(aux,266,'int16')==0),'PDS flags corrupted records.');
assert(all(be(raw,1,'uint32')==be(aux,1,'uint32')));
assert(all(be(raw,5,'uint16')==be(aux,5,'uint16')));
phase_step=be(raw,175,'single');
P=[be(aux,50,'double');be(aux,58,'double');be(aux,66,'double')]*1000;
V=[be(aux,106,'double');be(aux,114,'double');be(aux,122,'double')]*1000;
alt=be(aux,74,'double')*1000;
rx=be(aux,250,'single');tx=be(aux,254,'single');
assert(all(abs(rx)<10) && all(tx>=-2.5 & tx<10),'Nearest-temperature chirp changed.');
W=be(raw,179,'single');t0=W/p.fs+p.PRI-p.electronic_delay;
sz=be(aux,154,'double');
f=fopen(fullfile(dat,'reference_chirp_p00tx_p00rx.dat'),'r','ieee-le');
C=fread(f,4096,'single=>double');fclose(f);C=complex(C(1:2048),C(2049:4096));
assert(numel(C)==2048 && all(isfinite(C)));
read_s=toc(tick);

%% Independent time-origin and carrier-sign check with the measured chirp
% The public SHARAD processor selects the negative physical-frequency branch.
% Its mixer is exp(-j*2*pi*(fs-fc)*t); the supplied reference is an up-chirp.
% Verify the resulting +fc*delay phase analytically, not by image sharpness.
tick=tic;
fbb=(-2048:2047)'*p.fs/4096;
G=zeros(4096,1);G(1025:3072)=C;
t=(0:4095)'/p.fs;
lags=[91,122,177]/p.fs;
origin=[16001,16012,16029]/p.fs+p.PRI-p.electronic_delay;
check=zeros(1,3);
for k=1:3
    g=ifft(ifftshift(G.*exp(-1i*2*pi*fbb*lags(k))))*2;
    x=2*real(g.*exp(-1i*2*pi*p.fc*(t-lags(k))));
    q=compress(x(1:3600),C,p);
    j=round(lags(k)/(2/p.fs/p.oversample))+1;
    check(k)=q(j)*exp(1i*2*pi*p.fc*origin(k))*exp(-1i*2*pi*p.fc*(origin(k)+lags(k)));
end
phase_check=max(abs(angle(check/check(1))));
amplitude_check=max(abs(abs(check/check(1))-1));
assert(phase_check<0.02 && amplitude_check<0.02,'Time-origin / phase check failed.');
check_s=toc(tick);
fprintf('Measured-chirp delay test: phase error %.3g rad, amplitude error %.3g.\n',phase_check,amplitude_check);

%% Distance compression and common absolute-delay coordinates
r0=alt(p.record_center);p.L=sqrt(r0*p.lambda_min);p.step=p.L/4;
ua=[0,cumsum(vecnorm(diff(P,1,2)))];ua=ua-ua(p.record_center);
% Include the first measured position just outside each ideal 3*Le endpoint.
p.record_first=find(ua<=-1.5*p.L,1,'last');
p.record_last=find(ua>=1.5*p.L,1,'first');
ids=p.record_first:p.record_last;N=numel(ids);
P=P(:,ids);V=V(:,ids);t0=t0(ids);alt=alt(ids);
U=double(reshape(typecast(reshape(raw(187:3786,ids),1,[]),'int8'),3600,N));
% Static decompression is C*2^(ceil(log2(4))-8+8)/4 = C.
u=ua(ids);
tick=tic;q=compress(U,C,p);range_s=toc(tick);
tick=tic;
dt=2/p.fs/p.oversample;
% Restore the receiver-window time origin; this is independent of any target.
q=q.*exp(1i*2*pi*p.fc*t0);
dr=p.c*dt/2;
ym=(-4:4)*p.step;
assert(u(1)<=ym(1)-p.L/2 && u(end)>=ym(end)+p.L/2);
% Set a deterministic range ROI from the noncoherent mean of the input only.
rg=(min(t0)*p.c/2:dr:(max(t0)+40e-6)*p.c/2)';
S=zeros(numel(rg),N);
for n=1:N,S(:,n)=interp1((0:size(q,1)-1)'*dt,q(:,n),2*rg/p.c-t0(n),'linear',0);end
ap=mean(abs(S).^2,2);[~,k0]=max(ap);rc=rg(k0);
keep=abs(rg-rc)<=900;rg=rg(keep);S=S(keep,:);Nr=numel(rg);M=numel(ym);
coordinate_s=toc(tick);
fprintf('Input %d records; aperture %.1f m; L %.1f m; step %.1f m; %d rows.\n',N,max(u)-min(u),p.L,p.step,M);
fprintf('Range ROI %.1f to %.1f m; range sample %.3f m; median solar zenith %.2f deg.\n',rg(1),rg(end),dr,median(sz(ids)));

%% Predict exact-trajectory residuals before imaging
Pc=interp1(u,P',ym,'linear')';Vc=interp1(u,V',ym,'linear')';
bc=downnormal(Pc,Vc);rad=-Pc./vecnorm(Pc);angle_deg=acosd(sum(bc.*rad,1));
centers=Pc+bc*rc;
phase_edge=zeros(1,M);phase_center_carrier=zeros(1,M);ideal_gain=zeros(1,M);counts=zeros(1,M);
for m=1:M
    win=abs(u-ym(m))<=p.L/2;counts(m)=sum(win);
    delta=vecnorm(P(:,win)-centers(:,m))-rc;
    phase_center_carrier(m)=max(abs(4*pi*delta/p.lambda));
    ideal_gain(m)=abs(mean(exp(1i*4*pi*delta/p.lambda)));
    for rr=[rg(1),rc,rg(end)]
        qt=Pc(:,m)+bc(:,m)*rr;
        dd=vecnorm(P(:,win)-qt)-rr;
        phase_edge(m)=max(phase_edge(m),max(abs(4*pi*p.fmax*dd/p.c)));
    end
end
assert(max(phase_edge)<pi/2,'Highest-frequency phase exceeds book threshold.');
pred=struct('reference_range_m',r0,'wavelength_m',p.lambda,'window_m',p.L, ...
 'shortest_wavelength_m',p.lambda_min,'highest_frequency_Hz',p.fmax, ...
 'coarse_nominal_resolution_m',p.lambda*r0/(2*p.L),'output_step_m',p.step, ...
 'bp_nominal_resolution_m',p.lambda*r0/(2*(max(u)-min(u))), ...
 'zero_doppler_from_radial_deg_min',min(angle_deg),'zero_doppler_from_radial_deg_max',max(angle_deg), ...
 'exact_window_phase_carrier_center_rad_max',max(phase_center_carrier), ...
 'exact_window_phase_highest_roi_rad_max',max(phase_edge),'exact_ideal_coarse_gain_mean',mean(ideal_gain));
fprintf('Prediction: carrier scales coarse %.1f m, BP %.1f m; max phase carrier %.4f, highest/full ROI %.4f rad.\n', ...
 pred.coarse_nominal_resolution_m,pred.bp_nominal_resolution_m,max(phase_center_carrier),max(phase_edge));

%% Same-distance complex sums: actual coarse image, no azimuth compensation
tick=tic;prefix=[zeros(Nr,1),cumsum(S,2)];Iu=zeros(Nr,M);
for m=1:M
    ix=find(abs(u-ym(m))<=p.L/2);
    Iu(:,m)=(prefix(:,ix(end)+1)-prefix(:,ix(1)))/numel(ix);
end
sum_s=toc(tick);

%% Full spherical BP from the same received EDR, on coarse and dense positions
yd=ym(1):100:ym(end);yd=unique([yd,ym]);
Pd=interp1(u,P',yd,'linear')';Vd=interp1(u,V',yd,'linear')';bd=downnormal(Pd,Vd);
tick=tic;Ib=zeros(Nr,numel(yd));column_s=zeros(1,numel(yd));
for m=1:numel(yd)
    tc=tic;Q=Pd(:,m)+bd(:,m)*rg';
    Ib(:,m)=focus_points(q,t0,P,Q,p,dt);column_s(m)=toc(tc);
end
bp_s=toc(tick);[ok,jm]=ismember(ym,yd);assert(all(ok));Ibc=Ib(:,jm);

%% A normalized ideal-point injection checks exact spherical BP on this geometry
% This is a validation of the implementation, separate from real scene scores.
mid=ceil(M/2);rtest=rc;pt=Pc(:,mid)+bc(:,mid)*rtest;
jt=unique(round(linspace(1,N,121)));Rt=vecnorm(P(:,jt)-pt);
qtest=sinc0(p.B*((0:size(q,1)-1)'*dt+t0(jt)-2*Rt/p.c)).*exp(1i*4*pi*Rt/p.lambda);
yt=ym(mid)+(-2:2)*pred.bp_nominal_resolution_m;
Pt=interp1(u,P',yt,'linear')';Vt=interp1(u,V',yt,'linear')';
Qt=Pt+downnormal(Pt,Vt)*rtest;
point_bp=focus_points(qtest,t0(jt),P(:,jt),Qt,p,dt);
[~,kp]=max(abs(point_bp));
assert(kp==3 && abs(point_bp(3))>.95 && max(abs(point_bp([1,5])))<.4, ...
    'Known-point reconstruction through the same BP path failed.');
clear qtest;

%% Common-scale visual outputs and transparent cost accounting
peak=max([abs(Iu(:));abs(Ib(:))]);
f=figure('Visible','off','Position',[50,50,1350,850]);
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
nexttile;showmap(u/1000,(rg-rc),abs(S),max(abs(S(:))));title('Input: range compressed EDR (own scale)');
nexttile;showmap(ym/1000,(rg-rc),abs(Iu),peak);title(sprintf('Unfocused: L = %.2f km, step = %.2f km',p.L/1000,p.step/1000));
nexttile;showmap(yd/1000,(rg-rc),abs(Ib),peak);title('Full BP: same input, 100 m display spacing');
nexttile;showmap(ym/1000,(rg-rc),abs(Ibc),peak);title('Full BP sampled on the actual coarse grid');
sgtitle('SHARAD actual single-channel near-nadir data | common U/BP scale | vacuum-equivalent range');
exportgraphics(f,fullfile(out,'comparison.png'),'Resolution',160);
exportgraphics(f,fullfile(out,'comparison.pdf'),'ContentType','vector');close(f);
f=figure('Visible','off','Position',[50,50,1250,460]);tiledlayout(1,2,'TileSpacing','compact');
nexttile;plot(ym/1000,max(abs(Iu),[],1)/peak,'o-',yd/1000,max(abs(Ib),[],1)/peak,'-');
xlabel('Along-track aperture coordinate (km)');ylabel('Peak range-bin amplitude / common peak');legend('Unfocused','Full BP');grid on;
nexttile;plot(ym/1000,phase_edge,'o-');hold on;yline(pi/2,'k--');
xlabel('Block center (km)');ylabel('Maximum center-referenced round-trip phase (rad)');legend('25 MHz: distance ROI endpoints and center','Book threshold');grid on;
exportgraphics(f,fullfile(out,'diagnostics.png'),'Resolution',160);
exportgraphics(f,fullfile(out,'diagnostics.pdf'),'ContentType','vector');close(f);
cost=struct('input_records',N,'coarse_records',M,'samples_per_record',3600,'raw_received_voltage_bytes',N*3600, ...
 'actual_total_aperture_m',max(u)-min(u),'ideal_total_aperture_m',3*p.L, ...
 'raw_complex_at_common_range_bytes',16*N*Nr,'coarse_complex_at_common_range_bytes',16*M*Nr, ...
 'coarse_fraction',M/N,'coarse_prefix_add_sub',(N-1+M)*Nr,'coarse_scales',M*Nr, ...
 'bp_interpolation_phase_terms_same_grid',N*M*Nr,'bp_interpolation_phase_terms_dense_grid',N*numel(yd)*Nr, ...
 'read_s',read_s,'range_compression_s',range_s,'absolute_range_coordinates_s',coordinate_s, ...
 'coarse_sum_s',sum_s,'coarse_processing_s',range_s+coordinate_s+sum_s, ...
 'dense_bp_s',bp_s,'bp_same_grid_accumulated_columns_s',sum(column_s(jm)), ...
 'bp_same_grid_processing_s',range_s+sum(column_s(jm)),'phase_check_s',check_s);
quality=struct('phase_check_error_rad',phase_check,'phase_check_relative_amplitude_error',amplitude_check, ...
 'known_point_bp_peak',abs(point_bp(3)),'known_point_bp_outer_max',max(abs(point_bp([1,5]))), ...
 'coarse_max',max(abs(Iu(:))),'bp_max',max(abs(Ib(:))), ...
 'coarse_image_contrast',std(abs(Iu(:)).^2)/mean(abs(Iu(:)).^2), ...
 'bp_same_grid_image_contrast',std(abs(Ibc(:)).^2)/mean(abs(Ibc(:)).^2));
meta=struct('source_sha256',hash,'matlab_release',version('-release'),'platform',computer, ...
 'product',stem,'settings',p,'prediction',pred,'cost',cost,'quality',quality, ...
 'block_record_counts',counts,'block_centers_m',ym,'exact_block_phase_highest_roi_rad',phase_edge, ...
 'exact_block_phase_carrier_center_rad',phase_center_carrier, ...
 'received_phase_type',0,'unused_phase_step_value',phase_step(1), ...
 'range_center_m',rc,'solar_zenith_deg',median(sz(ids)), ...
 'complex_cache',fullfile(big,'results.mat'), ...
 'limitations','Single-channel near-nadir 2D; four-pulse onboard sum; no ionosphere autofocus; vacuum-equivalent range, not true depth; no 3D truth');
save(fullfile(big,'results.mat'),'p','meta','P','V','u','q','t0','rg','S','ym','yd','Iu','Ib','Ibc','counts','phase_edge','phase_center_carrier','-v7.3');
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(meta),'char');fclose(fid);
writetable(struct2table(cost),fullfile(out,'costs.csv'));writetable(struct2table(quality),fullfile(out,'quality.csv'));
fprintf('Completed: phase test %.3g rad; coarse %.3gs; full BP %.3gs; payload fraction %.6f.\n',phase_check,sum_s,bp_s,M/N);
fprintf('PUBLIC_NADIR_SHARAD_COMPLETE\n');
diary off;

%% Local functions
function B=readbytes(path,len)
 f=fopen(path,'r');assert(f>=0,['Missing ',path]);B=fread(f,[len,Inf],'*uint8');fclose(f);assert(size(B,1)==len);
end
function v=be(B,j,type)
 switch type,case {'double'},n=8;case {'single','uint32'},n=4;case {'int16','uint16'},n=2;end
 v=double(swapbytes(typecast(reshape(B(j:j+n-1,:),1,[]),type)));
end
function q=compress(U,C,p)
 X=fftshift(fft([U;zeros(496,size(U,2))].*exp(-1i*2*pi*(p.fs-p.fc)*(0:4095)'/p.fs),[],1),1);
 Q=X(1025:3072,:).*conj(C);
 pad=(p.oversample-1)*2048/2;
 q=ifft(ifftshift([zeros(pad,size(U,2));Q;zeros(pad,size(U,2))],1),[],1)*p.oversample;
end
function b=downnormal(P,V)
 e=V./vecnorm(V);d=-P./vecnorm(P);b=d-e.*sum(d.*e,1);b=b./vecnorm(b);
end
function v=focus_points(q,t0,P,Q,p,dt)
 v=zeros(size(Q,2),1);t=(0:size(q,1)-1)'*dt;
 for n=1:size(P,2)
    rr=vecnorm(Q-P(:,n));
    z=interp1(t,q(:,n),2*rr'/p.c-t0(n),'linear',0);
    v=v+z.*exp(-1i*4*pi*rr'/p.lambda);
 end
 v=v/size(P,2);
end
function showmap(x,y,A,pk)
 imagesc(x,y,20*log10(max(A/pk,1e-4)));axis xy;caxis([-40,0]);colorbar;colormap(turbo);
 xlabel('Along-track aperture coordinate (km)');ylabel('Vacuum slant range minus center (m)');
end
function h=sha256(file)
 f=fopen(file,'r');b=fread(f,Inf,'*uint8');fclose(f);md=java.security.MessageDigest.getInstance('SHA-256');
 md.update(b);h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
function y=sinc0(x)
 y=ones(size(x));z=x~=0;y(z)=sin(pi*x(z))./(pi*x(z));
end
