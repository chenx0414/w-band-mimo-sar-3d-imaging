%% Audited coarse-only along-track refinement; no general resolution claim
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','presumming-fine-audit');
storage='/Volumes/wangsr/w-band-sar-study';
if ~exist(storage,'dir'),storage='/Volumes/wangsr/Archive/w-band-sar-study';end
big=fullfile(storage,'simulation/presumming-fine-audit');
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
lock=java.io.File(fullfile(fileparts(big),'fine-audit.lock'));
assert(lock.mkdir(),'Another audit run owns the lock');
cleanup=onCleanup(@()lock.delete()); %#ok<NASGU>
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Audited coarse-only refinement: fixed 12 m / 4 m / 1 m baseline\n');
fprintf('执行：MATLAB R%s · %s · src/presumming_fine_audit.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
source=sha256([mfilename('fullpath'),'.m']);fprintf('SOURCE_SHA256 %s\n',source);
set(groot,'defaultFigureVisible','off','defaultFigureColor','w','defaultAxesFontName','Helvetica');
rng(20261116,'twister');

%% Declared geometry; saved input deliberately excludes echoes, truth and BP
cache=fullfile(storage,'simulation/presumming-coarse3d/complex_results.mat');
S=load(cache,'p','Ic');p=S.p;
meta=struct('c',p.c,'fc',p.fc,'B',p.B,'H',p.H,'nu',p.nu,'Q',p.Q, ...
 'du',p.du,'n',p.n,'ym',p.ym,'x',p.x,'h',p.h);
input=struct('coarse',S.Ic(:,:,:,2),'meta',meta);
inputfile=fullfile(big,'coarse_input_only.mat');save(inputfile,'input','-v7.3');
clear S input
yf=(-4:.05:4)';eta_rel=1e-3;A=kernel(yf,0,meta);
s=svd(A);e=zeros(numel(yf),1);e(yf==0)=1;
v=e-A'*((A*A')\(A*e));v=v/norm(v);
null_res=norm(A*v)/norm(A,'fro');assert(null_res<1e-12);
truth1=e;truth2=e+v;indist=norm(A*truth1-A*truth2)/norm(A*truth1);
kc=kernel(0,0,meta);
pred=struct('rank',rank(A),'unknowns',numel(yf),'null_relative_residual',null_res, ...
 'different_scene_data_relative_difference',indist,'nonzero_condition',s(1)/s(end), ...
 'center_gain',abs(kc(5)),'regularization_relative',eta_rel);
writetable(struct2table(pred),fullfile(out,'predictions.csv'));
fprintf('PREDICTIONS_WRITTEN: rank %d of %d; null residual %.3g; centre %.6f\n', ...
 pred.rank,pred.unknowns,null_res,pred.center_gain);

%% Exact 576-channel echoes -> block sums -> range/array section
[tx,rx]=ndgrid(p.tx,p.rx);tx=tx(:)';rx=rx(:)';
cases={[0,.37,0],0,0;[-12,-.5,0],-12,0;[12,1.5,-2],12,-2;[-12,.5,0],-10,0};
validation=[];
for j=1:size(cases,1)
 tg=cases{j,1};x=cases{j,2};h=cases{j,3};
 g=exact_coarse(tg,x,h,p,tx,rx);
 exact=full_kernel(tg,x,h,p,tx,rx);
 approx=kernel(tg(2),h,meta);
 validation=[validation; j,norm(exact-g)/norm(g),norm(approx-g)/norm(g)]; %#ok<AGROW>
end
assert(max(validation(:,2))<1e-3,'Exact operator disagrees with the range/array frontend');
assert(max(validation(1:3,3))<1e-3,'In-cell scalar model failed');
writetable(array2table(validation,'VariableNames',{'case_id','exact_pipeline_relative_error', ...
 'unit_incell_model_relative_error'}),fullfile(out,'operator_checks.csv'));
fprintf('OPERATOR VERIFIED: exact %.3g, in-cell %.3g, off-cell %.3g\n', ...
 max(validation(:,2)),max(validation(1:3,3)),validation(4,3));

%% Explicit known-two-point experiment, coloured noise from overlapping windows
snrs=[-12 -6 0];phases=[0 90 180];trials=100;mc=cell(0,7);gram_error=0;
for n=[265 67]
 cfg=meta;cfg.n=n;starts=1:p.s:p.N-n+1;
 cfg.ym=p.u(starts)+(n-1)*p.du/2;
 W=zeros(numel(starts),p.N);
 for j=1:numel(starts),W(j,starts(j)+(0:n-1))=1/n;end
 C=chol(W*W','lower');Aw=C\kernel(yf,0,cfg);dict=pair_dictionary(Aw,yf);
 for j=1:12
  noise=(randn(size(Aw,1),1)+1i*randn(size(Aw,1),1))/sqrt(2);
  k=1+floor(rand*numel(dict.i));ids=[dict.i(k),dict.j(k)];
  b=Aw'*noise;score=pair_scores(dict,b);
  aa=Aw(:,ids)\noise;direct=norm(Aw(:,ids)*aa)^2;
  gram_error=max(gram_error,abs(score(k)-direct)/max(1,direct));
 end
 gain=abs(kernel(0,0,struct_replace(cfg,'ym',0)));
 gain_db=20*log10(gain*sqrt(n));
 pair=kernel([-.5;.5],0,cfg);
 for ph=phases
  clean=pair*[1;exp(1i*pi*ph/180)];
  yp=pair_fit(C\clean,Aw,yf,dict);
  assert(max(abs(yp-[-.5;.5]))<1e-9,'Noise-free pair recovery failed');
  for snr=snrs
   ok=0;sqerr=0;sigma=10^(-snr/20);
   for it=1:trials
    noise=W*((randn(p.N,1)+1i*randn(p.N,1))*sigma/sqrt(2));
    yp=pair_fit(C\(clean+noise),Aw,yf,dict);
    err=yp-[-.5;.5];ok=ok+all(abs(err)<=.2+eps);sqerr=sqerr+mean(err.^2);
   end
   mc(end+1,:)={(n-1)*p.du,numel(starts),ph,snr,snr+gain_db,ok/trials,sqrt(sqerr/trials)}; %#ok<AGROW>
  end
 end
end
assert(gram_error<1e-10,'Complex Gram pair scores failed direct least squares check');
Tm=cell2table(mc,'VariableNames',{'window_m','windows','phase_deg','scalar_raw_snr_db', ...
 'row_snr_db','known_two_success_fraction','position_rmse_m'});
writetable(Tm,fullfile(out,'pair_noise.csv'));

%% Entire coarse volume -> fixed linear estimate, with an isolated file interface
yg=(-4:.1:4)';
[fine,ci]=refine_file(inputfile,yg,eta_rel); % warm run; only the declared file is loaded
times=zeros(1,3);
for j=1:3,tick=tic;again=refine_file(inputfile,yg,eta_rel);times(j)=toc(tick);end
interface_err=norm(again(:)-fine(:))/norm(fine(:));assert(interface_err==0);
% Load truth and reference images only after the backend has returned.
R=load(cache,'Ib','cutB','xd','yd','hd');truth=p.truth;
bp=R.Ib(:,:,:,2);coarse=ci.coarse;
ix=find(p.x==-12);ih=find(p.h==0);g=reshape(coarse(ix,:,ih),[],1);
pairA=kernel(yf,0,meta);pd=pair_dictionary(pairA,yf);
[pair_y,pair_amp,pair_res]=pair_fit(g,pairA,yf,pd);
np=numel(R.xd)+numel(R.yd)+numel(R.hd);
bp_cut=R.cutB(np+(1:numel(R.yd)),2);
fcut=reshape(fine(ix,:,ih),[],1);
quality=struct('interface_relative_error',interface_err,'gram_relative_error',gram_error, ...
 'coarse_size',size(coarse),'fine_size',size(fine), ...
 'pair_column_known_two_y',pair_y','pair_column_known_two_relative_residual',pair_res, ...
 'pair_column_linear_relative_data_residual',norm(kernel(yg,0,meta)*fcut-g)/norm(g));
save(fullfile(big,'complex_results.mat'),'fine','yg','pair_y','pair_amp','truth1','truth2','v','-v7.3');

%% Plots: finite-model ambiguity, actual volume and a same-column BP reference
f=figure('Position',[40 40 1050 380]);tiledlayout(1,2);
nexttile;plot(yf,abs(truth1),'k',yf,abs(truth2),'m--');grid on;
xlabel('y (m)');ylabel('Reflectivity magnitude');title('Two different scenes in the reduced model');
legend('Scene 1','Scene 2');
nexttile;plot(meta.ym,real(A*truth1),'ko-',meta.ym,real(A*truth2),'mx--');hold on;
plot(meta.ym,imag(A*truth1),'bs-',meta.ym,imag(A*truth2),'c+--');grid on;
xlabel('Window centre (m)');ylabel('Complex coarse sample');title(sprintf('Same data: relative difference %.1e',indist));
legend('Re 1','Re 2','Im 1','Im 2');saveplot(f,out,'ambiguity');

f=figure('Position',[40 40 1200 700]);tiledlayout(2,3,'TileSpacing','compact');
sets={coarse,fine,bp};ys={p.ym,yg,p.ym};labels={'Coarse: 9 rows','Linear estimate: 0.1 m grid','Full BP: 9 rows'};
peak=max([max(abs(coarse(:))),max(abs(fine(:))),max(abs(bp(:)))]);
for j=1:3
 nexttile(j);map(p.x,ys{j},max(abs(sets{j}),[],3)',peak);
 xlabel('x (m)');ylabel('y (m)');title(labels{j});hold on;plot(truth(:,1),truth(:,2),'wx');
 nexttile(j+3);map(ys{j},p.h,squeeze(max(abs(sets{j}),[],1))',peak);
 xlabel('y (m)');ylabel('h (m)');hold on;plot(truth(:,2),truth(:,3),'wx');
end
saveplot(f,out,'volume_projections');
f=figure('Position',[40 40 1100 400]);tiledlayout(1,2);
nexttile;plot(p.ym,abs(g)/max(abs(g)),'bo-',yg,abs(fcut)/max(abs(fcut)),'m-', ...
 R.yd,abs(bp_cut)/max(abs(bp_cut)),'k');grid on;hold on;
xline(-.5,':');xline(.5,':');xlabel('y (m)');ylabel('Each profile normalized to its own peak');
title('Archived 1 m pair column: x=-12 m, h=0 m');legend('Coarse','Linear estimate','Full BP dense cut');
nexttile;stem(pair_y,abs(pair_amp),'filled');hold on;xline(-.5,':');xline(.5,':');grid on;
xlim([-4 4]);xlabel('y (m)');ylabel('Fitted scatterer magnitude');
title('Explicit prior: exactly two points');saveplot(f,out,'pair_cut');
f=figure('Position',[40 40 1100 380]);tiledlayout(1,3);
for j=1:3
 nexttile;hold on;
 for L=[4 1]
  rows=Tm.window_m==L & Tm.phase_deg==phases(j);
  plot(Tm.scalar_raw_snr_db(rows),Tm.known_two_success_fraction(rows),'o-');
 end
 grid on;ylim([0 1.05]);xlabel('Scalar raw sample SNR (dB)');ylabel('Success fraction (100 trials)');
 title(sprintf('1 m pair, phase %d deg; known order 2',phases(j)));legend('4 m window','1 m window','Location','southeast');
end
saveplot(f,out,'pair_noise');

%% Costs, input and output hashes; COMPLETE is written last
costs=struct('raw_MiB',16*p.N*p.C*p.Q/2^20,'block_sum_MiB',16*p.M*p.C*p.Q/2^20, ...
 'coarse_image_MiB',16*numel(coarse)/2^20,'fine_image_MiB',16*numel(fine)/2^20, ...
 'prefix_complex_add_sub',((p.N-1)+p.M)*p.C*p.Q, ...
 'linear_operator_apply_complex_terms',numel(p.x)*numel(p.h)*numel(yg)*p.M, ...
 'backend_seconds_three_runs',times,'backend_seconds_median',median(times));
metrics=struct('source_sha256',source,'matlab_release',version('-release'),'platform',computer, ...
 'baseline_cache_sha256',sha256(cache),'declared_input_sha256',sha256(inputfile), ...
 'predictions',pred,'quality',quality,'costs',costs,'trials_per_phase_snr',trials, ...
 'limitations','Column-wise approximation; exactly-two-point prior in sparse test; scalar noise model; no generic 1 m resolution or equal-quality speedup claim.');
files=dir(out);art=struct('name',{},'sha256',{});
for j=1:numel(files)
 name=files(j).name;[~,~,ext]=fileparts(name);
 if ismember(ext,{'.csv','.png','.pdf'}),art(end+1)=struct('name',name,'sha256',sha256(fullfile(out,name)));end %#ok<AGROW>
end
metrics.artifacts=art;metrics.total_seconds=toc(total);
assert(strcmp(source,sha256([mfilename('fullpath'),'.m'])),'Source changed during run');
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(metrics),'char');fclose(fid);
fprintf('FINE_AUDIT_COMPLETE in %.3f s\n',metrics.total_seconds);diary off;
catch err
 diary off;clear cleanup;rethrow(err);
end
clear cleanup

%% Local functions: complex phases are kept throughout the reconstruction
function A=kernel(y,h,m)
R=m.H-h;t=(-(m.n-1)/2:(m.n-1)/2)*m.du;
A=complex(zeros(numel(m.ym),numel(y)));
for j=1:numel(m.ym)
 d=y(:)-m.ym(j)-t;delta=2*d.^2./(sqrt(R^2+d.^2)+R);
 A(j,:)=mean(exp(-1i*2*pi*m.fc/m.c*delta).*band(-delta,m.nu,m.c),2).';
end
end
function q=band(v,nu,c)
Q=numel(nu);z=pi*(nu(2)-nu(1))/c*v;q=ones(size(v));ids=abs(z)>1e-9;
q(ids)=sin(Q*z(ids))./(Q*sin(z(ids)));
end
function m=struct_replace(m,name,value)
m.(name)=value;
end
function d=path(q,tx,rx,u,H)
a=(q(1)-tx).^2+(q(2)-u).^2;b=(q(1)-rx).^2+(q(2)-u).^2;h=q(3);
d=(a-2*H*h+h^2)./(sqrt((H-h)^2+a)+H)+(b-2*H*h+h^2)./(sqrt((H-h)^2+b)+H);
end
function g=full_kernel(tg,x,h,p,tx,rx)
ref=path([x 0 h],tx,rx,zeros(size(tx)),p.H).';g=zeros(p.M,1);
for j=1:p.M
 u=p.u(p.starts(j)+(0:p.n-1)).';tar=path(tg,tx.',rx.',u,p.H);
 v=ref-tar;g(j)=mean(exp(1i*p.kc*v).*band(v,p.nu,p.c),'all');
end
end
function g=exact_coarse(tg,x,h,p,tx,rx)
D=complex(zeros(p.Q,p.N,p.C));
for c=1:p.C,D(:,:,c)=exp(-1i*p.k*path(tg,tx(c),rx(c),p.u',p.H));end
pre=cat(2,zeros(p.Q,1,p.C),cumsum(D,2));Z=(pre(:,p.starts+p.n,:)-pre(:,p.starts,:))/p.n;
clear D pre
df=p.B/(p.Q-1);dr=p.c/(2*p.F*df);rmin=-p.F/2*dr;fi=mod(-(p.Q-1)/2:(p.Q-1)/2,p.F)+1;
d=path([x 0 h],tx,rx,zeros(1,p.C),p.H);ind=(d/2-rmin)/dr+1;
i0=floor(ind);fr=ind-i0;ids=i0+(0:p.C-1)*p.F;g=zeros(p.M,1);
for j=1:p.M
 spec=complex(zeros(p.F,p.C));spec(fi,:)=reshape(Z(:,j,:),p.Q,p.C);
 r=fftshift(ifft(spec,[],1),1)*p.F/p.Q;
 g(j)=mean((r(ids).*(1-fr)+r(ids+1).*fr).*exp(1i*p.kc*d));
end
end
function dict=pair_dictionary(A,y)
G=A'*A;diagG=real(diag(G));[i,j]=find(triu(abs(y-y.')>=.2-1e-9,1));
cross=G(sub2ind(size(G),i,j));det=diagG(i).*diagG(j)-abs(cross).^2;
keep=det>1e-10*diagG(i).*diagG(j);i=i(keep);j=j(keep);
dict=struct('i',i,'j',j,'gi',diagG(i),'gj',diagG(j),'cross',cross(keep),'det',det(keep));
end
function score=pair_scores(d,b)
bi=b(d.i);bj=b(d.j);
score=(d.gj.*abs(bi).^2+d.gi.*abs(bj).^2-2*real(conj(bi).*d.cross.*bj))./d.det;
end
function [yhat,amp,res]=pair_fit(g,A,y,d)
score=pair_scores(d,A'*g);[best,k]=max(score);
assert(best<=norm(g)^2+1e-8*max(1,norm(g)^2),'Explained energy exceeds input');
ids=[d.i(k),d.j(k)];yhat=y(ids);amp=A(:,ids)\g;res=norm(g-A(:,ids)*amp)/max(norm(g),eps);
end
function [fine,input]=refine_file(file,y,rel)
S=load(file,'input');input=S.input;m=input.meta;C=input.coarse;
assert(isequal(sort(fieldnames(input)),sort({'coarse';'meta'})));
fine=complex(zeros(size(C,1),numel(y),size(C,3)));
for h=1:numel(m.h)
 A=kernel(y,m.h(h),m);G=A*A';B=A'/(G+rel*real(trace(G))/size(G,1)*eye(size(G)));
 % Non-conjugating transposes preserve the complex image phase.
 fine(:,:,h)=(B*C(:,:,h).').';
end
end
function map(x,y,A,peak)
imagesc(x,y,20*log10(max(A/peak,1e-4)));axis xy;caxis([-40 0]);colorbar;
end
function saveplot(f,out,name)
exportgraphics(f,fullfile(out,[name '.png']),'Resolution',150);
exportgraphics(f,fullfile(out,[name '.pdf']),'ContentType','vector');close(f);
end
function h=sha256(file)
fid=fopen(file,'rb');assert(fid>=0);md=java.security.MessageDigest.getInstance('SHA-256');
while ~feof(fid),md.update(fread(fid,8*1024*1024,'*uint8'));end
fclose(fid);h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
