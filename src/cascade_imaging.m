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
    kinds={'Raw-proxy','Raw-matched','Ref-K1','Ref-K2','Ref-K4'};
    ranks=[1,1,1,2,4];
    for j=1:5
        methods(end+1)=struct('name',sprintf('%s/n%d',kinds{j},n), ...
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
    title(sprintf('%c   %d-cycle blocks','a'+j-1,j*8));
    legend({methods(ids).name},'Location','southwest','FontSize',6.5); style_methods(ax,ids);
end
ax=nexttile; plot(yp-p.ref(2),EW([4,5,6,9,10,11],:).'); style_methods(ax,[4,5,6,9,10,11]); hold on;
yline(.9,'k--','0.9','HandleVisibility','off'); ylim([0,1.03]); grid on;
fieldrows={};
for mi=[4,5,6,9,10,11]
    cc=find(yp==p.ref(2)); lo=cc; hi=cc;
    while lo>1 && EW(mi,lo-1)>=.9, lo=lo-1; end
    while hi<numel(yp) && EW(mi,hi+1)>=.9, hi=hi+1; end
    fieldrows{end+1}=struct('method',methods(mi).name,'threshold',.9, ...
        'connected_left_m',yp(lo)-p.ref(2),'connected_right_m',yp(hi)-p.ref(2), ...
        'left_censored',lo==1,'right_censored',hi==numel(yp),'probe_step_m',1); %#ok<SAGROW>
end
metrics.energy_field=[fieldrows{:}]; writetable(struct2table([fieldrows{:}]),fullfile(out,'energy_field.csv'));
xlabel('Offset from fixed reference (m)'); ylabel('Retained energy'); title('c   Spatial validity of compression');
legend({methods([4,5,6,9,10,11]).name},'Location','south','NumColumns',2,'FontSize',6.5);
nexttile; plot(z,20*log10(max(abs(F)/max(abs(F)),1e-6)),'Color',colors(2,:)); hold on;
yline(-3,':','Color',[.4,.4,.4]); xlim([-.8,.8]); ylim([-25,1]); grid on;
xlabel('Offset / block length'); ylabel('Normalized amplitude (dB)'); title('d   Presum + center proxy: \kappa = 2');
text(-.73,-20,sprintf('Connected width = %.6f L_n',analytic_width));

savefigs(f,out,'fig02_compression');

f=figure('Units','centimeters','Position',[1,1,18.3,14.5]); tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
mid=1:3:height(T); lab={methods.name};
nexttile; semilogy(1:11,T.energy_fraction(mid),'o-',1:11,T.fisher_fraction(mid),'s--'); ylabel('Fraction of full data'); grid on;
xticks(1:11); xticklabels(lab); xtickangle(35); ylim([1e-3,1.3]); yticks(10.^(-3:0)); title('a   On-reference information'); legend({'Energy','Effective Fisher'},'Location','northoutside','Orientation','horizontal','FontSize',7);
nexttile; bar(reshape(T.mc_rmse_m,3,[]).'); ylabel('Localization RMSE (m)');
xticks(1:11); xticklabels(lab); xtickangle(35); set(gca,'YScale','log'); ylim([1e-3,.4]); yticks(10.^(-3:-1)); title('b   64 paired noise trials'); legend({'0 m','0.08 m','-0.20 m'},'Location','northoutside','Orientation','horizontal','FontSize',7);
nexttile; semilogy(1:11,Tc.frontend_s*1000,'o-',1:11,Tc.backend_s*1000,'s--'); ylabel('Kernel time (ms)'); grid on;
xticks(1:11); xticklabels(lab); xtickangle(35); title('c   Repeated matrix kernels'); legend({'Compression','Matching'},'Location','northoutside','Orientation','horizontal','FontSize',7); ylim([max(realmin,min([Tc.frontend_s;Tc.backend_s])*500),max([Tc.frontend_s;Tc.backend_s])*2000]);
nexttile; hold on; for m=1:11, [cc,~]=method_style(1:11,m); plot(m,Tc.scene_fitted_complex_nrmse(m),'o','Color',cc,'MarkerFaceColor',cc); end
set(gca,'YScale','log'); ylabel('Fitted complex NRMSE'); ylim([1e-17,2]); yticks(10.^(-16:4:0)); xticks(1:11); xticklabels(lab); xtickangle(35); grid on;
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
volmethods={'Full','Raw-matched/n16','Ref-K1/n16','Ref-K4/n16','Ref-K1/n8'};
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
title('d   32 groups of 16 cycles');
savefigs(f,out,'fig01_geometry');

f=figure('Units','centimeters','Position',[1,1,18.3,21]); tiledlayout(3,2,'TileSpacing','compact','Padding','compact');
nexttile; scatter3(truth(:,1),truth(:,2)-p.ref(2),truth(:,3),40+25*abs(reflectivity),truth(:,3),'filled');
xlabel('x (m)'); ylabel('y offset (m)'); zlabel('Height (m)'); view(42,24); grid on;
title('a   25 coherent scatterers'); colorbar;
nexttile; showcloud(V(:,:,:,2,1),xg,yg-p.ref(2),hg); title('b   Full BP: -12 dB volume');
nexttile; showcloud(V(:,:,:,2,3),xg,yg-p.ref(2),hg); title('c   Ref-K1/n16: -12 dB volume');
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
    curve=abs(squeeze(V(ix0,:,ih0,1,m))); [cc,ss]=method_style([1,8,9,11,4],m); plot(yg-p.ref(2),20*log10(max(curve,1e-6)),'Color',cc,'LineStyle',ss);
end
xlim([-.2,.2]); ylim([-40,2]); xlabel('Along-track offset (m)'); ylabel('Amplitude / unit reflector (dB)'); grid on;
title('e   Absolute amplitude'); legend({'Full','Raw-matched/n16','Ref-K1/n16','Ref-K4/n16','Ref-K1/n8'},'Location','southwest','FontSize',6.5);
nexttile; hold on; for m=2:5, [cc,~]=method_style([1,8,9,11,4],m); plot(m,vr{m}.scene_complex_nrmse,'o','Color',cc,'MarkerFaceColor',cc); end
set(gca,'YScale','log');
xlim([.5,5.5]); ylim([1e-11,2]); text(1,2e-11,'0 (reference)','Rotation',90,'FontSize',7);
xticks(1:5); xticklabels({'Full','Raw-matched/n16','Ref-K1/n16','Ref-K4/n16','Ref-K1/n8'}); xtickangle(25); ylabel('Complex image NRMSE');
title('f   Complex volume error'); grid on;
savefigs(f,out,'fig05_volume_comparison');

%% Design guarantee and threshold-independent volume cuts
metrics.design=design_experiments(p,out);
f=figure('Units','centimeters','Position',[1,1,18.3,14.5]); tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
coords={xg-p.ref(1),yg-p.ref(2),hg-p.ref(3)};
axislabels={'Cross-track offset (m)','Along-track offset (m)','Height offset (m)'};
for d=1:3
    nexttile; hold on;
    for m=1:5
        if d==1, cut=V(:,iy0,ih0,1,m); elseif d==2, cut=squeeze(V(ix0,:,ih0,1,m)); else, cut=squeeze(V(ix0,iy0,:,1,m)); end
        [cc,ss]=method_style([1,8,9,11,4],m);
        plot(coords{d},20*log10(max(abs(cut),1e-7)),'Color',cc,'LineStyle',ss);
    end
    xlabel(axislabels{d}); ylabel('Amplitude / unit reflector (dB)'); grid on; ylim([-60,5]);
    title(sprintf('%c   Point-response cut','a'+d-1));
end
legend({'Full','Raw-matched/n16','Ref-K1/n16','Ref-K4/n16','Ref-K1/n8'},'Location','southwest','FontSize',6.5);
thresholds=[-6,-9,-12,-15,-18,-24]; retained=zeros(6,5); occupied=retained;
for m=1:5
    vv=abs(V(:,:,:,2,m)); vv=vv(:); pp=vv.^2;
    for q=1:6, mask=vv>=max(vv)*10^(thresholds(q)/20); retained(q,m)=sum(pp(mask))/sum(pp); occupied(q,m)=mean(mask); end
end
nexttile; plot(thresholds,retained,'o-'); style_methods(gca,[1,8,9,11,4]); grid on;
xlabel('Display threshold (dB / own peak)'); ylabel('Retained image power'); title('d   Display-threshold sensitivity');
metrics.volume.display_thresholds=struct('threshold_db',thresholds,'retained_power',retained,'voxel_fraction',occupied,'affects_metrics',false);
savefigs(f,out,'fig06_volume_cuts');

metrics.advanced=advanced_experiments(p,out,big);
metrics.finished_at=datestr(now,30); metrics.elapsed_seconds=toc(total_clock);
metrics.artifacts=struct('volume_mat',fullfile(big,'cascade_volume.mat'), ...
    'figures',{{'fig01_geometry','fig02_compression','fig03_statistics','fig04_volume','fig05_volume_comparison','fig06_volume_cuts','fig07_design','fig08_advanced_baselines','fig09_error_coupling','fig10_alias_suppression','fig11_distributed'}});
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

function style_methods(ax,ids)
    h=findobj(ax,'Type','line'); h=flipud(h);
    for ii=1:min(numel(h),numel(ids)), [cc,ss]=method_style(ids,ii); set(h(ii),'Color',cc,'LineStyle',ss); end
end
function [cc,ss]=method_style(ids,ii)
    palette=[.10,.24,.40;.80,.28,.22;.56,.25,.58;.12,.57,.53;.91,.61,.16;.32,.62,.82];
    idx=ids(ii); if idx==1, typ=1; else, typ=2+mod(idx-2,5); end
    cc=palette(typ,:); if idx>=7, ss='--'; else, ss='-'; end
end

function result=design_experiments(p,out)
    % Uniform guarantee on a same-slant-range along-track ROI, not arbitrary 3-D.
    epsLoss=.1; halfwidth=[.5,5,20,40]; blocks=[4,8,16,32,64]; rows={};
    U=(p.Ns-1)*p.dy/2; ns=p.Ns; u=p.ref(2)+((0:ns-1).'-(ns-1)/2)*p.dy;
    k=2*pi/p.lambda; ref=azatom(u,p.ref(2),p.R0,k);
    for iy=1:numel(halfwidth)
        Y=halfwidth(iy); omega=4*pi*p.dy*Y/(p.lambda*p.R0);
        beta=12*pi*p.dy^2*Y*(U+Y)/(p.lambda*p.R0^3);
        probes=p.ref(2)+linspace(-Y,Y,81); A=azatom(u,probes,p.R0,k);
        for n=blocks
            T=(n-1)/2; curvature=beta*T*T/2; bound=1; K=n;
            for q=1:n-1
                rem=exp(q*log(max(omega*T,realmin))-gammaln(q+1))+curvature;
                if rem<=sqrt(epsLoss), K=q; bound=rem^2; break; end
            end
            if K==n, bound=0; end
            Q=poly_basis(n,K); N=n*floor(ns/n);
            Z=compress1(A(1:N,:),Q,conj(ref(1:N)));
            % Uncompressed tail is counted and preserves its original energy.
            energy=(sum(abs(Z).^2,1)+sum(abs(A(N+1:end,:)).^2,1))/ns;
            assert(min(energy)>=1-bound-2e-10,'Analytic compression guarantee failed');
            rows{end+1}=struct('half_fov_m',Y,'block_cycles',n,'basis_count',K, ...
                'max_polynomial_degree',K-1,'allowed_loss',epsLoss,'omega_bound',omega, ...
                'curvature_bound',beta,'guaranteed_energy',1-bound, ...
                'minimum_probe_energy',min(energy),'coefficient_fraction',(N*K/n+ns-N)/ns, ...
                'linear_K1_sufficient_n',floor(sqrt(1+12*epsLoss/omega^2))); %#ok<AGROW>
        end
    end
    rows=[rows{:}]; tab=struct2table(rows); writetable(tab,fullfile(out,'design_guarantees.csv'));
    optimal=cell(1,numel(halfwidth));
    for iy=1:numel(halfwidth)
        sel=find(tab.half_fov_m==halfwidth(iy)); [~,j]=min(tab.coefficient_fraction(sel)); optimal{iy}=rows(sel(j)); %#ok<AGROW>
    end
    result=struct('scope','Exact spherical along-track ROI at common R0; uniform derivative bounds', ...
        'loss_limit',epsLoss,'probe_count',81,'designs',rows,'selected',[optimal{:}]);
    f=figure('Units','centimeters','Position',[1,1,18.3,10]); tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
    nexttile; hold on;
    for iy=1:numel(halfwidth), sel=tab.half_fov_m==halfwidth(iy); plot(tab.block_cycles(sel),tab.basis_count(sel),'o-'); end
    xlabel('Block size n (cycles)'); ylabel('Sufficient basis count K'); grid on;
    legend(compose('Y = %g m',halfwidth),'Location','northwest','FontSize',7); title('a   Uniform loss guarantee <= 0.1');
    nexttile; plot(1:height(tab),tab.guaranteed_energy,'o',1:height(tab),tab.minimum_probe_energy,'x'); hold on;
    yline(.9,'k--','HandleVisibility','off'); ylim([.89,1.01]); grid on;
    xlabel('Design index (Y then n)'); ylabel('Retained energy'); legend({'Guaranteed lower bound','Minimum over 81 probes'},'Location','southwest','FontSize',7);
    title('b   Independent exact-path verification'); savefigs(f,out,'fig07_design');
end

function metrics=advanced_experiments(p,out,big)
% Shared-data 1-D baselines, physical error coupling, and distributed reflectivity.
% All auxiliary functions are local to the final main script.
clock_all=tic; rng(p.seed+100);
N=1024; n=32; K=4; u=p.ref(2)+((0:N-1)'-(N-1)/2)*p.dy;
y=p.ref(2)+(-40:.1:40); train=p.ref(2)+(-40:2:40);
A=adv_atom(u,y,p.R0,p.lambda); At=adv_atom(u,train,p.R0,p.lambda);
% Held-out spatial offsets; training dictionary contains none of these positions.
truth=p.ref(2)+[-27.33,.73,23.13]; T=adv_atom(u,truth,p.R0,p.lambda);
scene=T*[1;.7*exp(.8i);.5*exp(-1.2i)];
full=A'*scene/N; M=64; sigma=10^(15/20); noise=sigma/sqrt(2)*(randn(N,M)+1i*randn(N,M));
ref=adv_atom(u,p.ref(2),p.R0,p.lambda); nb=N/n;
% A separate pilot acquisition: one sample at every block center; not free data.
pilot_clock=tic; pilot_idx=round((.5:1:nb)*n); pilot=scene(pilot_idx)+sigma/sqrt(2)*(randn(nb,1)+1i*randn(nb,1));
centers=p.ref(2)+[-30,0,30]; pilot_score=abs(adv_atom(u(pilot_idx),centers,p.R0,p.lambda)'*pilot).^2;
adaptive_ranks=2+2*(pilot_score>.35*max(pilot_score))+2*(pilot_score>.75*max(pilot_score)); pilot_selection_s=toc(pilot_clock);
methods={'Full','Poly-K4','Doppler-K4','SVD-K4','MultiRef-K4','Pilot-adaptive','FIR-decim8'};
Qs=cell(1,numel(methods)); setup=zeros(size(methods)); fractions=ones(size(methods));
for m=2:6
    tic; qs=cell(nb,1);
    for b=1:nb
        ii=(b-1)*n+(1:n); ph=ref(ii); t=linspace(-1,1,n)';
        if m==2
            [q,~]=qr(t.^(0:K-1),0); q=ph.*q;
        elseif m==3
            % Block DFT filter bank and one coefficient per retained bin/block.
            bins=[-1.5,-.5,.5,1.5]; q=ph.*exp(1i*2*pi*(0:n-1)'*bins/n)/sqrt(n);
        elseif m==4
            [q,~,~]=svd(At(ii,:),'econ'); q=q(:,1:K);
        else
            q=[];
            for r=1:3
                base_ranks=[1,2,1]; kr=base_ranks(r); if m==6, kr=adaptive_ranks(r); end
                [pol,~]=qr(t.^(0:kr-1),0);
                q=[q,adv_atom(u(ii),centers(r),p.R0,p.lambda).*pol]; %#ok<AGROW>
            end
            [q,rr]=qr(q,0); keep=abs(diag(rr))>1e-10; q=q(:,keep);
        end
        assert(norm(q'*q-eye(size(q,2)),'fro')<1e-10);
        qs{b}=q;
    end
    Qs{m}=qs; setup(m)=toc; fractions(m)=sum(cellfun(@(q)size(q,2),qs))/N;
end
% Overlapping anti-alias FIR followed by 8:1 decimation; correlated outputs
% are whitened before matched filtering. Fixed geometry-only filter design.
tic; decimation=8; taps=65; tf=(-(taps-1)/2:(taps-1)/2); cutoff=.05;
h=2*cutoff*sinc0(2*cutoff*tf).*(.5+.5*cos(2*pi*tf/(taps-1))); h=h/sum(h);
centers_fir=(decimation/2):decimation:N; F=sparse(numel(centers_fir),N);
for j=1:numel(centers_fir)
    ids=centers_fir(j)+tf; valid=ids>=1 & ids<=N;
    F(j,ids(valid))=h(valid);
end
G=double(F*F'); G=G(:,:)+zeros(size(G)); L=chol(G,'lower'); Qs{7}=struct('F',F,'L',L,'phase',conj(ref));
Cwhite=L\(F.*conj(ref).');
assert(norm(Cwhite*Cwhite'-eye(size(Cwhite,1)),'fro')<1e-10);
setup(7)=toc; fractions(7)=size(F,1)/N;
faxis=linspace(0,.5,4097); response=abs(h*exp(-1i*2*pi*tf(:)*faxis));
firsettings=struct('taps',taps,'decimation',decimation,'cutoff_cycles_per_sample',cutoff, ...
    'window','symmetric Hann','boundary','zero extension; first output centered at sample 4', ...
    'passband_evaluation_cycles_per_sample',.035,'stopband_evaluation_cycles_per_sample',1/(2*decimation), ...
    'passband_deviation_db',max(abs(20*log10(response(faxis<=.035)))), ...
    'stopband_max_db',20*log10(max(response(faxis>=1/(2*decimation)))), ...
    'noise_covariance_rcond',rcond(G),'noise_covariance','sigma^2 F F^H', ...
    'whitening','Cholesky solve applied to data and templates; included in application cost', ...
    'filter_coefficients',h);
rows={}; energy=zeros(numel(methods),numel(y)); images=zeros(numel(y),numel(methods));
for m=1:numel(methods)
    tic; B=adv_project(A,Qs{m},n); template_s=toc;
    normB=sum(abs(B).^2,1); energy(m,:)=normB/N;
    Z=adv_project(T,Qs{m},n); Zn=adv_project(noise,Qs{m},n);
    estimate=(B'*Z)./sqrt(normB(:)); noise_image=(B'*Zn)./sqrt(normB(:));
    err=zeros(3,M);
    for j=1:3, [~,ix]=max(abs(estimate(:,j)+noise_image),[],1); err(j,:)=y(ix)-truth(j); end
    ts=zeros(1,5); ti=ts;
    for rep=1:6
        tic; zscene=adv_project(scene,Qs{m},n); sf=toc;
        tic; im=B'*zscene/N; sb=toc;
        if rep>1,ts(rep-1)=sf;ti(rep-1)=sb;end
    end
    images(:,m)=im; pilot_count=nb*(m==6);
    mask=energy(m,:)>=.9; [left,right]=adv_connected_field(y-p.ref(2),mask);
    rows{end+1}=struct('method',methods{m},'science_coefficient_fraction',fractions(m), ...
        'pilot_coefficients',pilot_count,'total_coefficients',round(fractions(m)*N)+pilot_count, ...
        'total_fraction_including_pilot',fractions(m)+pilot_count/N, ...
        'pilot_selection_s',pilot_selection_s*(m==6),'setup_s',setup(m),'template_s',template_s,'frontend_s',median(ts),'backend_s',median(ti), ...
        'complex_nrmse',norm(im-full)/norm(full),'min_energy',min(energy(m,:)), ...
        'field90_left_m',left,'field90_right_m',right,'field90_width_m',right-left, ...
        'field_left_censored',left==y(1)-p.ref(2),'field_right_censored',right==y(end)-p.ref(2), ...
        'mean_rmse_m',sqrt(mean(err(:).^2)),'rmse_per_target_m',sqrt(mean(err.^2,2)).'); %#ok<AGROW>
end
% FFBP is a different computational strategy: leaf images and recursive fusion.
% It reads all raw samples; no claimed measurement compression is assigned.
ffgrid=y; tic; plan=adv_ffbp_plan(u,ffgrid,p.R0,p.lambda,64); ffsetup=toc;
fftimes=zeros(1,5);
for rep=1:6,tic;ffimage=adv_ffbp_apply(plan,scene)/N;tt=toc;if rep>1,fftimes(rep-1)=tt;end,end
ffT=adv_ffbp_apply(plan,T)/N; ffNoise=adv_ffbp_apply(plan,noise)/N;
err=zeros(3,M);for j=1:3,[~,ix]=max(abs(ffT(:,j)+ffNoise),[],1);err(j,:)=y(ix)-truth(j);end
ffProbe=adv_ffbp_apply(plan,A)/N; fullProbe=A'*A/N;
ffProbeError=sqrt(sum(abs(ffProbe-fullProbe).^2,1))./sqrt(sum(abs(fullProbe).^2,1));
[ffleft,ffright]=adv_connected_field(y-p.ref(2),ffProbeError<=.1);
ff=struct('method','FFBP-1D','raw_input_fraction',1,'setup_s',ffsetup, ...
    'apply_s',median(fftimes),'complex_nrmse',norm(ffimage-full)/norm(full), ...
    'rmse_per_target_m',sqrt(mean(err.^2,2)).','mean_rmse_m',sqrt(mean(err(:).^2)), ...
    'leaf_image_coefficients',sum(cellfun(@(l)numel(l.grid),plan.leaves)), ...
    'field_error_threshold',.1,'field_error_definition','Point-image complex NRMSE <= 0.1; differs from measurement energy threshold', ...
    'field_left_m',ffleft,'field_right_m',ffright,'field_left_censored',ffleft==y(1)-p.ref(2), ...
    'field_right_censored',ffright==y(end)-p.ref(2),'max_probe_nrmse',max(ffProbeError), ...
    'leaf_samples',64,'interpolation_oversampling',16,'levels',numel(plan.levels),'meaning','1-D subaperture images with phase-referenced linear interpolation and recursive coherent merging; full raw input retained');
rowArray=[rows{:}];
metrics=struct('settings',struct('N',N,'block',n,'rank',K,'span_m',u(end)-u(1), ...
    'roi_m',[-40,40],'image_step_m',.1,'training_step_m',2,'truth_offsets_m',truth-p.ref(2), ...
    'shared_noise_trials',M,'single_sample_snr_db',-15,'pilot_samples',nb, ...
    'pilot_selection_seconds',pilot_selection_s,'pilot_selected_ranks',adaptive_ranks.','pilot_selection_is_conditioned_for_mc',true), ...
    'baselines',[rows{:}],'ffbp',ff,'fir',firsettings);
writetable(struct2table([rows{:}]),fullfile(out,'advanced_baselines.csv'));
writetable(table((y-p.ref(2))',energy','VariableNames',{'offset_m','energy_by_method'}),fullfile(out,'advanced_field.csv'));
% Physical multi-channel/frequency error comparison.
metrics.error_coupling=adv_errors(p,out);
metrics.distributed=adv_distributed(p,u,A,Qs,n,out);
metrics.alias=adv_alias(p,out);
fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,15]);tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
cc=[.10,.24,.40;.32,.62,.82;.80,.28,.22;.56,.25,.58;.91,.61,.16;.12,.57,.53;.45,.32,.17;.35,.35,.35];nexttile;hold on;for m=1:numel(methods),plot(y-p.ref(2),energy(m,:),'Color',cc(m,:));end
yline(.9,'k--','0.9','HandleVisibility','off');ylim([0,1.03]);grid on;xlabel('Along-track offset (m)');ylabel('Retained energy');title('a  Shared-input subspace comparison');legend(methods,'Location','south','NumColumns',2,'FontSize',6);
nexttile;hold on;for m=[1,2,4,5,6,7],plot(y-p.ref(2),20*log10(max(abs(images(:,m))/max(abs(full)),1e-5)),'Color',cc(m,:));end
plot(y-p.ref(2),20*log10(max(abs(ffimage)/max(abs(full)),1e-5)),'--','Color',cc(8,:));ylim([-50,3]);grid on;xlabel('Along-track offset (m)');ylabel('Amplitude / full peak (dB)');title('b  Held-out coherent targets');
nexttile;hold on;values=[rowArray.complex_nrmse,ff.complex_nrmse];for m=2:8,plot(m,values(m),'o','Color',cc(m,:));end
set(gca,'YScale','log');text(.03,.05,'Full: exactly zero','Units','normalized','FontSize',7);xlim([.5,8.5]);xticks(1:8);xticklabels([methods,{'FFBP-1D'}]);xtickangle(30);grid on;ylabel('Complex image NRMSE');title('c  No fitted gain');
nexttile;hold on;values=1000*[[rowArray.frontend_s]+[rowArray.backend_s],ff.apply_s];for m=1:8,plot(m,values(m),'o','Color',cc(m,:));end
set(gca,'YScale','log');xticks(1:8);xticklabels([methods,{'FFBP-1D'}]);xtickangle(30);grid on;ylabel('Warm application time (ms)');title('d  Warm application time');
adv_savefig(fig,out,'fig08_advanced_baselines');
fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,10]);tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
dr=metrics.distributed.results;
scene_labels={'Smooth','Clutter','Mask','Two-path','Strong+mask'};
nexttile;hold on;values=reshape([dr.complex_nrmse],5,numel(methods));for m=2:numel(methods),plot(1:5,values(:,m),'o-','Color',cc(m,:));end
set(gca,'YScale','log');text(.03,.05,'Full: exactly zero','Units','normalized','FontSize',7);xticks(1:5);xticklabels(scene_labels);xtickangle(30);grid on;ylabel('Complex image NRMSE');title('a  Distributed-scene distortion');
legend(methods(2:end),'Location','northoutside','NumColumns',3,'FontSize',6);
nexttile;hold on;values=reshape([dr.scnr_change_db],5,numel(methods));for m=1:numel(methods),plot(1:5,values(:,m),'o-','Color',cc(m,:));end
xticks(1:5);xticklabels(scene_labels);xtickangle(30);grid on;ylabel('Output ratio change (dB)');title('b  Target / background + noise');
adv_savefig(fig,out,'fig11_distributed');
metrics.elapsed_s=toc(clock_all);
fid=fopen(fullfile(out,'advanced_metrics.json'),'w');fprintf(fid,'%s\n',jsonencode(metrics,'PrettyPrint',true));fclose(fid);
save(fullfile(big,'advanced_scene.mat'),'u','y','images','ffimage','energy','metrics');
fprintf('ADVANCED_COMPLETE %.2f seconds, polynomial NRMSE %.4g, SVD %.4g, FFBP %.4g\n',metrics.elapsed_s,rows{2}.complex_nrmse,rows{4}.complex_nrmse,ff.complex_nrmse);
end

function A=adv_atom(u,y,R,lambda)
    d=u(:)-y(:)';A=exp(-1i*4*pi/lambda*(d.^2./(hypot(d,R)+R)));
end
function Z=adv_project(X,qs,n)
    if isempty(qs),Z=X;return;end
    if isstruct(qs),Z=qs.L\(qs.F*(qs.phase.*X));return;end
    Z=cell(numel(qs),1);for b=1:numel(qs),ii=(b-1)*n+(1:n);Z{b}=qs{b}'*X(ii,:);end;Z=vertcat(Z{:});
end
function [a,b]=adv_connected_field(x,mask)
    [~,i]=min(abs(x));if ~mask(i),a=NaN;b=NaN;return;end
    l=i;r=i;while l>1&&mask(l-1),l=l-1;end;while r<numel(x)&&mask(r+1),r=r+1;end;a=x(l);b=x(r);
end
function plan=adv_ffbp_plan(u,y,R,lambda,leafN)
    nleaf=numel(u)/leafN;leaves=cell(1,nleaf);nodes=cell(1,nleaf);
    for j=1:nleaf
        ii=(j-1)*leafN+(1:leafN);uc=mean(u(ii));L=u(ii(end))-u(ii(1));
        step=lambda*R/(16*L);ng=max(5,ceil((y(end)-y(1))/step)+1);g=linspace(y(1),y(end),ng);
        ref=conj(adv_atom(uc,g,R,lambda)).';
        leaves{j}=struct('ii',ii,'grid',g,'kernel',conj(ref).*adv_atom(u(ii),g,R,lambda)');
        nodes{j}=struct('grid',g,'center',uc,'lo',u(ii(1)),'hi',u(ii(end)));
    end
    plan=struct('leaves',{leaves},'levels',{{}},'final_phase',[]);
    while numel(nodes)>1
        parents=cell(1,numel(nodes)/2);level=cell(size(parents));
        for j=1:numel(parents)
            l=nodes{2*j-1};r=nodes{2*j};uc=(l.lo+r.hi)/2;L=r.hi-l.lo;
            if numel(parents)==1,g=y;else,ng=max(5,ceil((y(end)-y(1))/(lambda*R/(16*L)))+1);g=linspace(y(1),y(end),ng);end
            ref=conj(adv_atom(uc,g,R,lambda)).';
            wl=interp1(l.grid,eye(numel(l.grid)),g,'linear');wr=interp1(r.grid,eye(numel(r.grid)),g,'linear');
            pl=conj(adv_atom(l.center,g,R,lambda)).';pr=conj(adv_atom(r.center,g,R,lambda)).';
            level{j}=struct('left',conj(ref).*pl.*wl,'right',conj(ref).*pr.*wr);
            parents{j}=struct('grid',g,'center',uc,'lo',l.lo,'hi',r.hi);
        end
        plan.levels{end+1}=level;nodes=parents;
    end
    plan.final_phase=conj(adv_atom(nodes{1}.center,y,R,lambda)).';
end
function I=adv_ffbp_apply(plan,d)
    v=cell(size(plan.leaves));for j=1:numel(v),l=plan.leaves{j};v{j}=l.kernel*d(l.ii,:);end
    for k=1:numel(plan.levels),lev=plan.levels{k};w=cell(size(lev));for j=1:numel(w),w{j}=lev{j}.left*v{2*j-1}+lev{j}.right*v{2*j};end;v=w;end
    I=plan.final_phase.*v{1};
end
function m=adv_errors(p,out)
    rng(p.seed+101);n=16;ng=8;ns=n*ng;nc=4;nf=9;
    starts=round(linspace(1,p.Ns-n+1,ng));sid=reshape(starts+(0:n-1)',[],1);
    us=p.ref(2)+(sid-(p.Ns+1)/2)*p.dy;it=[1,8,16,24];ir=[1,8,16,24];
    u=repmat(us,nc,1)+repelem((it'-(p.slots+1)/2)*p.v/p.prf,ns);
    tx=repelem(p.tx(it)',ns);rx=repelem(p.rx(ir)',ns);
    f=p.fc+linspace(-p.B/2,p.B/2,nf);nu=f-p.fc;
    yg=p.ref(2)+(-.5:.005:.5);xyz=[repmat(p.ref(1),numel(yg),1),yg(:),repmat(p.ref(3),numel(yg),1)];
    Dr=adv_path(p.ref,tx,rx,u,p.H);D=adv_path(xyz,tx,rx,u,p.H);
    A=reshape(exp(-1i*2*pi/p.c*reshape(D-Dr,ns*nc,1,[]).*reshape(f,1,nf,1)),ns*nc*nf,[]);
    target=p.ref+[0,.15,0];dt=adv_path(target,tx,rx,u,p.H);
    ideal=reshape(exp(-1i*2*pi/p.c*(dt-Dr).*f),[],1);
    % Perturbations act in raw measurements before all compression operators.
    cg=(1+.08*randn(nc,1)).*exp(1i*.20*randn(nc,1));gain=repmat(repelem(cg,ns),nf,1);
    freeze=repmat(us,nc,1);dm=adv_path(target,tx,rx,freeze,p.H)-dt;
    mot=reshape(exp(-1i*2*pi/p.c*dm.*f),[],1);
    dz=.0002*sin(2*pi*(u-min(u))/(max(u)-min(u)))+.0001*cos(6*pi*(u-min(u))/(max(u)-min(u)));
    dp=adv_path(target,tx,rx,u,p.H+dz)-dt;traj=reshape(exp(-1i*2*pi/p.c*dp.*f),[],1);
    residual=.10*sin(2*pi*(u-min(u))/(max(u)-min(u)));
    range=reshape(exp(-1i*4*pi/p.c*residual.*nu),[],1);
    perturb=[ones(size(ideal)),gain,mot,traj,range,gain.*mot.*traj.*range];
    names={'Ideal','Channel','TDM-freeze','Trajectory','Range-residual','All'};
    noise=.1/sqrt(2)*(randn(size(ideal))+1i*randn(size(ideal)));data=ideal.*perturb+noise;
    types={'Full','Ref-K1','Ref-K4'};rows={};curves=zeros(numel(yg),numel(types),6);
    for j=1:3
        if j==1,q=[];else,kr=1;if j==3,kr=4;end;[q0,~]=qr(linspace(-1,1,n)'.^(0:kr-1),0);q=repmat({q0},numel(ideal)/n,1);end
        B=adv_project(A,q,n);im=B'*adv_project(data,q,n)/numel(ideal); fullPert=A'*data/numel(ideal);base=fullPert(:,1);
        curves(:,j,:)=reshape(im,numel(yg),1,6);
        coupling=im(:,6)-im(:,1)-sum(im(:,2:5)-im(:,1),2);
        for e=1:6
            [~,ix]=max(abs(im(:,e)));rows{end+1}=struct('method',types{j},'error_case',names{e}, ...
                'nrmse_vs_ideal_full',norm(im(:,e)-base)/norm(base), ...
                'error_increment_vs_own_ideal',norm(im(:,e)-im(:,1))/norm(im(:,1)), ...
                'extra_nrmse_vs_same_perturbed_full',norm(im(:,e)-fullPert(:,e))/norm(fullPert(:,e)), ...
                'peak_error_m',yg(ix)-target(2),'peak_amplitude',max(abs(im(:,e))), ...
                'nonadditive_coupling_nrmse',norm(coupling)/norm(im(:,1))); %#ok<AGROW>
        end
    end
    m=struct('settings',struct('snapshots',ns,'channels',nc,'frequencies',nf, ...
        'channel_amplitude_std',.08,'channel_phase_std_rad',.20, ...
        'trajectory_vertical_components_m',[.0002,.0001],'range_residual_amplitude_m',.10, ...
        'noise_amplitude_std',.1,'coupling_definition','I_all-I_ideal-sum(I_single-I_ideal); same raw noise realization'), ...
        'results',[rows{:}]);
    writetable(struct2table([rows{:}]),fullfile(out,'error_coupling.csv'));
    fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,13]);tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
    rowArray=[rows{:}];nexttile;hold on;cc=[.10,.24,.40;.12,.57,.53;.32,.62,.82];values=reshape([rowArray.nrmse_vs_ideal_full],6,3);values(values==0)=NaN;
    for j=1:3,plot(1:6,values(:,j),'o-','Color',cc(j,:));end
    set(gca,'YScale','log');text(.03,.05,'Ideal Full: exactly zero','Units','normalized','FontSize',6);xticks(1:6);xticklabels(names);xtickangle(30);ylabel('NRMSE / nominal Full');grid on;legend(types,'Location','northwest');title('a  Model error and compression');
    nexttile;hold on;for j=1:3,plot(yg-p.ref(2),20*log10(max(abs(curves(:,j,6)),1e-6)),'Color',cc(j,:));end
    xlabel('Along-track offset (m)');ylabel('Amplitude (dB)');grid on;legend(types);title('b  Joint perturbations');
    adv_savefig(fig,out,'fig09_error_coupling');
end
function D=adv_path(r,tx,rx,u,H)
    D=sqrt((tx-r(:,1)').^2+(u-r(:,2)').^2+(H-r(:,3)').^2)+ ...
      sqrt((rx-r(:,1)').^2+(u-r(:,2)').^2+(H-r(:,3)').^2);
end

function m=adv_distributed(p,u,A,Qs,n,out)
    rng(p.seed+102);N=numel(u);sizes=[17,33,65,129,257];smooth=cell(1,numel(sizes));
    convergence=nan(1,numel(sizes)-1); convergence_tolerance=1e-3; converged=false;
    for j=1:numel(sizes)
        [x,y]=ndgrid(linspace(-6,6,sizes(j)),linspace(-4,4,sizes(j)));
        h=p.ref(3)+.0001*cos(pi*x/12).*cos(pi*y/8);
        density=exp(-(x/2.5).^2-(y/1.7).^2);wx=ones(sizes(j),1);wx([1,end])=.5;
        hx=-.0001*pi/12*sin(pi*x/12).*cos(pi*y/8);
        hy=-.0001*pi/8*cos(pi*x/12).*sin(pi*y/8);
        weights=(12/(sizes(j)-1))*(8/(sizes(j)-1))*density.*sqrt(1+hx.^2+hy.^2).*(wx*wx');
        d=zeros(N,1);
        for first=1:128:numel(x)
            ii=first:min(first+127,numel(x));
            R=sqrt(reshape((p.ref(1)+x(ii)).^2,1,[])+(u-p.ref(2)-reshape(y(ii),1,[])).^2+reshape((p.H-h(ii)).^2,1,[]));
            d=d+exp(-1i*4*pi/p.lambda*(R-p.R0))*reshape(weights(ii),[],1);
        end
        smooth{j}=d;
        if j>1, convergence(j-1)=norm(smooth{j}-smooth{j-1})/norm(smooth{j}); end
        if j>=4 && all(convergence(j-2:j-1)<convergence_tolerance)
            converged=true; sizes=sizes(1:j); smooth=smooth(1:j); convergence=convergence(1:j-1); break;
        end
    end
    assert(converged,'Smooth-surface quadrature has not converged; increase the grid.');
    % Correlated complex Gaussian reflectivity over the same 2-D surface support.
    side=17;[x,y]=ndgrid(linspace(-6,6,side),linspace(-4,4,side));
    h=p.ref(3)+.0001*cos(pi*x/12).*cos(pi*y/8);S=zeros(N,numel(x));
    for k=1:numel(x),R=sqrt((p.ref(1)+x(k)).^2+(u-p.ref(2)-y(k)).^2+(p.H-h(k)).^2);S(:,k)=exp(-1i*4*pi/p.lambda*(R-p.R0));end
    [gx,gy]=ndgrid(-2:2);kernel=exp(-(gx.^2+gy.^2)/2);kernel=kernel/norm(kernel(:));mc=32;
    rho=zeros(numel(x),mc);for t=1:mc,w=(randn(side)+1i*randn(side))/sqrt(2);q=conv2(w,kernel,'same');rho(:,t)=q(:);end
    clutter=S*rho/sqrt(numel(x));
    visibility=double(x<1.5 | abs(y)>1);shadow=S*(rho.*visibility(:))/sqrt(numel(x));
    % A declared coherent two-path surrogate; no full-wave multiple scattering claim.
    delayed=clutter.*exp(-1i*4*pi/p.lambda*(.20+.0005*(u-mean(u))));multipath=clutter+.35*exp(.7i)*delayed;
    target=adv_atom(u,p.ref(2)+.7,p.R0,p.lambda);[~,iy]=min(abs((p.ref(2)+(-40:.1:40))-(p.ref(2)+.7)));
    names={'Full','Poly-K4','Doppler-K4','SVD-K4','MultiRef-K4','Pilot-adaptive','FIR-decim8'};
    strongshadow=shadow+10*adv_atom(u,p.ref(2)-1.3,p.R0,p.lambda);
    scenes={smooth{end},clutter,shadow,multipath,strongshadow};snames={'Smooth-surface','Correlated-clutter','Visibility-mask','Two-path','Strong-shadow'};rows={};
    baseimages=cellfun(@(d)A'*d/N,scenes,'UniformOutput',false);
    for j=1:numel(names)
        B=adv_project(A,Qs{j},n);bt=adv_project(target,Qs{j},n);
        w=B(:,iy)/N;signal=abs(w'*bt)^2;npower=norm(w)^2;
        wf=A(:,iy)/N;fullsignal=abs(wf'*target)^2;fullnpower=norm(wf)^2;
        for k=1:numel(scenes)
            projected=adv_project(scenes{k},Qs{j},n);
            im=B'*projected/N;reference=baseimages{k};
            interference=abs(w'*projected).^2; fullinterference=abs(wf'*scenes{k}).^2;
            outputclutter=mean(interference);fullclutter=mean(fullinterference);
            trial_error=sqrt(sum(abs(im-reference).^2,1))./sqrt(sum(abs(reference).^2,1));
            trial_power=sum(abs(im).^2,1)./sum(abs(reference).^2,1);
            qerr=adv_percentile(trial_error,[.025,.975]);qpower=adv_percentile(trial_power,[.025,.975]);
            scnrTrials=10*log10(signal./(interference+npower));
            scnrDelta=scnrTrials-10*log10(fullsignal./(fullinterference+fullnpower));qscnr=adv_percentile(scnrDelta,[.025,.975]);
            pmap=mean(abs(im).^2,2);pfull=mean(abs(reference).^2,2);
            rows{end+1}=struct('method',names{j},'scene',snames{k}, ...
                'complex_nrmse',norm(im-reference,'fro')/norm(reference,'fro'), ...
                'output_power_ratio',sum(pmap)/sum(pfull), ...
                'realization_count',size(scenes{k},2),'realization_nrmse_q025_q975',qerr, ...
                'realization_power_ratio_q025_q975',qpower,'realization_scnr_change_q025_q975_db',qscnr, ...
                'mean_intensity_nrmse',norm(pmap-pfull)/norm(pfull), ...
                'measurement_power_fraction',norm(projected,'fro')^2/norm(scenes{k},'fro')^2, ...
                'image_second_moment_nrmse',norm(im*im'-reference*reference','fro')/norm(reference*reference','fro'), ...
                'target_scnr_db',10*log10(signal/(outputclutter+npower)), ...
                'scnr_change_db',10*log10(signal/(outputclutter+npower))-10*log10(fullsignal/(fullclutter+fullnpower)), ...
                'target_snr_change_db',10*log10(signal/npower)-10*log10(fullsignal/fullnpower)); %#ok<AGROW>
        end
    end
    m=struct('quadrature_grids',sizes,'quadrature_successive_relative_errors',convergence, ...
        'quadrature_converged',converged,'quadrature_tolerance',convergence_tolerance, ...
        'interval_definition','Empirical 2.5/97.5 percentiles across fixed 32 realizations, not confidence intervals on the mean', ...
        'surface_extent_m',[-6,6;-4,4],'height_undulation_m',.0001, ...
        'strong_scatterer_amplitude',10,'strong_scatterer_offset_m',-1.3,'clutter_trials',mc,'clutter_kernel',kernel,'noise_variance_for_scnr',1,'scnr_target_offset_m',.7, ...
        'smooth_scene_ratio_interpretation','Deterministic signal-to-background-plus-noise ratio; stochastic SCNR applies to remaining scenes', ...
        'visibility_model','binary illumination/occlusion mask, not electromagnetic shadow solver', ...
        'multipath_model','two coherent prescribed paths, not full-wave multiple scattering', ...
        'results',[rows{:}]);
    writetable(struct2table([rows{:}]),fullfile(out,'distributed_metrics.csv'));
end

function m=adv_alias(p,out)
    rng(p.seed+103);ng=32;n=16;N=ng*n;first=round(linspace(1,p.Ns-n+1,ng));
    uniform=reshape(first+(0:n-1)',[],1);gap=mean(diff(first));
    shift=round(.30*gap*(2*rand(1,ng)-1));shift([1,end])=0;jitter=reshape(first+shift+(0:n-1)',[],1);
    yy=p.ref(2)+(-2:.002:2);weights={ones(N,1),ones(N,1),repelem(.5-.5*cos(2*pi*(0:ng-1)'/(ng-1)),n)};
    indices={uniform,jitter,jitter};names={'Uniform groups','Jittered groups','Jittered + Hann'};rows={};curves=zeros(numel(yy),3);
    for j=1:3
        u=p.ref(2)+(indices{j}-(p.Ns+1)/2)*p.dy;A=adv_atom(u,yy,p.R0,p.lambda);at=adv_atom(u,p.ref(2),p.R0,p.lambda);
        w=weights{j};z=A'*(w.*at)/sum(w);curves(:,j)=abs(z);[~,ip]=max(abs(z));
        a=20*log10(max(abs(z),1e-12));l=ip;r=ip;while l>1&&a(l)>-3,l=l-1;end;while r<numel(a)&&a(r)>-3,r=r+1;end
        main=abs(yy-p.ref(2))<=.06;side=~main;
        rows{end+1}=struct('method',names{j},'samples',N,'span_m',max(u)-min(u), ...
            'peak_sidelobe_outside_006m_db',20*log10(max(abs(z(side)))), ...
            'integrated_sidelobe_ratio_db',10*log10(sum(abs(z(side)).^2)/sum(abs(z(main)).^2)), ...
            'sampled_3db_width_m',yy(r)-yy(l),'noise_gain_relative_uniform',N*sum(w.^2)/sum(w)^2); %#ok<AGROW>
    end
    m=struct('settings',struct('jitter_fraction_of_group_gap',.30,'side_region_start_m',.06, ...
        'same_samples_and_extent',true,'interpretation','Jitter changes acquisition times; Hann is post-acquisition weighting; neither recovers missing samples'), ...
        'results',[rows{:}]);
    writetable(struct2table([rows{:}]),fullfile(out,'alias_suppression.csv'));
    fig=figure('Visible','off','Units','centimeters','Position',[1,1,18.3,8]);
    plot(yy-p.ref(2),20*log10(max(curves,1e-6)));ylim([-60,2]);grid on;xlabel('Along-track offset (m)');ylabel('Normalized amplitude (dB)');legend(names,'Location','south');title('Equal sample count and aperture extent: sampling and taper trade-off');
    adv_savefig(fig,out,'fig10_alias_suppression');
end
function adv_savefig(fig,out,name)
    exportgraphics(fig,fullfile(out,[name,'.png']),'Resolution',300);
    exportgraphics(fig,fullfile(out,[name,'.pdf']),'ContentType','vector');close(fig);
end

function q=adv_percentile(x,p)
    x=sort(x(:));if numel(x)==1,q=repmat(x,1,numel(p));return;end
    position=1+(numel(x)-1)*p;q=interp1(1:numel(x),x,position,'linear');
end
