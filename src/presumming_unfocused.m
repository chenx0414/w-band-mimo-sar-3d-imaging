%% Unfocused SAR: stack nine sliding complex range profiles, without further BP
clear; close all; clc; clock_all=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','presumming-unfocused');
big='/Volumes/wangsr/w-band-sar-study/simulation/presumming-unfocused';
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
fprintf('Unfocused SAR: nine sliding range profiles, 12 m / 4 m / 1 m\n');
fprintf('执行：MATLAB R%s · %s · src/presumming_unfocused.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
set(groot,'defaultFigureVisible','off','defaultFigureColor','w', ...
    'defaultAxesFontSize',11,'defaultAxesFontName','Helvetica','defaultLineLineWidth',1.5);
p.c=299792458;p.fc=93.6e9;p.B=160e6;p.H=5000;p.v=150/3.6;
p.prf=66000;p.slots=24;p.du=p.v*p.slots/p.prf;p.Nf=33;
p.flight_m=12;p.block_m=4;p.step_m=1;p.lambda=p.c/p.fc;
p.N=round(p.flight_m/p.du)+1;p.n=round(p.block_m/p.du)+1;p.s=round(p.step_m/p.du);
p.u=((0:p.N-1)'-(p.N-1)/2)*p.du;p.starts=1:p.s:p.N-p.n+1;
p.uc=p.u(p.starts)+(p.n-1)*p.du/2;p.M=numel(p.starts);
p.nu=linspace(-p.B/2,p.B/2,p.Nf);p.k=4*pi*(p.fc+p.nu)/p.c;
p.r=-3:.05:3;p.y=-4:.025:4;
p.scope='Fixed unit nadir point; monostatic, no noise or motion error; only 12/4/1';
p.image_axes='Unfocused: block center and common slant-range offset from H. BP: candidate along track and closest-approach range offset from H.';
p.normalization='Complex average over block and frequencies. Full BP average over all raw samples and frequencies. No per-image rescaling.';
assert(p.N==793 && p.n==265 && p.s==66 && p.M==9);
assert(max(abs(p.uc-(-4:4)'))<1e-12 && p.starts(end)+p.n-1==p.N);
[~,ir]=min(abs(p.r));[~,iy]=min(abs(p.y));

%% Predictions first: book length, range migration, and the sliding-window PSF
beta=2*pi/(p.lambda*p.H);t=((0:p.n-1)-(p.n-1)/2)*p.du;
pred=mean(exp(-1i*beta*(p.uc+t).^2),2);
yd=(-4:.002:4)';pred_dense=mean(exp(-1i*beta*(yd+t).^2),2);
Le=sqrt(p.H*p.lambda+p.lambda^2/16);
edge_dr=(p.block_m/2)^2/(hypot(p.H,p.block_m/2)+p.H);
prediction=struct('book_max_length_m',Le,'book_nominal_resolution_m',sqrt(p.H*p.lambda)/2, ...
    'center_edge_phase_carrier_rad',4*pi*edge_dr/p.lambda, ...
    'center_edge_phase_highest_f_rad',edge_dr*max(p.k), ...
    'maximum_range_migration_m',(p.flight_m/2)^2/(hypot(p.H,p.flight_m/2)+p.H), ...
    'range_resolution_m',p.c/(2*p.B),'predicted_center_amplitude',abs(pred(5)), ...
    'predicted_dense_3db_width_m',width3(yd,abs(pred_dense)));
writetable(struct2table(prediction),fullfile(out,'predictions.csv'));
fprintf('PREDICTIONS_WRITTEN: center %.9f, nominal resolution %.6f m, dense -3 dB width %.6f m\n', ...
    abs(pred(5)),prediction.book_nominal_resolution_m,prediction.predicted_dense_3db_width_m);
assert(prediction.center_edge_phase_highest_f_rad<pi/2);

%% Exact spherical echoes -> range profiles -> same-range-cell complex sums
tick=tic;dr=p.u.^2./(hypot(p.H,p.u)+p.H);d=exp(-1i*dr*p.k);
% Baseband range transform leaves the slow-time carrier phase untouched.
K=exp(1i*(4*pi/p.c)*p.nu.'*p.r)/p.Nf;
S=d*K;range_s=toc(tick);
tick=tic;I=block_mean(S,p);sum_s=toc(tick);
% Independent order check: raw frequency sums, followed by the SAME transform.
Z=block_mean(d,p);I_reverse=Z*K;
order_error=norm(I-I_reverse,'fro')/norm(I,'fro');
prediction_error=norm(I(:,ir)-pred)/norm(I(:,ir));
assert(isequal(size(I),[9,numel(p.r)]) && order_error<1e-12 && prediction_error<1e-4);
[~,peakrow]=max(abs(I(:,ir)));assert(p.uc(peakrow)==0);
assert(max(max(abs(I-flipud(I))))<1e-12);
samples=table(p.uc,p.uc-p.block_m/2,p.uc+p.block_m/2, ...
    real(I(:,ir)),imag(I(:,ir)),abs(I(:,ir)),angle(I(:,ir)),abs(pred), ...
    'VariableNames',{'block_center_m','start_m','end_m','real_at_r0','imag_at_r0', ...
    'amplitude_at_r0','phase_at_r0_rad','predicted_amplitude'});
writetable(samples,fullfile(out,'nine_profiles.csv'));

%% Full BP is a separate reference from all 793 RAW profiles, never from I
[Y,R]=ndgrid(p.y,p.r);B=complex(zeros(numel(Y),1));tick=tic;
for l=1:p.N
    a=Y(:)-p.u(l);r=R(:);
    delta=(2*p.H*r+r.^2+a.^2)./(hypot(p.H+r,a)+p.H);
    B=B+(exp(1i*delta*p.k)*d(l,:).')/(p.N*p.Nf);
end
B=reshape(B,size(Y));bp_s=toc(tick);
assert(abs(B(iy,ir)-1)<1e-10);
quality=struct('unfocused_center_amplitude',abs(I(5,ir)), ...
    'unfocused_center_phase_rad',angle(I(5,ir)),'unfocused_peak_position_m',p.uc(peakrow), ...
    'sampled_3db_width_m',width3(p.uc,abs(I(:,ir))), ...
    'full_bp_3db_width_m',width3(p.y,abs(B(:,ir))), ...
    'full_bp_center_amplitude',abs(B(iy,ir)), ...
    'range_sum_order_relative_error',order_error,'prediction_relative_error',prediction_error);
writetable(struct2table(quality),fullfile(out,'quality.csv'));
costs=struct('raw_positions',p.N,'output_positions',p.M,'frequencies_per_position',p.Nf, ...
    'range_display_samples',numel(p.r),'output_position_fraction',p.M/p.N, ...
    'range_transform_s',range_s,'sliding_mean_s',sum_s,'full_bp_reference_s',bp_s);
writetable(struct2table(costs),fullfile(out,'costs.csv'));
fprintf('VERIFIED: coarse image %d x %d complex samples; center %.9f; order error %.3g\n', ...
    size(I,1),size(I,2),quality.unfocused_center_amplitude,order_error);

%% Nine actual rows and the focused RAW-data reference, on a shared amplitude scale
f=figure('Position',[100,100,1360,430]);tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
nexttile;show_map(p.r,p.uc,I);yticks(-4:4);ylim([-4.5,4.5]);
ylabel('Block center (m)');xlabel('Slant range - H (m)');title('Unfocused: 9 stacked range profiles');
nexttile;show_map(p.r,p.y,B);ylim([-4.5,4.5]);
ylabel('Candidate along track (m)');xlabel('Closest-approach range - H (m)');title('Full BP: all 793 raw positions');
nexttile;plot(p.y,abs(B(:,ir)),'k');hold on;plot(yd,abs(pred_dense),'--','Color',[.85,.25,.15]);
plot(p.uc,abs(I(:,ir)),'o','Color',[0,.4,.8],'MarkerFaceColor',[0,.4,.8]);
grid on;xlim([-4.5,4.5]);ylim([0,1.05]);xlabel('Along track / block center (m)');ylabel('Absolute amplitude at range offset 0');
title('Nine samples are the unfocused image');
legend('Full BP reference','Unfocused formula (dense)','Unfocused: 9 actual samples','Location','northoutside');
exportgraphics(f,fullfile(out,'unfocused_and_bp.png'),'Resolution',150);
exportgraphics(f,fullfile(out,'unfocused_and_bp.pdf'),'ContentType','vector');close(f);

%% Save complex images and source-linked execution record
fid=fopen([mfilename('fullpath'),'.m'],'rb');md=java.security.MessageDigest.getInstance('SHA-256');md.update(fread(fid,Inf,'*uint8'));fclose(fid);
hash=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
cache=fullfile(big,'complex_results.mat');save(cache,'p','d','S','Z','I','B','pred','yd','pred_dense','-v7.3');
metrics=struct('source_sha256',hash,'matlab_release',version('-release'),'platform',computer, ...
    'settings',p,'prediction',prediction,'quality',quality,'costs',costs, ...
    'complex_cache',cache,'total_seconds',toc(clock_all));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('SOURCE_SHA256 %s\n',hash);fprintf('PRESUMMING_UNFOCUSED_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;

function I=block_mean(S,p)
    prefix=[zeros(1,size(S,2));cumsum(S,1)];
    I=(prefix(p.starts+p.n,:)-prefix(p.starts,:))/p.n;
end
function show_map(r,y,I)
    imagesc(r,y,20*log10(max(abs(I),1e-5)));axis xy;caxis([-30,0]);
    c=colorbar;c.Label.String='Absolute amplitude (dB)';
end
function w=width3(x,a)
    a=a(:);x=x(:);[pk,im]=max(a);level=pk*10^(-3/20);lo=im;hi=im;
    while lo>1&&a(lo)>level,lo=lo-1;end
    while hi<numel(a)&&a(hi)>level,hi=hi+1;end
    if (lo==1&&a(lo)>level)||(hi==numel(a)&&a(hi)>level),w=NaN;return;end
    xl=x(lo)+(level-a(lo))*(x(lo+1)-x(lo))/(a(lo+1)-a(lo));
    xr=x(hi-1)+(level-a(hi-1))*(x(hi)-x(hi-1))/(a(hi)-a(hi-1));w=xr-xl;
end
