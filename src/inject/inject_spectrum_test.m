%% Properties of the broadband deviation generator
%
% The generator exists because running one canonical shape per degree of freedom amounts
% to assuming the deviation is that shape. These properties say what it must do before it
% is trusted to replace the single forms.
%
%   P1  the requested rms is achieved, whatever the spectrum or the seed
%   P2  the amplitudes follow the requested power law, recovered by fitting
%   P3  the same seed reproduces the profile bit for bit; a different seed does not
%   P4  one component with zero slope is a pure sinusoid at its own rms
%   P5  zero rms is identically zero, and the spectrum shape is then irrelevant
%   P6  the profile is real, finite and spans the requested track
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), fullfile(root,'src'));
out=fullfile(root,'output','inject-spectrum-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the broadband deviation generator\n');
fprintf('执行：MATLAB R%s · %s · src/inject/inject_spectrum_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
fprintf('SPECTRUM_SHA256 %s\n',sar_sha256(which('inject_spectrum')));
set(groot,'defaultFigureVisible','off');

p = ideal_system();
rows = cell(0,3); nfail = 0;

%% P1 the requested rms is achieved
% Three spectra spanning white to strongly red, and three seeds, because the
% normalisation must not depend on either.
e1 = 0; rms_want = 1e-3;
for beta = [0 1 2]
    for seed = [1 7 13]
        spec = struct('cycles',[1 2 4 8 16 32],'beta',beta,'rms',rms_want,'seed',seed);
        S = inject_spectrum(p, spec);
        e1 = max(e1, abs(S.rms_achieved-rms_want)/rms_want);
    end
end
rows(end+1,:) = {'P1 requested rms achieved', ternary(e1<1e-12,'pass','FAIL'), ...
    sprintf('worst relative %.1e',e1)};
fprintf('P1 rms                     worst relative %.1e\n', e1);
nfail = nfail + ~(e1<1e-12);

%% P2 the amplitudes follow the power law
% The slope of log amplitude against log cycles must be -beta/2. It is read back from the
% returned amplitudes, so a wrong exponent in the generator shows up here rather than being
% hidden in the profile.
e2 = 0; detail = '';
for beta = [0 0.6 1 2]
    spec = struct('cycles',[1 2 4 8 16 32],'beta',beta,'rms',1e-3,'seed',3);
    S = inject_spectrum(p, spec);
    fit = polyfit(log(S.cycles), log(S.amps), 1);
    want = -beta/2;
    e2 = max(e2, abs(fit(1)-want));
    detail = [detail sprintf('beta %.1f: fit %.4f want %.4f; ', beta, fit(1), want)]; %#ok<AGROW>
end
rows(end+1,:) = {'P2 amplitudes follow the power law', ternary(e2<1e-9,'pass','FAIL'), detail};
fprintf('P2 spectrum slope          worst absolute %.1e  %s\n', e2, detail);
nfail = nfail + ~(e2<1e-9);

%% P3 the draw is reproducible and seed-dependent
spec = struct('cycles',[1 3 9 27],'beta',1.5,'rms',2e-3,'seed',42);
A = inject_spectrum(p, spec);
B = inject_spectrum(p, spec);
spec.seed = 43;
C = inject_spectrum(p, spec);
same = max(abs(A.profile-B.profile));
diff_ = max(abs(A.profile-C.profile));
ok = (same==0) && (diff_>0);
rows(end+1,:) = {'P3 reproducible and seed-dependent', ternary(ok,'pass','FAIL'), ...
    sprintf('same seed %.1e, other seed %.1e', same, diff_)};
fprintf('P3 reproducibility         same seed %.1e, other seed %.1e\n', same, diff_);
nfail = nfail + ~ok;

%% P4 a single zero-slope component is a pure sinusoid
% The reason to check this: it is the special case that connects the generator back to the
% single-form injections it replaces, so if the general path is wrong this will not match.
spec = struct('cycles',4,'beta',0,'rms',1e-3,'seed',5);
S = inject_spectrum(p, spec);
w = 2*pi*4*(p.u-p.u(1))/(p.u(end)-p.u(1));
% Fit the exact sinusoid the generator claims it built.
M = [sin(w) cos(w)];
coef = M\S.profile;
resid = max(abs(S.profile - M*coef));
amp = hypot(coef(1),coef(2));
% The amplitude of a unit-rms sinusoid is sqrt(2) only in the continuous limit. Sampling
% 925 points of a four-cycle sinusoid leaves a relative correction of order 1/N, which
% measures 5e-4 here, so the amplitude is compared at 2/N rather than exactly. The
% residual is what proves the profile is a single sinusoid; the amplitude only confirms the
% normalisation is in the right place.
ok = resid<1e-12 && abs(amp-sqrt(2)*1e-3)/(sqrt(2)*1e-3) < 2/p.N;
rows(end+1,:) = {'P4 single component is a sinusoid', ternary(ok,'pass','FAIL'), ...
    sprintf('residual %.1e, amplitude %.6e', resid, amp)};
fprintf('P4 single component        residual %.1e, amplitude %.6e\n', resid, amp);
nfail = nfail + ~ok;

%% P5 zero rms is exactly zero, whatever the spectrum
z = 0;
for beta = [0 1 2]
    S = inject_spectrum(p, struct('cycles',[1 2 4],'beta',beta,'rms',0,'seed',1));
    z = max(z, max(abs(S.profile)));
end
rows(end+1,:) = {'P5 zero rms is exactly zero', ternary(z==0,'pass','FAIL'), sprintf('%.1e',z)};
fprintf('P5 zero rms                max magnitude %.1e\n', z);
nfail = nfail + ~(z==0);

%% P6 the profile is real, finite and the right length
S = inject_spectrum(p, struct('cycles',[1 5 20],'beta',1,'rms',1e-3,'seed',9));
ok = isreal(S.profile) && all(isfinite(S.profile)) && numel(S.profile)==p.N;
rows(end+1,:) = {'P6 real, finite, correct length', ternary(ok,'pass','FAIL'), ...
    sprintf('%d samples', numel(S.profile))};
fprintf('P6 shape                   %d samples, real %d, finite %d\n', ...
    numel(S.profile), isreal(S.profile), all(isfinite(S.profile)));
nfail = nfail + ~ok;

%% Summary
tbl = cell2table(rows,'VariableNames',{'property','outcome','detail'});
writetable(tbl,fullfile(out,'properties.csv'));
disp(tbl);
fprintf('%d properties, %d failed\n', height(tbl), nfail);

art=dir(out); artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name, ...
            'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
m = struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'spectrum_sha256',sar_sha256(which('inject_spectrum')), ...
 'matlab',version('-release'),'platform',computer,'properties',height(tbl), ...
 'failures',nfail,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
assert(nfail==0,'%d properties failed', nfail);
fprintf('INJECT_SPECTRUM_TEST_COMPLETE in %.1f s\n',toc(total)); diary off;
catch err
    diary off; rethrow(err);
end

function s = ternary(c,a,b), if c, s=a; else, s=b; end, end
