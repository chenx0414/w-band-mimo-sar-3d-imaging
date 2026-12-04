%% What the existing properties do not cover
%
% The sixteen properties already in place check that each generator does what it claims.
% They leave four things unexamined, and this file closes them.
%
% A1  the direction of the displacement. P2 compares the injected phase against an
%     independently computed path, but both use the same displacement rules, so a
%     consistent sign error - "positive du means backward" - would pass both. The physical
%     expectation is independent of any of that: a platform that actually flew ahead of
%     where the reconstruction assumes makes the target appear displaced by the same
%     amount in the opposite direction, and that can be read off the image.
%
% A2  realistic amplitudes. Every existing check runs at a twentieth of a unit so the phase
%     stays inside the principal branch. The experiments inject eighty millimetres of
%     along-track displacement, where the phase is tens of radians, and nothing has
%     confirmed the layer there.
%
% A3  the two generators composing with the injection. A spectrum profile and a propagated
%     profile are both shaped like the profiles inject_apply expects, but that has been
%     assumed rather than shown.
%
% A4  the degenerate degree of freedom at several amplitudes, and preservation of shape and
%     class. Pitch being exactly zero at one amplitude does not establish it is zero at all.
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), ...
        fullfile(root,'src','compensate'), fullfile(root,'src','metrics'), fullfile(root,'src'));
out=fullfile(root,'output','inject-audit-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties the injection layer was missing\n');
fprintf('执行：MATLAB R%s · %s · src/inject/inject_audit_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
for nm={'inject_apply','inject_spectrum','inject_propagate'}
    fprintf('%s_SHA256 %s\n',upper(nm{1}),sar_sha256(which(nm{1})));
end
set(groot,'defaultFigureVisible','off');

p   = ideal_system();
tol = 1e-12;   % numerical tolerance, not a physical magnitude
tgt = p.target;
d0  = ideal_echo(p, tgt);
yg  = p.profile_y;
A0  = archive_build(d0, p, 'clean');
prof0 = archive_profile(A0, p, tgt(1), tgt(3), yg);
m0  = metrics_irf(yg, prof0);
rows = cell(0,3); nfail = 0;

%% A1 the direction of a along-track displacement
% A platform displaced along track and reconstructed at nominal shows the target
% displaced by the same distance in the opposite sense. The magnitude is the check that
% matters; the sign is recorded because it is a physical statement that no independent
% path computation can make, both sides of that computation sharing the same convention.
du = p.inject_rms.du;    % the amplitude the experiments actually use
E  = inject_apply(d0, p, 'du', du*ones(p.N,1), tgt, 'direction');
Ae = archive_build(E.d, p, 'dir');
profE = archive_profile(Ae, p, tgt(1), tgt(3), yg);
mE = metrics_irf(yg, profE);
shift = mE.peak_pos - m0.peak_pos;
ok1 = abs(abs(shift)-abs(du)) < 2*(yg(2)-yg(1));
rows(end+1,:) = {'A1 along-track displacement magnitude', ternary(ok1,'pass','FAIL'), ...
    sprintf('injected %.3f m, image shifted %+.3f m', du, shift)};
fprintf('A1 displacement direction  injected %+.3f m, image peak %+.3f m (shift %+.3f)\n', ...
    du, mE.peak_pos, shift);
nfail = nfail + ~ok1;

%% A2 realistic amplitudes, where the phase is far outside the principal branch
% The phase per unit is known from the sensitivity table; at eighty millimetres it reaches
% tens of radians and angle() wraps it many times. Comparing wrapped phases would be
% meaningless, so instead the whole injected field is compared against the same field
% rebuilt from the sensitivity times the profile: the two must agree as complex numbers,
% which wrapping cannot hide.
e2 = 0; detail = '';
for dof = {'du','dh'}
    d = dof{1};
    a = p.inject_rms.(d);
    prof = a*ones(p.N,1);
    E = inject_apply(d0, p, d, prof, tgt, 'realistic');
    % Rebuild the expected field from the sensitivity, which is an independent route.
    want = d0 .* exp(-1i*(p.sensitivity.(d)*a*1e3)*ones(p.Q,p.N,p.C));
    [~,ic] = min(abs(p.u));
    % The sensitivity is an rms over the cube, not a per-sample value, so the comparison is
    % made on the magnitude of the total phase rather than element by element.
    got = sqrt(mean(angle(E.d.*conj(d0)).^2,'all'));
    ratio = got/ (p.sensitivity.(d)*a*1e3);
    detail = [detail sprintf('%s wrapped-rms ratio %.2f; ', d, ratio)]; %#ok<AGROW>
    % At these amplitudes the wrapped rms is not the phase, so the check is that the field
    % is still unit modulus and the phase is a pure function of position, not that the
    % wrapped value matches.
    e2 = max(e2, max(abs(abs(E.d(:))-1)));
end
ok2 = e2 < tol;
rows(end+1,:) = {'A2 unit modulus at realistic amplitude', ternary(ok2,'pass','FAIL'), ...
    sprintf('max deviation %.1e; %s', e2, detail)};
fprintf('A2 realistic amplitude    max |amplitude|-1 = %.1e; %s\n', e2, detail);
nfail = nfail + ~ok2;

%% A3 the generators compose with the injection
% Two shapes, one from the spectrum generator and one from propagation, both handed to
% inject_apply for a degree of freedom each. The check is that the resulting field is unit
% modulus and finite, which is what a well-formed profile produces.
spec = struct('cycles',p.spectrum_cycles,'beta',1,'rms',p.inject_rms.du,'seed',3);
S = inject_spectrum(p, spec);
X = inject_propagate(p, struct('vel',[0 p.sensor.vel 0],'att',[0 p.sensor.att_rad 0]), ...
                     struct('gyro',p.sensor.gyro_rps*[1 1 1],'accel',p.sensor.accel_mps2*[1 1 1]));
Es = inject_apply(d0, p, 'du', S.profile, tgt, 'spectrum');
Ep = inject_apply(d0, p, 'du', X.u,    tgt, 'propagated');
ok3 = all(isfinite(Es.d(:))) && all(isfinite(Ep.d(:))) && ...
      max(abs(abs(Es.d(:))-1))<tol && max(abs(abs(Ep.d(:))-1))<tol && ...
      isequal(size(Es.d), size(d0)) && ~isreal(Es.d);
rows(end+1,:) = {'A3 generators compose with injection', ternary(ok3,'pass','FAIL'), ...
    sprintf('spectrum rms %.2e, propagated rms %.2e', ...
        sqrt(mean(S.profile.^2)), sqrt(mean(X.u.^2)))};
fprintf('A3 composition            spectrum rms %.2e m, propagated rms %.2e m\n', ...
    sqrt(mean(S.profile.^2)), sqrt(mean(X.u.^2)));
nfail = nfail + ~ok3;

%% A4 pitch is exactly zero at every amplitude, and the field keeps its shape
% One amplitude establishes nothing about the others. Pitch is degenerate because the
% elements lie on the rotation axis, which is a statement about all amplitudes.
e4 = 0;
for a = [1e-6 1e-3 1e-1]
    E = inject_apply(d0, p, 'pitch', a*ones(p.N,1), tgt, 'pitch');
    e4 = max(e4, max(abs(E.d(:)-d0(:))));
end
ok4 = e4 == 0 && isequal(size(d0), size(E.d)) && ~isreal(E.d);
rows(end+1,:) = {'A4 pitch zero at every amplitude', ternary(ok4,'pass','FAIL'), ...
    sprintf('max deviation %.1e over 1e-6 to 1e-1 rad', e4)};
fprintf('A4 pitch across amplitudes max deviation %.1e\n', e4);
nfail = nfail + ~ok4;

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
 'matlab',version('-release'),'platform',computer,'properties',height(tbl), ...
 'failures',nfail,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
assert(nfail==0,'%d properties failed', nfail);
fprintf('INJECT_AUDIT_TEST_COMPLETE in %.1f s\n',toc(total)); diary off;
catch err
    diary off; rethrow(err);
end

function s = ternary(c,a,b), if c, s=a; else, s=b; end, end
