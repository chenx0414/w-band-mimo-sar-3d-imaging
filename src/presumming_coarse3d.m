%% Three-dimensional coarse imaging: raw sliding sums, cross-track sections, stack
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));out=fullfile(root,'output','presumming-coarse3d');
storage='/Volumes/wangsr/Archive/w-band-sar-study';
assert(isfolder(storage),'Connect the research disk at %s.',storage);
big=fullfile(storage,'simulation','presumming-coarse3d');
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
fprintf('执行：MATLAB R%s · %s · src/presumming_coarse3d.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
set(groot,'defaultFigureVisible','off','defaultFigureColor','w','defaultAxesFontName','Helvetica', ...
 'defaultAxesFontSize',10,'defaultLineLineWidth',1.5);
p.c=299792458;p.fc=93.6e9;p.B=160e6;p.H=5000;p.lambda=p.c/p.fc;
% Design inputs: track length, sliding-window length and stride, sub-block length.
% Every count below is derived from these, so changing a length moves the whole
% experiment consistently instead of leaving a stale literal behind.
% Four physical inputs and three integers derived from them. Nothing below is a
% literal, so block length, window length and stride can be swept independently:
%
%   track_m   how much along-track is flown
%   block_m   the archive grain; the shortest aperture a correction can address
%   nblk      how many blocks one window holds; the coarse resolution knob
%   step_m    spacing between window centres
%
% The window is a whole number of blocks by definition, so its sum is exactly the
% sum of those blocks and the coarse product can be derived from the archive rather
% than computed beside it. An earlier definition carried a stray +1 that made the
% window 265 samples against 264 in eight blocks, which broke that derivation and
% had to be stored as a second independent product.
p.track_m=14;p.block_m=0.5;p.nblk=8;p.step_m=1;
p.du=1/66;
p.N=round(p.track_m/p.du)+1;
p.nb=round(p.block_m/p.du);
p.n=p.nblk*p.nb;
p.s=round(p.step_m/p.du);
% Reported span of a window, kept as a derived value so downstream code that prints
% or plots it does not have to recompute (n-1)*du. It is not an input.
p.win_m=(p.n-1)*p.du;
assert(p.nb>=1,'Block must contain at least one position');
assert(p.n<=p.N,'Window cannot be longer than the track');
assert(mod(p.s,p.nb)==0,'Stride must be a whole number of blocks so centres land on block edges');
p.u=((0:p.N-1)'-(p.N-1)/2)*p.du;
% Centres are placed first and the window start follows, so the section positions
% are exact whether the window holds an even or an odd number of positions.
% Starts are locked to the stride so every window begins and ends on a block edge.
% That is what lets the coarse sum be reproduced from the archived blocks. The
% price is that with an even position count the section centre sits half a sample
% (du/2 = 7.6 mm) off the nominal grid, which is asserted below rather than hidden.
p.starts=1:p.s:p.N-p.n+1;
p.M=numel(p.starts);
p.ym=(p.u(p.starts)+p.u(p.starts+p.n-1))/2;
assert(all(p.starts>=1&p.starts+p.n-1<=p.N),'Every window must fit inside the track');
assert(mod(p.M,2)==1,'Need an odd number of windows so one section lies on the track centre');
assert(abs(p.ym((p.M+1)/2))<p.du,'Middle section must land within half a sample of y=0');
p.Q=33;p.F=2048;
fprintf('Three-dimensional unfocused coarse image: %g m / %g m / %g m\n',p.track_m,p.win_m,p.step_m);
fprintf('Positions %d; windows %d; block length %d positions; blocks per window %d\n',p.N,p.M,p.nb,p.nblk);
p.nu=linspace(-p.B/2,p.B/2,p.Q)';p.k=2*pi*(p.fc+p.nu)/p.c;p.kc=2*pi/p.lambda;
p.tx=[-.115,-.100,-.085,-.070,-.050,-.035,-.020,-.005,.015,.030,.045,.060, ...
 1.325,1.340,1.355,1.370,1.390,1.405,1.420,1.435,1.455,1.470,1.485,1.500];
p.rx=0:.06:1.38;p.origin_shift=(mean(p.tx)+mean(p.rx))/2;
p.tx=p.tx-p.origin_shift;p.rx=p.rx-p.origin_shift;
[T,R]=ndgrid(p.tx,p.rx);tx=T(:)';rx=R(:)';p.C=numel(tx);
p.x=-24:2:24;p.h=-6:.5:2;
p.model='All 24x24 bistatic channels; ideal simultaneous snapshots; exact spherical paths; no TDM motion, noise, or amplitude spreading.';
p.truth=[-12,-.5,0;-12,.5,0;12,-1.5,-2;12,1.5,-2;0,0,-4];
p.weights='Rectangular frequency, channel and slow-time weights; unit target reflectivity; common absolute normalization.';
assert(p.C==576 && numel(p.u)==p.N && numel(p.starts)==p.M);

%% Independent predictions are saved before echoes and images
xd=(-20:.05:20)';hd=(-2:.025:2)';
% Dense along-track cut spans the aperture; t is the in-window offset of a centred window.
yd=linspace(min(p.u),max(p.u),round((max(p.u)-min(p.u))/0.025)+1)';
t=((0:p.n-1)-(p.n-1)/2)*p.du;
% Indices that used to be literals: the section on y=0 and one representative channel pair.
[~,icen]=min(abs(p.ym));
cmid=round(p.C/2);
px=mean(exp(-1i*p.kc/p.H*xd*(tx+rx)),2);
py=mean(exp(-1i*2*pi/(p.lambda*p.H)*(p.ym+t).^2),2);
ph=mean(exp(-1i*4*pi/p.c*hd*p.nu'),2);
ydense=mean(exp(-1i*2*pi/(p.lambda*p.H)*(yd+t).^2),2);
edge=4/(hypot(p.H,2)+p.H);maxphase=4*pi*(p.fc+p.B/2)/p.c*edge;
pred=struct('book_length_m',sqrt(p.H*p.lambda),'nominal_y_m',sqrt(p.H*p.lambda)/2, ...
 'center_amplitude',abs(py(icen)),'cross_track_3db_m',width3(xd,abs(px)), ...
 'dense_unfocused_y_3db_m',width3(yd,abs(ydense)),'range_3db_m',width3(hd,abs(ph)), ...
 'highest_frequency_center_edge_phase_rad',maxphase);
assert(maxphase<pi/2);writetable(struct2table(pred),fullfile(out,'predictions.csv'));
fprintf('PREDICTIONS_WRITTEN: center %.8f; cross-track %.5f m; nominal along-track %.5f m\n', ...
 pred.center_amplitude,pred.cross_track_3db_m,pred.nominal_y_m);

%% Same exact raw echoes for the central point and five-target scene
D=complex(zeros(p.Q,p.N,p.C,2));tick=tic;
for c=1:p.C
 delta=path_offset([0,0,0],tx(c),rx(c),p.u',p.H);
 D(:,:,c,1)=exp(-1i*p.k*delta);
 for j=1:size(p.truth,1)
  delta=path_offset(p.truth(j,:),tx(c),rx(c),p.u',p.H);
  D(:,:,c,2)=D(:,:,c,2)+exp(-1i*p.k*delta);
 end
end
echo_s=toc(tick);
tick=tic;prefix=cat(2,zeros(p.Q,1,p.C,2),cumsum(D,2));
Z=(prefix(:,p.starts+p.n,:,:)-prefix(:,p.starts,:,:))/p.n;clear prefix;sum_s=toc(tick);
% Check one block/channel directly, independently of the prefix implementation.
a=squeeze(mean(D(:,p.starts(4)+(0:p.n-1),cmid,:),2));b=squeeze(Z(:,4,cmid,:));
assert(norm(a(:)-b(:))/norm(a(:))<1e-12);

%% Per-window cross-track/range section: no integration over window centers
[X,H]=ndgrid(p.x,p.h);qsection=[X(:),zeros(numel(X),1),H(:)];
zsection=reshape(permute(Z,[1,3,2,4]),p.Q,p.C,p.M*2);
[sections,cc]=reconstruct(zsection,tx,rx,zeros(1,p.C),qsection,p,'coarse sections');
Ic=permute(reshape(sections,numel(p.x),numel(p.h),p.M,2),[1,3,2,4]);

%% Full BP on exactly the SAME voxel grid as the coarse volume
[X,Y,H]=ndgrid(p.x,p.ym,p.h);q=[X(:),Y(:),H(:)];
txraw=repelem(tx,p.N);rxraw=repelem(rx,p.N);uraw=repmat(p.u',1,p.C);
d=reshape(D,p.Q,p.N*p.C,2);
[B,bc]=reconstruct(d,txraw,rxraw,uraw,q,p,'Full BP same grid');
Ib=reshape(B,numel(p.x),p.M,numel(p.h),2);

%% Separately timed dense cuts show resolution, without adding coarse y samples
qcut=[xd,zeros(numel(xd),2);zeros(numel(yd),1),yd,zeros(numel(yd),1); ...
 zeros(numel(hd),2),hd;repmat(-12,numel(yd),1),yd,zeros(numel(yd),1); ...
 repmat(12,numel(yd),1),yd,repmat(-2,numel(yd),1)];
[cutB,dc]=reconstruct(d,txraw,rxraw,uraw,qcut,p,'Full BP dense diagnostic cuts');
nx=numel(xd);ny=numel(yd);nh=numel(hd);
bx=cutB(1:nx,1);by=cutB(nx+(1:ny),1);bh=cutB(nx+ny+(1:nh),1);
bpair1=cutB(nx+ny+nh+(1:ny),2);bpair3=cutB(nx+2*ny+nh+(1:ny),2);
[cutC,cdiag]=reconstruct(zsection,tx,rx,zeros(1,p.C), ...
 [xd,zeros(nx,2);zeros(nh,2),hd; -12,0,0;12,0,-2],p,'Coarse diagnostic cuts');
cx=cutC(1:nx,5);ch=cutC(nx+(1:nh),5);
cpair1=cutC(end-1,p.M+(1:p.M));cpair3=cutC(end,p.M+(1:p.M));
ix=find(p.x==0);ih=find(p.h==0);cy=squeeze(Ic(ix,:,ih,1)).';
% Direct frequency-domain matched sums verify range interpolation at selected voxels.
qc=[0,0,0;3,1,-.4;-12,-.5,0];tick=tic;
exactB=direct_points(d,txraw,rxraw,uraw,qc,p);
[checkB,~]=reconstruct(d,txraw,rxraw,uraw,qc,p,'Frequency check');
interp_error=norm(checkB-exactB,'fro')/norm(exactB,'fro');check_s=toc(tick);
assert(interp_error<1e-3 && abs(Ib(ix,icen,ih,1)-1)<1e-3);
assert(abs(abs(Ic(ix,icen,ih,1))-pred.center_amplitude)<1e-3);
quality=struct('coarse_center_amplitude',abs(Ic(ix,icen,ih,1)),'bp_center_amplitude',abs(Ib(ix,icen,ih,1)), ...
 'coarse_x_width_m',width3(xd,abs(cx)),'bp_x_width_m',width3(xd,abs(bx)), ...
 'coarse_y_sampled_width_m',width3(p.ym,abs(cy)),'bp_y_width_m',width3(yd,abs(by)), ...
 'coarse_h_width_m',width3(hd,abs(ch)),'bp_h_width_m',width3(hd,abs(bh)), ...
 'bp_frequency_check_relative_error',interp_error);
writetable(struct2table(quality),fullfile(out,'quality.csv'));
P=numel(p.x)*numel(p.h);V=P*p.M;
cost=struct('raw_complex_per_scene',p.N*p.C*p.Q,'sum_complex_per_scene',p.M*p.C*p.Q, ...
 'raw_payload_MiB',16*p.N*p.C*p.Q/2^20,'sum_payload_MiB',16*p.M*p.C*p.Q/2^20, ...
 'output_fraction',p.M/p.N,'image_complex_per_scene',V, ...
 'prefix_complex_add_sub',((p.N-1)+p.M)*p.C*p.Q,'prefix_real_scales',p.M*p.C*p.Q, ...
 'coarse_fft_per_scene',p.M*p.C,'bp_fft_per_scene',p.N*p.C, ...
 'coarse_ray_voxel_terms_per_scene',V*p.C,'bp_ray_voxel_terms_per_scene',V*p.N*p.C, ...
 'echo_two_scenes_s',echo_s,'sum_two_scenes_s',sum_s, ...
 'coarse_range_s',cc.range_s,'coarse_geometry_s',cc.geometry_s,'coarse_apply_s',cc.apply_s, ...
 'coarse_total_s',sum_s+cc.total_s,'bp_range_s',bc.range_s,'bp_geometry_s',bc.geometry_s, ...
 'bp_apply_s',bc.apply_s,'bp_total_s',bc.total_s, ...
 'diagnostic_s',dc.total_s+cdiag.total_s+check_s);
writetable(struct2table(cost),fullfile(out,'costs.csv'));
fprintf('VERIFIED: center %.8f vs BP %.8f; BP y width %.6f; interpolation error %.3g\n', ...
 quality.coarse_center_amplitude,quality.bp_center_amplitude,quality.bp_y_width_m,interp_error);

%% Common-scale image projections and genuine three-dimensional voxel display
peak=max([max(abs(Ib(:,:,:,2)),[],'all'),max(abs(Ic(:,:,:,2)),[],'all')]);
f=figure('Position',[50,50,1260,750]);tiledlayout(2,3,'TileSpacing','compact','Padding','compact');
for method=1:2
 if method==1,A=abs(Ic(:,:,:,2));lab='Coarse';else,A=abs(Ib(:,:,:,2));lab='Full BP';end
 nexttile;map(p.x,p.ym,max(A,[],3)',peak);xlabel('Cross track x (m)');ylabel('Along track y (m)');title([lab,': x-y projection']);hold on;plot(p.truth(:,1),p.truth(:,2),'wx');
 nexttile;map(p.x,p.h,squeeze(max(A,[],2))',peak);xlabel('Cross track x (m)');ylabel('Height h (m)');title([lab,': x-h projection']);hold on;plot(p.truth(:,1),p.truth(:,3),'wx');
 nexttile;map(p.ym,p.h,squeeze(max(A,[],1))',peak);xlabel('Along track y (m)');ylabel('Height h (m)');title([lab,': y-h projection']);hold on;plot(p.truth(:,2),p.truth(:,3),'wx');
end
saveplot(f,out,'projections');
f=figure('Position',[50,50,1260,430]);tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile;scatter3(p.truth(:,1),p.truth(:,2),p.truth(:,3),65,p.truth(:,3),'filled');xyzlabels;title('Five true scatterers');
for method=1:2
 nexttile;
 if method==1,A=abs(Ic(:,:,:,2));lab=sprintf('Coarse: %d sections',p.M);else,A=abs(Ib(:,:,:,2));lab=sprintf('Full BP: same %d sections',p.M);end
 ids=find(A>=peak*10^(-12/20));scatter3(X(ids),Y(ids),H(ids),18,H(ids),'filled');hold on;
 plot3(p.truth(:,1),p.truth(:,2),p.truth(:,3),'kx','MarkerSize',9);xyzlabels;title(lab);
end
saveplot(f,out,'volume');
f=figure('Position',[50,50,1260,400]);tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile;plot(xd,abs(bx),'k',xd,abs(cx),'b--',xd,abs(px)*abs(py(icen)),'r:');xlabel('Cross track x (m)');ylabel('Absolute amplitude');title('Central point: cross track');grid on;
nexttile;plot(yd,abs(by),'k',yd,abs(ydense),'r--');hold on;plot(p.ym,abs(cy),'bo','MarkerFaceColor','b');xlabel('Along track y (m)');title('Central point: along track');grid on;legend('Full BP','Coarse formula',sprintf('%d actual samples',p.M));
nexttile;plot(hd,abs(bh),'k',hd,abs(ch),'b--');xlabel('Height h (m)');title('Central point: height');grid on;legend('Full BP','Coarse');
saveplot(f,out,'point_cuts');
f=figure('Position',[50,50,1000,400]);tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
nexttile;plot(yd,abs(bpair1),'k');hold on;plot(p.ym,abs(cpair1),'bo-');xline(-.5,':');xline(.5,':');grid on;xlabel('Along track y (m)');ylabel('Absolute amplitude');title('1 m pair: x=-12 m, h=0 m');legend('Full BP dense cut','Coarse: actual 1 m samples');
nexttile;plot(yd,abs(bpair3),'k');hold on;plot(p.ym,abs(cpair3),'bo-');xline(-1.5,':');xline(1.5,':');grid on;xlabel('Along track y (m)');title('3 m pair: x=12 m, h=-2 m');
saveplot(f,out,'pair_cuts');

%% Provenance and complex cache
hash=sha256([mfilename('fullpath'),'.m']);cache=fullfile(big,'complex_results.mat');
save(cache,'p','D','Z','Ic','Ib','xd','yd','hd','cutB','cutC','pred','quality','cost','-v7.3');
metrics=struct('source_sha256',hash,'matlab_release',version('-release'),'platform',computer, ...
 'settings',p,'predictions',pred,'quality',quality,'costs',cost,'complex_cache',cache, ...
 'timing_scope','Two scenes share geometry; actual single run including range transforms and geometry; dense diagnostics excluded from same-grid costs', ...
 'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('SOURCE_SHA256 %s\nPRESUMMING_COARSE3D_COMPLETE in %.3f s\n',hash,metrics.total_seconds);diary off;

function delta=path_offset(q,tx,rx,u,H)
 dz=q(:,3);a=(q(:,1)-tx).^2+(q(:,2)-u).^2;
 b=(q(:,1)-rx).^2+(q(:,2)-u).^2;
 delta=(a-2*H*dz+dz.^2)./(sqrt((H-dz).^2+a)+H) ...
      +(b-2*H*dz+dz.^2)./(sqrt((H-dz).^2+b)+H);
end
function [I,cost]=reconstruct(d,tx,rx,u,q,p,label)
 nr=size(d,2);ns=size(d,3);I=complex(zeros(size(q,1),ns));cost=struct('range_s',0,'geometry_s',0,'apply_s',0,'total_s',0);clock_run=tic;
 df=p.B/(p.Q-1);dr=p.c/(2*p.F*df);rmin=-p.F/2*dr;fi=mod(-(p.Q-1)/2:(p.Q-1)/2,p.F)+1;
 batch=64;
 for first=1:batch:nr
  jj=first:min(first+batch-1,nr);n=numel(jj);tick=tic;
  spec=complex(zeros(p.F,n,ns));spec(fi,:,:)=d(:,jj,:);
  prof=fftshift(ifft(spec,[],1),1)*p.F/p.Q;cost.range_s=cost.range_s+toc(tick);
  for v=1:1024:size(q,1)
   ii=v:min(v+1023,size(q,1));tick=tic;
   delta=path_offset(q(ii,:),tx(jj),rx(jj),u(jj),p.H);
   ind=(delta/2-rmin)/dr+1;i0=floor(ind);frac=ind-i0;
   assert(all(i0(:)>=1 & i0(:)<p.F),'Range interpolation outside support');
   ids=i0+(0:n-1)*p.F;phase=exp(1i*p.kc*delta);
   cost.geometry_s=cost.geometry_s+toc(tick);tick=tic;
   for s=1:ns
    a=prof(:,:,s);samples=a(ids).*(1-frac)+a(ids+1).*frac;
    I(ii,s)=I(ii,s)+sum(samples.*phase,2)/nr;
   end
   cost.apply_s=cost.apply_s+toc(tick);
  end
  if nr>1000 && mod(first-1,64*800)==0,fprintf('%s %.1f%% (%.1f s)\n',label,100*(first+n-1)/nr,toc(clock_run));end
 end
 cost.total_s=toc(clock_run);
end
function I=direct_points(d,tx,rx,u,q,p)
 I=complex(zeros(size(q,1),size(d,3)));nr=size(d,2);
 for first=1:512:nr
  jj=first:min(first+511,nr);delta=path_offset(q,tx(jj),rx(jj),u(jj),p.H);
  for v=1:size(q,1)
   K=exp(1i*p.k*delta(v,:));
   for s=1:size(d,3),I(v,s)=I(v,s)+sum(K.*d(:,jj,s),'all')/(nr*p.Q);end
  end
 end
end
function w=width3(x,a)
 x=x(:);a=a(:);[peak,im]=max(a);level=peak*10^(-3/20);lo=im;hi=im;
 while lo>1&&a(lo)>level,lo=lo-1;end
 while hi<numel(a)&&a(hi)>level,hi=hi+1;end
 if lo==im||hi==im||a(lo)>level||a(hi)>level,w=NaN;return;end
 xl=x(lo)+(level-a(lo))*(x(lo+1)-x(lo))/(a(lo+1)-a(lo));
 xr=x(hi-1)+(level-a(hi-1))*(x(hi)-x(hi-1))/(a(hi)-a(hi-1));w=xr-xl;
end
function map(x,y,A,peak)
 imagesc(x,y,20*log10(max(A/peak,1e-5)));axis xy;caxis([-25,0]);colorbar;
end
function xyzlabels
 xlabel('x (m)');ylabel('y (m)');zlabel('Height h (m)');grid on;view(40,22);xlim([-24,24]);ylim([-4,4]);zlim([-6,2]);
end
function saveplot(f,out,name)
 exportgraphics(f,fullfile(out,[name,'.png']),'Resolution',150);exportgraphics(f,fullfile(out,[name,'.pdf']),'ContentType','vector');close(f);
end
function h=sha256(path)
 fid=fopen(path,'rb');md=java.security.MessageDigest.getInstance('SHA-256');md.update(fread(fid,Inf,'*uint8'));fclose(fid);
 h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
