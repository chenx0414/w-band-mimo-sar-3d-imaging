%% Cascaded-aperture imaging: model, compression, and coupled 3-D reconstruction
% One entry point. All numerical results and figures are generated here.
% The 1-D experiment uses the complete slow-time lattice. The 3-D experiment
% uses declared subarrays and separated contiguous snapshot groups.
clear; close all; clc;
total_clock = tic;
root = fileparts(fileparts(mfilename('fullpath')));
out = fullfile(root,'output','cascade');
big = '/Volumes/wangsr/w-band-sar-study/simulation';
if ~exist(out,'dir'), mkdir(out); end
assert(exist('/Volumes/wangsr','dir')==7,'Mount the external data volume first.');
if ~exist(big,'dir'), mkdir(big); end
logpath = fullfile(out,'run.log');
if exist(logpath,'file'), delete(logpath); end
diary(logpath);
fprintf('Cascaded-aperture imaging: reproducible simulation\n');
fprintf('执行：MATLAB R%s · macOS · src/cascade_imaging.m\n',version('-release'));
fprintf('Started: %s\n',datestr(now,30));
md = java.security.MessageDigest.getInstance('SHA-256');
hashfid=fopen([mfilename('fullpath'),'.m'],'rb');
md.update(fread(hashfid,Inf,'*uint8')); fclose(hashfid);
source_hash = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
set(groot,'defaultFigureVisible','off','defaultAxesFontName','Helvetica', ...
    'defaultAxesFontSize',8,'defaultAxesLineWidth',.8,'defaultLineLineWidth',1.5, ...
    'defaultAxesBox','off','defaultFigureColor','w');
colors = [0.10 .24 .40; .80 .28 .22; .12 .57 .53; .57 .38 .72; .91 .61 .16; .32 .62 .82];
set(groot,'defaultAxesColorOrder',colors);
p.c=299792458; p.fc=93.6e9; p.lambda=p.c/p.fc;
p.v=41.6666667; p.prf=66000; p.slots=24; p.H=5000;
p.ref=[-5,2.5,3]; p.B=150e6; p.dy=p.v*p.slots/p.prf;
p.Ns=17440; p.R0=hypot(p.ref(1),p.H-p.ref(3));
p.tx=[-.115,-.100,-.085,-.070,-.050,-.035,-.020,-.005, ...
    .015,.030,.045,.060,1.325,1.340,1.355,1.370,1.390,1.405,1.420,1.435,1.455,1.470,1.485,1.500];
p.rx=0:.060:1.380;
p.seed=20261029;
u=p.ref(2)+((0:p.Ns-1).'-(p.Ns-1)/2)*p.dy;
metrics=struct('source_sha256',source_hash,'matlab_release',version('-release'), ...
    'platform',computer,'started_at',datestr(now,30),'settings',p);
fprintf('MODEL wavelength=%.12g m, common aperture=%.12g m\n',p.lambda,u(end)-u(1));

%% Exact local formulas and full-array cross-track response
z=linspace(-1.2,1.2,2401); kap=2;
% Direct quadrature of the presummed aperture, independent of the Si form.
t=linspace(-1,1,4001).';
F=zeros(size(z));
for q=1:100:numel(z)
    ii=q:min(q+99,numel(z));
    F(ii)=trapz(t,sinc0(kap*t).*exp(-1i*2*pi*kap*t*z(ii)),1);
end
[analytic_width,~]=width3(z,abs(F));
[hann_half,~]=bisect_hann;
metrics.formula=struct('kappa',kap,'presum_width_over_block',analytic_width, ...
    'hann_width_factor',2*hann_half,'range_width_prediction_m',2*hann_half*p.c/(2*p.B));
xscan=p.ref(1)+linspace(-20,20,2001);
[txall,rxall]=ndgrid(1:24,1:24); txall=txall(:); rxall=rxall(:);
xv=(p.tx(txall)+p.rx(rxall))/2;
wc=.5-.5*cos(2*pi*(xv-min(xv))/(max(xv)-min(xv)));
uc=p.ref(2)+(txall-(p.slots+1)/2)*p.v/p.prf;
Dref=path3(p.ref,p.tx(txall),p.rx(rxall),uc,p.H);
Dx=path3([xscan(:),repmat(p.ref(2:3),numel(xscan),1)],p.tx(txall),p.rx(rxall),uc,p.H);
px=exp(1i*2*pi/p.lambda*(Dx-Dref))*wc(:)/sum(wc);
[wx,~]=width3(xscan,px);
metrics.formula.full_array_cross_track_width_m=wx;
clear Dx;

%% Same-data azimuth experiment: CA templates, shared noise, and wide-field loss
k=2*pi/p.lambda; y=p.ref(2)+(-.30:.001:.30); yp=p.ref(2)+(-40:40);
ytrue=p.ref(2)+[0,.08,-.20];
tic; A=azatom(u,y,p.R0,k); dictionary_seconds=toc;
At=azatom(u,ytrue,p.R0,k); Ap=azatom(u,yp,p.R0,k);
D=At.*(1i*2*k*(u-ytrue)./hypot(u-ytrue,p.R0));
aref=azatom(u,p.ref(2),p.R0,k);
Jfull=sum(abs(D).^2,1)-abs(sum(conj(At).*D,1)).^2./sum(abs(At).^2,1);
Nmc=64; snrdb=-30; rng(p.seed);
noise=10^(-snrdb/20)/sqrt(2)*(randn(p.Ns,Nmc)+1i*randn(p.Ns,Nmc));
methods=struct('name','Full BP','n',1,'K',1,'ref',false,'proxy',false);
for n=[8,16]
    kinds={'Raw proxy','Raw matched','Reference K1','Reference K2','Reference K4'};
    ranks=[1,1,1,2,4];
    for j=1:5
        methods(end+1)=struct('name',sprintf('%d: %s',n,kinds{j}), ...
            'n',n,'K',ranks(j),'ref',j>=3,'proxy',j==1); %#ok<SAGROW>
    end
end
PSF=zeros(numel(y),numel(methods)); EW=zeros(numel(methods),numel(yp));
rows={}; pairs={}; costs={}; errors={};
scene_ids=101:4:501; rng(p.seed+1);
rho=(randn(numel(scene_ids),1)+1i*randn(numel(scene_ids),1))/sqrt(2); rho(51)=rho(51)+8;
scene=A(:,scene_ids)*rho; scene_ref=A'*scene/sqrt(p.Ns);
for m=1:numel(methods)
    mt=methods(m); Q=poly_basis(mt.n,mt.K); ph=ones(p.Ns,1);
    if mt.ref, ph=conj(aref); end
    tic;
    if m==1
        B=A;
    elseif mt.proxy
        B=azatom(mean(reshape(u,mt.n,[]),1).',y,p.R0,k)*sign(sum(Q(:,1)));
    else
        B=compress1(A,Q,ph);
    end
    H=B'./sqrt(sum(abs(B).^2,1)).'; buildtime=toc;
    Z=compress1(At,Q,ph); Zd=compress1(D,Q,ph);
    Zn=compress1(noise,Q,ph); Zp=compress1(Ap,Q,ph);
    EW(m,:)=sum(abs(Zp).^2,1)/p.Ns;
    R=H*Z; Rn=H*Zn; PSF(:,m)=abs(R(:,1))/max(abs(R(:,1)));
    J=sum(abs(Zd).^2,1)-abs(sum(conj(Z).*Zd,1)).^2./sum(abs(Z).^2,1);
    assert(all(J./Jfull<=1+1e-8) && max(EW(m,:))<=1+1e-9);
    for j=1:3
        [w,ip]=width3(y,R(:,j)); [~,im]=max(abs(R(:,j)+Rn),[],1);
        ee=y(im)-ytrue(j);
        rows{end+1}=struct('method',mt.name,'block_snapshots',mt.n,'rank',mt.K, ...
            'offset_m',ytrue(j)-p.ref(2),'coefficient_fraction',size(Z,1)/p.Ns, ...
            'energy_fraction',sum(abs(Z(:,j)).^2)/p.Ns,'fisher_fraction',J(j)/Jfull(j), ...
            'peak_error_m',y(ip)-ytrue(j),'width_3db_m',w,'mc_rmse_m',sqrt(mean(ee.^2)), ...
            'mc_bias_m',mean(ee)); %#ok<SAGROW>
        for trial=1:Nmc
            errors{end+1}=struct('method',mt.name,'target_offset_m',ytrue(j)-p.ref(2), ...
                'trial',trial,'error_m',ee(trial)); %#ok<SAGROW>
        end
    end
    for sep=[.04,.08]
        for phi=[0,pi/2,pi]
            sp=azatom(u,p.ref(2)+[-.5,.5]*sep,p.R0,k)*[1;exp(1i*phi)];
            rp=H*compress1(sp,Q,ph);
            pairs{end+1}=struct('method',mt.name,'separation_m',sep, ...
                'relative_phase_rad',phi,'resolved',pair_resolved(y,abs(rp),p.ref(2),sep)); %#ok<SAGROW>
        end
    end
    sr=H*compress1(scene,Q,ph); gg=(sr'*scene_ref)/(sr'*sr);
    tf=zeros(1,5); tb=tf;
    for rep=1:6
        tic; zz=compress1(At(:,1),Q,ph); aa=toc;
        tic; rr=H*zz; bb=toc; %#ok<NASGU>
        if rep>1, tf(rep-1)=aa; tb(rep-1)=bb; end
    end
    costs{end+1}=struct('method',mt.name,'dictionary_extra_s',buildtime, ...
        'frontend_s',median(tf),'backend_s',median(tb), ...
        'scene_fitted_complex_nrmse',norm(gg*sr-scene_ref)/norm(scene_ref), ...
        'wide_min_energy',min(EW(m,:))); %#ok<SAGROW>
    fprintf('AZIMUTH %s width %.8f energy %.6f wide-min %.4g\n',mt.name,rows{end-2}.width_3db_m,rows{end-2}.energy_fraction,min(EW(m,:)));
end
T=struct2table([rows{:}]); Tc=struct2table([costs{:}]);
assert(all(abs(T.peak_error_m(~contains(T.method,'proxy')))<.0011));
metrics.azimuth=struct('snapshots',p.Ns,'span_m',u(end)-u(1),'dy_m',p.dy, ...
    'grid_step_m',.001,'noise_trials',Nmc,'per_snapshot_snr_db',snrdb, ...
    'raw_noise_shared',true,'dictionary_full_s',dictionary_seconds, ...
    'single_point',[rows{:}],'pair',[pairs{:}],'cost',[costs{:}]);
writetable(T,fullfile(out,'azimuth_metrics.csv'));
writetable(struct2table([pairs{:}]),fullfile(out,'pair_metrics.csv'));
writetable(struct2table([errors{:}]),fullfile(out,'paired_noise_errors.csv'));
writetable(Tc,fullfile(out,'azimuth_cost.csv'));
wide_names=arrayfun(@(j)sprintf('method_%02d',j),1:numel(methods),'UniformOutput',false);
writetable(array2table([yp(:)-p.ref(2),EW.'],'VariableNames',[{'offset_m'},wide_names]),fullfile(out,'wide_field_energy.csv'));

f=figure('Units','centimeters','Position',[1,1,18.3,14.5]); tl=tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
for j=1:2
    ax=nexttile; ids=[1,(j-1)*5+(2:6)];
    plot(y-p.ref(2),20*log10(max(PSF(:,ids),1e-6))); xlim([-.16,.16]); ylim([-35,1]);
    grid on; xlabel('Along-track offset (m)'); ylabel('Normalized amplitude (dB)');
    title(sprintf('%c   %d-snapshot blocks','a'+j-1,j*8));
    legend({methods(ids).name},'Location','southwest','FontSize',6.5); set(ax,'ColorOrder',colors);
end
nexttile; plot(yp-p.ref(2),EW([4,5,6,9,10,11],:).'); ylim([0,1.03]); grid on;
xlabel('Offset from fixed reference (m)'); ylabel('Retained energy'); title('c   Spatial validity of compression');
legend({methods([4,5,6,9,10,11]).name},'Location','south','NumColumns',2,'FontSize',6.5);
nexttile; plot(z,20*log10(max(abs(F)/max(abs(F)),1e-6)),'Color',colors(2,:)); hold on;
yline(-3,':','Color',[.4,.4,.4]); xlim([-.8,.8]); ylim([-25,1]); grid on;
xlabel('Offset / block length'); ylabel('Normalized amplitude (dB)'); title('d   Presum + center proxy: \kappa = 2');
text(-.73,-20,sprintf('Connected width = %.6f L_n',analytic_width));

savefigs(f,out,'fig02_compression');

f=figure('Units','centimeters','Position',[1,1,18.3,14.5]); tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
mid=1:3:height(T); lab={'Full','8 raw-P','8 raw-M','8 K1','8 K2','8 K4','16 raw-P','16 raw-M','16 K1','16 K2','16 K4'};
nexttile; bar([T.energy_fraction(mid),T.fisher_fraction(mid)]); ylabel('Fraction of full data');
xticks(1:11); xticklabels(lab); xtickangle(35); ylim([0,1.08]); title('a   On-reference information'); legend({'Energy','Effective Fisher'},'Location','northoutside','Orientation','horizontal','FontSize',7);
nexttile; bar(reshape(T.mc_rmse_m,3,[]).'); ylabel('Localization RMSE (m)');
xticks(1:11); xticklabels(lab); xtickangle(35); set(gca,'YScale','log'); ylim([1e-3,.4]); title('b   64 paired noise trials'); legend({'0 m','0.08 m','-0.20 m'},'Location','northoutside','Orientation','horizontal','FontSize',7);
nexttile; bar([Tc.frontend_s,Tc.backend_s]*1000,'stacked'); ylabel('Kernel time (ms)');
xticks(1:11); xticklabels(lab); xtickangle(35); title('c   Repeated matrix kernels'); legend({'Compression','Matching'},'Location','northoutside','Orientation','horizontal','FontSize',7); ylim([0,1.1*max(Tc.frontend_s+Tc.backend_s)*1000]);
nexttile; semilogy(1:11,max(Tc.scene_fitted_complex_nrmse,1e-14),'o','MarkerFaceColor',colors(1,:));
ylabel('Fitted complex NRMSE'); ylim([1e-15,2]); xticks(1:11); xticklabels(lab); xtickangle(35); grid on;
title('d   101-scatterer coherent scene');
savefigs(f,out,'fig03_statistics');
clear A Ap At B H D noise Rn Z Zd Zn Zp;

%% Exact bistatic TDM acquisition on a declared 3-D sampling geometry
% 32 contiguous groups; each contains 16 samples from the original lattice.
% This preserves the true within-block spacing while limiting the ray count.
vset.tx_indices=[1,4,7,10,13,16,19,24];
vset.rx_indices=[1,8,16,24];
vset.groups=32; vset.block=16; vset.Nf=65; vset.Nfft=2048;
vset.frequency_hz=p.fc+linspace(-p.B/2,p.B/2,vset.Nf);
vset.group_starts=round(linspace(1,p.Ns-15,vset.groups));
sid=reshape((0:15).'+vset.group_starts,[],1);
us=u(sid); Ns3=numel(us);
[it,ir]=ndgrid(vset.tx_indices,vset.rx_indices); it=it(:); ir=ir(:); Nc=numel(it);
tx=repelem(p.tx(it).',Ns3); rx=repelem(p.rx(ir).',Ns3);
uy=repmat(us,Nc,1)+repelem((it-(p.slots+1)/2)*p.v/p.prf,Ns3);
tx=tx(:); rx=rx(:); uy=uy(:); Nr=numel(uy);
DR=path3(p.ref,tx,rx,uy,p.H).';
vx=(p.tx(it)+p.rx(ir))/2;
wc3=.5-.5*cos(2*pi*(vx-min(xv))/(max(xv)-min(xv))); wc3=wc3(:);
weights=repelem(wc3,Ns3); image_norm=sum(weights);
% A compact synthetic relief with coherent scatterers at distinct x,y,h.
[xs,ys]=ndgrid([-12,-6,0,6,12],[-.24,-.12,0,.12,.24]);
hs=1.2+3.8*exp(-((xs/10).^2+(ys/.20).^2));
truth=[p.ref(1)+xs(:),p.ref(2)+ys(:),hs(:)];
rng(p.seed+2); reflectivity=(.65+.7*rand(size(xs(:)))).*exp(1i*2*pi*rand(size(xs(:))));
reflectivity(13)=2.5;
xg=p.ref(1)+(-20:1:20); yg=p.ref(2)+(-.4:.01:.4); hg=-1:1/3:7;
[X,Y,Hh]=ndgrid(xg,yg,hg); vox=[X(:),Y(:),Hh(:)]; Nv=size(vox,1);
vset.x_grid_m=xg; vset.y_grid_m=yg; vset.height_grid_m=hg;
vset.snapshots=Ns3; vset.channels=Nc; vset.rays=Nr; vset.voxels=Nv;
vset.raw_complex_samples=Nr*vset.Nf;
vset.approximate_group_center_alias_period_m=p.lambda*p.R0/(2*mean(diff(u(vset.group_starts))));
vset.frequency_range_period_m=p.c/(2*(p.B/(vset.Nf-1))); vset.per_frequency_sample_snr_db=-30;
vset.seed=p.seed+3; vset.truth=truth; vset.reflectivity_real=real(reflectivity); vset.reflectivity_imag=imag(reflectivity);
vset.window='Hann in frequency and physical channel midpoint; uniform snapshot weight';
vset.reconstruction='weighted linear adjoint A^H W C^H z using exact bistatic TDM paths; no voxelwise normalization';
nu=2*pi*vset.frequency_hz(:)/p.c;
S=zeros(vset.Nf,Nr,2); S(:,:,1)=1;
clock3=tic;
for j=1:size(truth,1)
    dd=path3(truth(j,:),tx,rx,uy,p.H).'-DR;
    S(:,:,2)=S(:,:,2)+reflectivity(j)*exp(-1i*nu*dd.');
end
rng(vset.seed); eta=10^(-vset.per_frequency_sample_snr_db/20)/sqrt(2)*(randn(size(S))+1i*randn(size(S)));
Snoisy=S+eta;
volmethods={'Full BP','Raw n16 matched','Reference n16 K1','Reference n16 K4','Reference n8 K1'};
Nm=numel(volmethods); compressed=zeros(vset.Nf,Nr,2,Nm);
ener=zeros(2,Nm); prep=zeros(1,Nm);
phase_raw=exp(-1i*nu*(DR-2*p.R0).');
for m=1:Nm
    tic;
    if m==1
        lifted=Snoisy; ideal=S;
    elseif m==2
        lifted=lift3(Snoisy.*phase_raw,16,1,Ns3,Nc)./phase_raw;
        ideal=lift3(S.*phase_raw,16,1,Ns3,Nc)./phase_raw;
    elseif m==3
        lifted=lift3(Snoisy,16,1,Ns3,Nc); ideal=lift3(S,16,1,Ns3,Nc);
    elseif m==4
        lifted=lift3(Snoisy,16,4,Ns3,Nc); ideal=lift3(S,16,4,Ns3,Nc);
    else
        lifted=lift3(Snoisy,8,1,Ns3,Nc); ideal=lift3(S,8,1,Ns3,Nc);
    end
    compressed(:,:,:,m)=lifted; prep(m)=toc;
    for j=1:2, ener(j,m)=norm(reshape(ideal(:,:,j),[],1))^2/norm(reshape(S(:,:,j),[],1))^2; end
end
assert(max(ener(:))<=1+1e-9);
clear eta lifted ideal phase_raw;
fprintf('3D DATA rays=%d frequencies=%d voxels=%d, 5 shared-data reconstructions\n',Nr,vset.Nf,Nv);
% IFFT interpolation evaluates the Hann spectral matched sum. The carrier
% phase and every range coordinate both use the exact candidate path.
vol=complex(zeros(Nv,2,Nm));
wfreq=.5-.5*cos(2*pi*(0:vset.Nf-1).'/(vset.Nf-1));
df=p.B/(vset.Nf-1); dr=p.c/(2*vset.Nfft*df);
rgrid=(-vset.Nfft/2:vset.Nfft/2-1)*dr;
qfreq=-(vset.Nf-1)/2:(vset.Nf-1)/2;
fi=mod(qfreq,vset.Nfft)+1;
raybatch=64; voxelbatch=2048; bpclock=tic;
for first=1:raybatch:Nr
    jj=first:min(first+raybatch-1,Nr); nr=numel(jj);
    spec=complex(zeros(vset.Nfft,nr,2,Nm));
    spec(fi,:,:,:)=compressed(:,jj,:,:).*wfreq;
    profiles=fftshift(ifft(spec,[],1),1)*vset.Nfft/sum(wfreq);
    for a=1:voxelbatch:Nv
        ii=a:min(a+voxelbatch-1,Nv);
        dd=path3(vox(ii,:),tx(jj),rx(jj),uy(jj),p.H)-DR(jj).';
        ind=(dd/2-rgrid(1))/dr+1; i0=floor(ind); frac=ind-i0;
        assert(all(i0(:)>=1 & i0(:)<vset.Nfft),'Range interpolation support exceeded.');
        ix=i0+(0:nr-1)*vset.Nfft;
        carrier=exp(1i*2*pi/p.lambda*dd).*weights(jj).';
        for m=1:Nm
            for j=1:2
                prof=profiles(:,:,j,m);
                samp=prof(ix).*(1-frac)+prof(ix+1).*frac;
                vol(ii,j,m)=vol(ii,j,m)+sum(carrier.*samp,2);
            end
        end
    end
    if mod(first-1,raybatch*32)==0
        fprintf('3D BP %.1f%%, %.1f s\n',100*(first+nr-1)/Nr,toc(bpclock));
    end
end
bp_seconds=toc(bpclock); vol=vol/image_norm;
V=reshape(vol,[numel(xg),numel(yg),numel(hg),2,Nm]);
[~,ix0]=min(abs(xg-p.ref(1))); [~,iy0]=min(abs(yg-p.ref(2))); [~,ih0]=min(abs(hg-p.ref(3)));
vr={};
for m=1:Nm
    pt=vol(:,1,m); sc=vol(:,2,m); bf=vol(:,2,1);
    [~,ip]=max(abs(pt));
    gg=(sc'*bf)/(sc'*sc);
    [w1,~]=width3(xg,V(:,iy0,ih0,1,m));
    [w2,~]=width3(yg,squeeze(V(ix0,:,ih0,1,m)));
    [w3,~]=width3(hg,squeeze(V(ix0,iy0,:,1,m)));
    vr{end+1}=struct('method',volmethods{m},'point_energy_fraction',ener(1,m), ...
        'scene_energy_fraction',ener(2,m),'point_peak_xyz_m',vox(ip,:), ...
        'point_peak_error_xyz_m',vox(ip,:)-p.ref,'point_width_x_y_h_m',[w1,w2,w3], ...
        'point_peak_amplitude',max(abs(pt)), ...
        'scene_complex_nrmse',norm(sc-bf)/norm(bf), ...
        'scene_fitted_complex_nrmse',norm(gg*sc-bf)/norm(bf), ...
        'scene_gain_abs',abs(gg),'projection_and_lift_s',prep(m)); %#ok<SAGROW>
    fprintf('3D %s energy %.8f, sceneNRMSE %.6g\n',volmethods{m},ener(2,m),vr{end}.scene_complex_nrmse);
end
metrics.volume=struct('settings',vset,'methods',[vr{:}], ...
    'bp_shared_seconds',bp_seconds,'all_volume_seconds',toc(clock3), ...
    'interpolation_range_step_m',dr,'single_precision',false);
save(fullfile(big,'cascade_volume.mat'),'V','xg','yg','hg','truth','reflectivity','vset','p','-v7.3');

%% Publication figures: physical geometry and actual coupled volume
f=figure('Units','centimeters','Position',[1,1,18.3,13.5]); tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
nexttile; plot3([0,0],[u(1),u(end)],[p.H,p.H],'-','Color',colors(1,:)); hold on;
plot3([0,p.ref(1)],[p.ref(2),p.ref(2)],[p.H,p.ref(3)],'--','Color',colors(2,:));
scatter3(p.ref(1),p.ref(2),p.ref(3),50,colors(2,:),'filled');
xlabel('x (m)'); ylabel('y (m)'); zlabel('Height (m)');
xlim([-500,500]); ylim([-250,250]); zlim([0,5300]); view(43,16); grid on; title('a   Flight and scene geometry');
nexttile; scatter(p.tx,ones(1,24),30,colors(2,:),'filled'); hold on; scatter(p.rx,zeros(1,24),30,colors(1,:),'filled');
scatter(xv,-ones(numel(xv),1),6,colors(3,:),'filled'); yticks([-1,0,1]); yticklabels({'576 midpoints','24 receive','24 transmit'});
xlabel('Cross-track position (m)'); ylim([-1.5,1.5]); title('b   Array coordinates'); grid on;
nexttile; plot(xscan-p.ref(1),20*log10(max(abs(px),1e-6))); ylim([-45,1]); grid on;
xlabel('Cross-track offset (m)'); ylabel('Normalized amplitude (dB)'); title(sprintf('c   Full-array cut: %.3f m width',wx));
nexttile; scatter(uy(1:Ns3)-p.ref(2),ones(Ns3,1),7,colors(1,:),'filled');
xlabel('Along-track coordinate (m)'); ylim([.9,1.1]); yticks([]); grid on;
title('d   32 groups of 16 snapshots');
savefigs(f,out,'fig01_geometry');

f=figure('Units','centimeters','Position',[1,1,18.3,21]); tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
nexttile; scatter3(truth(:,1),truth(:,2)-p.ref(2),truth(:,3),40+25*abs(reflectivity),truth(:,3),'filled');
xlabel('x (m)'); ylabel('y offset (m)'); zlabel('Height (m)'); view(42,24); grid on;
title('a   25 coherent scatterers'); colorbar;
nexttile; showcloud(V(:,:,:,2,1),xg,yg-p.ref(2),hg); title('b   Full BP: -12 dB volume');
nexttile; showcloud(V(:,:,:,2,3),xg,yg-p.ref(2),hg); title('c   Reference K1: -12 dB volume');
nexttile; showplane(squeeze(V(:,:,ih0,1,1)).',xg-p.ref(1),yg-p.ref(2));
xlabel('Cross-track offset (m)'); ylabel('Along-track offset (m)'); title('d   Point response at h = 3 m');
nexttile; showplane(squeeze(V(:,iy0,:,1,1)).',xg-p.ref(1),hg-p.ref(3));
xlabel('Cross-track offset (m)'); ylabel('Height offset (m)'); title('e   Point response at y = y_0');
nexttile; showplane(squeeze(V(ix0,:,:,1,1)).',yg-p.ref(2),hg-p.ref(3));
xlabel('Along-track offset (m)'); ylabel('Height offset (m)'); title('f   Point response at x = x_0');
savefigs(f,out,'fig04_volume');

f=figure('Units','centimeters','Position',[1,1,18.3,21]); tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
for m=1:4
    nexttile; proj=squeeze(max(abs(V(:,:,:,2,m)),[],1));
    showplane(proj.',yg-p.ref(2),hg,max(abs(reshape(V(:,:,:,2,1),[],1)))); hold on;
    plot(truth(:,2)-p.ref(2),truth(:,3),'wo','MarkerSize',3,'LineWidth',.6);
    xlabel('Along-track offset (m)'); ylabel('Height (m)'); title(sprintf('%c   %s','a'+m-1,volmethods{m}));
end
nexttile; hold on;
for m=1:5
    curve=abs(squeeze(V(ix0,:,ih0,1,m))); plot(yg-p.ref(2),20*log10(max(curve,1e-6)));
end
xlim([-.2,.2]); ylim([-40,2]); xlabel('Along-track offset (m)'); ylabel('Amplitude / unit reflector (dB)'); grid on;
title('e   Absolute amplitude'); legend({'Full','Raw 16','Ref 16 / K1','Ref 16 / K4','Ref 8 / K1'},'Location','southwest','FontSize',6.5);
nexttile; bar(1:5,[vr{1}.scene_complex_nrmse,vr{2}.scene_complex_nrmse,vr{3}.scene_complex_nrmse,vr{4}.scene_complex_nrmse,vr{5}.scene_complex_nrmse]);
xticks(1:5); xticklabels({'Full','Raw 16','16 K1','16 K4','8 K1'}); ylabel('Complex image NRMSE');
title('f   Complex volume error'); grid on;
savefigs(f,out,'fig05_volume_comparison');

metrics.finished_at=datestr(now,30); metrics.elapsed_seconds=toc(total_clock);
metrics.artifacts=struct('volume_mat',fullfile(big,'cascade_volume.mat'), ...
    'figures',{{'fig01_geometry','fig02_compression','fig03_statistics','fig04_volume','fig05_volume_comparison'}});
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(metrics),'char'); fclose(fid);
fprintf('PASS: contraction, paired-noise matching, exact-path 3D reconstruction.\n');
fprintf('Completed in %.2f seconds. Source SHA256 %s\n',metrics.elapsed_seconds,source_hash);
diary off;

%% Local functions
function A=azatom(u,y,R,k)
    q=u(:)-y(:).'; dr=q.^2./(hypot(q,R)+R); A=exp(-1i*2*k*dr);
end
function Q=poly_basis(n,K)
    if n==1, Q=1; else, [Q,~]=qr(linspace(-1,1,n).'.^(0:K-1),0); end
    assert(norm(Q'*Q-eye(K),'fro')<1e-12);
end
function Z=compress1(X,Q,phase)
    n=size(Q,1); K=size(Q,2); [N,P]=size(X);
    Y=reshape(X.*phase,n,[]); Y=Q'*Y;
    Z=reshape(Y,K*N/n,P);
end
function Y=lift3(X,n,K,Ns,Nc)
    Q=poly_basis(n,K); nf=size(X,1); nscene=size(X,3);
    X=reshape(X,[nf,n,Ns/n,Nc,nscene]);
    X=permute(X,[2,1,3,4,5]); shape=size(X);
    Y=Q*(Q'*reshape(X,n,[]));
    Y=permute(reshape(Y,shape),[2,1,3,4,5]); Y=reshape(Y,[nf,Ns*Nc,nscene]);
end
function D=path3(r,tx,rx,u,H)
    % Rows: candidates; columns: actual transmit-slot/receive geometries.
    rt=(r(:,1)-tx(:).').^2+(r(:,2)-u(:).').^2+(r(:,3)-H).^2;
    rr=(r(:,1)-rx(:).').^2+(r(:,2)-u(:).').^2+(r(:,3)-H).^2;
    D=sqrt(rt)+sqrt(rr);
end
function [w,ip]=width3(x,p)
    x=x(:); a=20*log10(max(abs(p(:))/max(abs(p(:))),realmin)); [~,ip]=max(a);
    il=ip; while il>1 && a(il)>=-3, il=il-1; end
    ir=ip; while ir<numel(a) && a(ir)>=-3, ir=ir+1; end
    if il==ip || ir==ip || a(il)>=-3 || a(ir)>=-3, w=NaN; return; end
    xl=x(il)+(-3-a(il))*(x(il+1)-x(il))/(a(il+1)-a(il));
    xr=x(ir-1)+(-3-a(ir-1))*(x(ir)-x(ir-1))/(a(ir)-a(ir-1)); w=xr-xl;
end
function ok=pair_resolved(y,a,ref,sep)
    y=y(:); a=a(:);
    pk=find(a(2:end-1)>a(1:end-2) & a(2:end-1)>=a(3:end))+1;
    ids=zeros(1,2); target=ref+[-.5,.5]*sep;
    for j=1:2
        pp=pk(abs(y(pk)-target(j))<=.012 & a(pk)>=max(a)*10^(-10/20));
        if isempty(pp), ok=false; return; end
        [~,i]=max(a(pp)); ids(j)=pp(i);
    end
    ok=ids(1)<ids(2) && min(a(ids(1):ids(2)))<=min(a(ids))*10^(-3/20);
end
function y=sinc0(x)
    y=ones(size(x)); ii=x~=0; y(ii)=sin(pi*x(ii))./(pi*x(ii));
end
function [x,a]=bisect_hann
    lo=.1; hi=.99;
    for j=1:70
        x=(lo+hi)/2; a=sinc0(x)/(1-x*x);
        if a>10^(-3/20), lo=x; else, hi=x; end
    end
end
function savefigs(f,out,name)
    exportgraphics(f,fullfile(out,[name,'.png']),'Resolution',300);
    exportgraphics(f,fullfile(out,[name,'.pdf']),'ContentType','vector'); close(f);
end
function showplane(a,x,y,reference)
    if nargin<4, reference=max(abs(a(:))); end
    a=20*log10(max(abs(a)/reference,1e-6));
    imagesc(x,y,a); axis xy; caxis([-35,0]); colormap(gca,parula(256)); cb=colorbar; ylabel(cb,'dB');
end
function showcloud(A,x,y,h)
    a=abs(A)/max(abs(A(:))); [X,Y,H]=ndgrid(x,y,h); ids=find(a>=10^(-12/20));
    if numel(ids)>12000, ids=ids(round(linspace(1,numel(ids),12000))); end
    scatter3(X(ids),Y(ids),H(ids),8,20*log10(a(ids)),'filled');
    xlabel('x (m)'); ylabel('y offset (m)'); zlabel('Height (m)');
    caxis([-12,0]); colormap(gca,parula(256)); colorbar; view(42,24); grid on;
end
