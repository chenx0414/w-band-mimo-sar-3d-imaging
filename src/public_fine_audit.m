%% Fixed 3DRIED line: original 4 cm complex coarse observations -> one Tikhonov estimate
clear; close all; clc; total=tic;
root=fileparts(fileparts(mfilename('fullpath')));
out=fullfile(root,'output','public-fine-audit');
storage='/Volumes/wangsr/w-band-sar-study';
if ~exist(storage,'dir'),storage='/Volumes/wangsr/Archive/w-band-sar-study';end
big=fullfile(storage,'results/public-fine-audit');
if ~exist(out,'dir'),mkdir(out);end
if ~exist(big,'dir'),mkdir(big);end
lock=fullfile(storage,'simulation/fine-audit.lock'); jf=java.io.File(lock);
assert(jf.mkdir(),'Another run holds %s; do not remove an active lock.',lock);
lock_guard=onCleanup(@() release_lock(lock));
for name={'COMPLETE.json','failure.json'}
    path=fullfile(out,name{1});if exist(path,'file'),delete(path);end
end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile); diary_guard=onCleanup(@() diary('off'));
fprintf('执行：MATLAB R%s · %s · src/public_fine_audit.m\n',version('-release'),computer);
fprintf('3DRIED indoor measured line audit; not airborne nadir or a 1 m resolution test\n');
fprintf('Started: %s\n',datestr(now,30));
try
    source=[mfilename('fullpath'),'.m']; source_hash=sha256file(source);
    cache=fullfile(storage,'results/public-coarse3d/complex_results.mat');
    baseline=fullfile(root,'src','public_coarse3d.m');
    bm=jsondecode(fileread(fullfile(root,'output','public-coarse3d','metrics.json')));
    assert(strcmp(sha256file(baseline),bm.source_sha256),'Baseline source differs from its cached run.');
    fprintf('SOURCE_SHA256 %s\n',source_hash);
    tick=tic; cache_hash=sha256file(cache);hash_s=toc(tick);
    tick=tic;S=load(cache,'p','C','zplane');p=S.p;load_s=toc(tick);
    cfg=struct('x_m',.060,'z_m',.620,'alpha_relative',.01,'fine_step_m',p.dy, ...
        'point_y_m',[-.080,.040],'complex_tolerance',5e-6,'phase_tolerance_rad',5e-5);
    [dx,ix]=min(abs(p.x-cfg.x_m));[dz,iz]=min(abs(p.z-cfg.z_m));
    assert(dx<1e-10&&dz<1e-10&&abs(S.zplane-cfg.z_m)<1e-10);
    assert(p.n==21&&p.M==36&&p.ny==196&&p.nx==407&&p.nf==256);
    c=reshape(S.C(ix,:,iz),[],1);clear S;
    yf=(p.y(1):cfg.fine_step_m:p.y(end)).';
    L=(p.n-1)*p.dy;lambda_min=p.c/max(p.f);
    edge=(L/2)^2/(hypot(cfg.z_m,L/2)+cfg.z_m);
    pred=struct('window_span_m',L,'window_points',p.n,'window_step_m',p.step*p.dy, ...
        'observations',p.M,'unknown_coefficients',numel(yf),'rank_upper_bound',p.M, ...
        'center_phase_highest_frequency_rad',4*pi*edge/lambda_min, ...
        'nominal_coarse_scale_m',(p.c/p.fc)*cfg.z_m/(2*L), ...
        'nominal_full_bp_scale_m',(p.c/p.fc)*cfg.z_m/(2*(p.ay(end)-p.ay(1))), ...
        'model','Unit point coefficients restricted to x=0.060 m and z=0.620 m; extended off-line scatter is model mismatch.');
    assert(pred.center_phase_highest_frequency_rad<pi/2);
    writejson(fullfile(out,'predictions.json'),struct('settings',cfg,'prediction',pred));
    writetable(struct2table(pred),fullfile(out,'predictions.csv'));
    fprintf('PREDICTIONS_WRITTEN: %d observations, %d coefficients, %.6f rad centre curvature\n',p.M,numel(yf),pred.center_phase_highest_frequency_rad);

    %% Backend receives only the fixed coarse line and metadata; no raw or BP is loaded
    tick=tic;A=coarse_operator(p,cfg,yf);operator_s=toc(tick);
    tick=tic;[F,invinfo]=tikhonov(A,c,cfg.alpha_relative);inverse_s=toc(tick);
    assert(invinfo.rank>1,'Repeated-row or otherwise degenerate forward operator.');
    assert(norm(diff(A,1,1),'fro')/norm(A,'fro')>.01,'Window centres are absent from the operator.');
    model_residual=norm(A*F-c)/norm(c);
    fprintf('BACKEND_DONE: operator rank %d, measured relative complex residual %.6f\n',invinfo.rank,model_residual);

    %% Independent nonzero point checks: generate raw spheres, slide, FFT, interpolate
    tick=tic;validation=[];Ctest=complex(zeros(p.M,2));Ftest=complex(zeros(numel(yf),2));
    for t=1:numel(cfg.point_y_m)
        yt=cfg.point_y_m(t);[dist,k]=min(abs(yf-yt));assert(dist<1e-10);
        d=synthetic_frontend(p,cfg,yt);a=A(:,k);
        rel=norm(d-a)/norm(d);mask=abs(d)>.05*max(abs(d));
        phase=max(abs(angle(d(mask).*conj(a(mask)))));
        [ft,~]=tikhonov(A,d,cfg.alpha_relative);[~,kp]=max(abs(ft));
        row=struct('true_y_m',yt,'estimated_peak_y_m',yf(kp), ...
            'complex_relative_error',rel,'maximum_phase_error_rad',phase, ...
            'peak_position_error_m',abs(yf(kp)-yt),'amplitude_or_phase_fit_used',false); %#ok<SAGROW>
        validation=[validation;row]; %#ok<AGROW>
        Ctest(:,t)=d;Ftest(:,t)=ft;
        fprintf('POINT y=%+.3f: complex error %.3g, phase %.3g rad, recovered y=%+.3f\n',yt,rel,phase,yf(kp));
    end
    writetable(struct2table(validation),fullfile(out,'operator_checks.csv'));
    assert(all([validation.complex_relative_error]<cfg.complex_tolerance),'Discrete forward complex check failed.');
    assert(all([validation.maximum_phase_error_rad]<cfg.phase_tolerance_rad),'Discrete forward phase check failed.');
    assert(all([validation.peak_position_error_m]<=cfg.fine_step_m+1e-10),'Nonzero point peak check failed.');
    diagnostic_s=toc(tick);

    %% Independent reference only: same retained raw observations, same fixed coordinates
    tick=tic;R=load(cache,'D');raw_load_s=toc(tick);
    assert(isequal(size(R.D),[p.nx*p.ny,p.nf]));
    tick=tic;B=full_bp_line(R.D,p,cfg,yf);bp_s=toc(tick);clear R;
    shared=max(abs([c;F;B]));assert(isfinite(shared)&&shared>0);
    quality=struct('measured_forward_relative_residual',model_residual, ...
        'coarse_peak_amplitude',max(abs(c)),'fine_peak_amplitude',max(abs(F)), ...
        'bp_peak_amplitude',max(abs(B)),'shared_display_amplitude',shared, ...
        'fine_vs_bp_complex_relative_difference',norm(F-B)/norm(B), ...
        'interpretation','No scene truth; differences and the model residual are diagnostics, not resolution or accuracy.');
    costs=struct('input_hash_s',hash_s,'coarse_load_s',load_s,'operator_s',operator_s, ...
        'inverse_s',inverse_s,'synthetic_diagnostics_s',diagnostic_s,'reference_raw_load_s',raw_load_s, ...
        'reference_bp_s',bp_s,'backend_complex_inputs',numel(c),'backend_coefficients',numel(F), ...
        'operator_complex_entries',numel(A),'original_frequency_payload',p.nx*p.ny*p.nf, ...
        'window_frequency_payload',p.nx*p.M*p.nf,'window_payload_ratio',p.M/p.ny);
    writetable(table(p.y(:),real(c),imag(c),real(A*F),imag(A*F), ...
        'VariableNames',{'y_m','coarse_real','coarse_imag','predicted_coarse_real','predicted_coarse_imag'}),fullfile(out,'coarse.csv'));
    writetable(table(yf,real(F),imag(F),real(B),imag(B), ...
        'VariableNames',{'y_m','fine_real','fine_imag','bp_real','bp_imag'}),fullfile(out,'profiles.csv'));

    %% Common scale, original coarse positions; no interpolation masquerades as new data
    set(groot,'defaultFigureVisible','off','defaultFigureColor','w','defaultAxesFontSize',10);
    f=figure('Position',[50,50,1150,650]);tiledlayout(2,2,'TileSpacing','compact');
    nexttile;stem(p.y,abs(c)/shared,'filled','MarkerSize',3);hold on;
    plot(yf,abs(F)/shared,'b',yf,abs(B)/shared,'k');grid on;
    xlabel('y (m)');ylabel('Amplitude / common maximum');title('Fixed x=0.060 m, z=0.620 m');
    legend('Original 36 coarse samples','Tikhonov point coefficients','Raw Full BP','Location','best');
    nexttile;plot(p.y,db(c,shared),'o',yf,db(F,shared),'b',yf,db(B,shared),'k');grid on;ylim([-45,0]);
    xlabel('y (m)');ylabel('dB / common maximum');title('Same amplitude reference');
    nexttile;plot(p.y,real(c),'o-',p.y,real(A*F),'x-');grid on;
    xlabel('Window centre y (m)');ylabel('Real amplitude');title(sprintf('Forward residual %.3f',model_residual));legend('Measured coarse','A times estimate');
    nexttile;plot(p.y,imag(c),'o-',p.y,imag(A*F),'x-');grid on;
    xlabel('Window centre y (m)');ylabel('Imaginary amplitude');title('No fitted phase or amplitude alignment');
    saveplot(f,out,'comparison');
    f=figure('Position',[50,50,1100,390]);tiledlayout(1,2,'TileSpacing','compact');
    for t=1:2
        nexttile;[~,k]=min(abs(yf-cfg.point_y_m(t)));
        plot(p.y,abs(Ctest(:,t)),'o',p.y,abs(A(:,k)),'x',yf,abs(Ftest(:,t)),'b');hold on;
        xline(cfg.point_y_m(t),'k--');grid on;xlabel('y (m)');ylabel('Unit-target amplitude');
        title(sprintf('Independent point y=%+.3f m; complex error %.2g',cfg.point_y_m(t),validation(t).complex_relative_error));
        legend('Raw -> original coarse frontend','Discrete operator column','Fixed Tikhonov estimate','Truth');
    end
    saveplot(f,out,'synthetic_checks');

    %% Bind inputs, code and generated products; completion is written last
    result=fullfile(big,'results.mat');save(result,'p','cfg','yf','c','A','F','B','Ctest','Ftest','validation','quality','costs','invinfo');
    assert(strcmp(source_hash,sha256file(source)),'Source changed while running; rerun before accepting.');
    input=struct('cache_file',cache,'cache_sha256',cache_hash,'baseline_source_sha256',bm.source_sha256, ...
        'original_raw_file',bm.raw_file,'original_raw_sha256_from_baseline',bm.raw_sha256, ...
        'frequency_assumption',p.frequency_assumption,'slice_selection','Fixed x=0.060; z=0.620 inherited from previous BP-energy-selected reference plane.');
    names={'predictions.json','predictions.csv','operator_checks.csv','coarse.csv','profiles.csv', ...
        'comparison.png','comparison.pdf','synthetic_checks.png','synthetic_checks.pdf'};
    artifacts=struct('name',{},'sha256',{});
    for t=1:numel(names)
        path=fullfile(out,names{t});assert(exist(path,'file')==2);
        artifacts(end+1)=struct('name',names{t},'sha256',sha256file(path)); %#ok<SAGROW>
    end
    metrics=struct('source_sha256',source_hash,'matlab_release',version('-release'),'platform',computer, ...
        'settings',cfg,'inputs',input,'prediction',pred,'validation',validation,'inverse',invinfo, ...
        'quality',quality,'costs',costs,'result_file',result,'result_sha256',sha256file(result), ...
        'artifacts',artifacts,'total_seconds',toc(total),'complete',true);
    writejson(fullfile(out,'metrics.json'),metrics);
    writejson(fullfile(out,'COMPLETE.json'),struct('complete',true,'source_sha256',source_hash, ...
        'metrics_sha256',sha256file(fullfile(out,'metrics.json')),'finished',datestr(now,30)));
    fprintf('PUBLIC_FINE_AUDIT_COMPLETE in %.3f s; source %s\n',metrics.total_seconds,source_hash);diary off;
catch err
    fprintf(2,'PUBLIC_FINE_AUDIT_FAILED: %s\n',err.message);
    writejson(fullfile(out,'failure.json'),struct('identifier',err.identifier,'message',err.message,'time',datestr(now,30)));
    diary off;clear diary_guard lock_guard;rethrow(err);
end
clear diary_guard lock_guard;

%% Local functions: exact finite frontend and a separately executed FFT frontend
function A=coarse_operator(p,cfg,yf)
    d=(p.ay(:)-yf.')/p.dy;assert(max(abs(d(:)-round(d(:))))<1e-8);
    [du,~,map]=unique(round(d(:)));map=reshape(map,p.ny,numel(yf));
    R0=hypot(p.ax(:)-cfg.x_m,cfg.z_m);ind=(R0-p.rfirst)/p.dr+1;
    lo=floor(ind);t=ind-lo;rlo=p.rfirst+(lo-1)*p.dr;
    assert(all(lo>=1&lo<p.nfft));fb=p.qf(:).'*p.df;
    assert(max(abs(p.f(:).'-p.fc-fb))<.01,'Frequency axis differs from FFT convention.');
    H=((1-t).*exp(-1i*4*pi/p.c*rlo*fb)+t.*exp(-1i*4*pi/p.c*(rlo+p.dr)*fb));
    H=H.*exp(-1i*4*pi*p.fc/p.c*R0).*p.wf(:).'/sum(p.wf);
    kernel=complex(zeros(numel(du),1));
    for k=1:numel(du)
        R=hypot(R0,du(k)*p.dy);
        kernel(k)=sum(sum(H.*exp(1i*4*pi/p.c*R*p.f)))/p.nx;
    end
    raw_response=kernel(map);A=complex(zeros(p.M,numel(yf)));
    for m=1:p.M,A(m,:)=mean(raw_response(p.starts(m)+(0:p.n-1),:),1);end
end
function [f,info]=tikhonov(A,d,alpha)
    [U,S,V]=svd(A,'econ');s=diag(S);mu=alpha*s(1)^2;
    f=V*((s./(s.^2+mu)).*(U'*d));
    info=struct('alpha_relative',alpha,'lambda_absolute',mu,'rank',sum(s>max(size(A))*eps(s(1))), ...
        'singular_values',s,'condition_row_space',s(1)/s(end));
end
function d=synthetic_frontend(p,cfg,yt)
    d=complex(zeros(p.M,1));
    for first=1:32:p.nx
        ids=first:min(first+31,p.nx);nr=numel(ids);
        R=sqrt((p.ax(ids).'-cfg.x_m).^2+(p.ay-yt).^2+cfg.z_m^2);
        E=reshape(single(exp(1i*4*pi/p.c*R(:)*p.f)),nr,p.ny,p.nf);
        prefix=cat(2,complex(zeros(nr,1,p.nf,'like',E)),cumsum(E,2));
        Z=(prefix(:,p.starts+p.n,:)-prefix(:,p.starts,:))/p.n;
        P=reshape(profiles(reshape(Z,nr*p.M,p.nf),p),p.nfft,nr,p.M);
        R0=hypot(p.ax(ids)-cfg.x_m,cfg.z_m);ind=(R0-p.rfirst)/p.dr+1;
        lo=floor(ind);t=ind-lo;ix=lo+(0:nr-1)*p.nfft;
        carrier=exp(-1i*4*pi*p.fc*R0/p.c);
        for m=1:p.M
            v=P(:,:,m);v=v(ix).*(1-t)+v(ix+1).*t;
            d(m)=d(m)+sum(v.*carrier)/p.nx;
        end
    end
end
function P=profiles(E,p)
    spec=complex(zeros(p.nfft,size(E,1)));
    spec(mod(p.qf,p.nfft)+1,:)=double(E.').*p.wf;
    P=fftshift(fft(spec,[],1),1)/sum(p.wf);
end
function B=full_bp_line(D,p,cfg,yf)
    [ax,ay]=ndgrid(p.ax,p.ay);ax=ax(:);ay=ay(:);B=complex(zeros(numel(yf),1));
    for first=1:p.raybatch:size(D,1)
        ids=first:min(first+p.raybatch-1,size(D,1));nr=numel(ids);P=profiles(D(ids,:),p);
        R=sqrt((cfg.x_m-ax(ids).').^2+(yf-ay(ids).').^2+cfg.z_m^2);
        ind=(R-p.rfirst)/p.dr+1;lo=floor(ind);t=ind-lo;
        assert(all(lo(:)>=1&lo(:)<p.nfft));ix=lo+(0:nr-1)*p.nfft;
        v=P(ix).*(1-t)+P(ix+1).*t;
        B=B+sum(v.*exp(-1i*4*pi*p.fc*R/p.c),2)/size(D,1);
    end
end
function z=db(x,ref)
    z=20*log10(max(abs(x)/ref,1e-6));
end
function saveplot(f,out,name)
    exportgraphics(f,fullfile(out,[name,'.png']),'Resolution',150);
    exportgraphics(f,fullfile(out,[name,'.pdf']),'ContentType','vector');close(f);
end
function writejson(path,value)
    text=jsonencode(value,'PrettyPrint',true);fid=fopen(path,'w');assert(fid>=0,'Cannot write %s',path);
    guard=onCleanup(@() fclose(fid));fwrite(fid,text,'char');
end
function h=sha256file(path)
    fid=fopen(path,'rb');assert(fid>=0,'Cannot read %s',path);guard=onCleanup(@() fclose(fid));
    md=java.security.MessageDigest.getInstance('SHA-256');
    while ~feof(fid),md.update(fread(fid,1048576,'*uint8'));end
    h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
function release_lock(path)
    if exist(path,'dir'),rmdir(path);end
end
