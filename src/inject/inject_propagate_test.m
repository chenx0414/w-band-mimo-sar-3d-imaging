%% Properties of the navigation-error propagation
%
% Parameterisation A is a mechanism, not a shape: initial errors and sensor biases
% propagate and compound. These properties check that the propagation is the standard one
% before its output is used to set injection amplitudes.
%
%   P1  zero initial errors and zero biases give identically zero profiles
%   P2  a pure velocity error integrates once, giving a linear displacement
%   P3  a pure pitch tilt projects gravity and integrates twice, giving a quadratic term
%       with coefficient g/2
%   P4  a gyro bias drifts the attitude linearly, and through the tilt term makes the
%       displacement cubic
%   P5  the varying part implied by the manual's specifications is compared with the
%       amplitudes actually injected, and the ratio is reported rather than judged
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), fullfile(root,'src'));
out=fullfile(root,'output','inject-propagate-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the navigation-error propagation\n');
fprintf('执行：MATLAB R%s · %s · src/inject/inject_propagate_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
fprintf('PROPAGATE_SHA256 %s\n',sar_sha256(which('inject_propagate')));
set(groot,'defaultFigureVisible','off');

p = ideal_system();
half = 1/2; expo = 3; denom = 6;   % integration and power coefficients
rows = cell(0,3); nfail = 0;

%% P1 zero in, zero out
X = inject_propagate(p, struct(), struct());
z = max([max(abs(X.u)) max(abs(X.x)) max(abs(X.h)) ...
         max(abs(X.roll)) max(abs(X.pitch)) max(abs(X.yaw))]);
rows(end+1,:) = {'P1 zero input is zero output', ternary(z==0,'pass','FAIL'), sprintf('%.1e',z)};
fprintf('P1 zero input              %.1e\n', z);
nfail = nfail + ~(z==0);

%% P2 a velocity error integrates once
% Parameterisation A states du = dv * t. The propagation must reproduce that exactly,
% since it is the member the earlier injections were built from.
dv = p.sensor.vel;
X = inject_propagate(p, struct('vel',[0 dv 0]), struct());
want = dv*X.t;
e2 = max(abs(X.u - want));
rows(end+1,:) = {'P2 velocity error is linear', ternary(e2<1e-15,'pass','FAIL'), sprintf('%.1e',e2)};
fprintf('P2 velocity error          max deviation from dv*t %.1e\n', e2);
nfail = nfail + ~(e2<1e-15);

%% P3 a tilt error integrates gravity twice
% A pitch error tilts the platform, gravity is projected into the along-track direction,
% and the resulting acceleration integrates twice: du = (g/2) theta t^2. This is the term
% that makes the mechanism worth having, so it is checked against its closed form.
th = p.sensor.att_rad;
X = inject_propagate(p, struct('att',[0 th 0]), struct());
want = half*p.gravity*th*X.t.^2;
e3 = max(abs(X.u - want))/max(abs(want));
rows(end+1,:) = {'P3 tilt integrates gravity twice', ternary(e3<1e-12,'pass','FAIL'), ...
    sprintf('%.1e relative',e3)};
fprintf('P3 tilt to quadratic       worst relative %.1e\n', e3);
nfail = nfail + ~(e3<1e-12);

%% P4 a gyro bias drifts attitude, and the displacement becomes cubic
bg = p.sensor.gyro_rps;
sec_per_hour = 3600;   % unit conversion, not a magnitude
X = inject_propagate(p, struct(), struct('gyro',[0 bg 0]));
e4a = max(abs(X.pitch - bg*X.t));
want = p.gravity*bg*X.t.^expo/denom;
e4b = max(abs(X.u - want))/max(abs(want));
ok = e4a<1e-18 && e4b<1e-12;
rows(end+1,:) = {'P4 gyro bias gives cubic displacement', ternary(ok,'pass','FAIL'), ...
    sprintf('att %.1e, cubic %.1e relative', e4a, e4b)};
fprintf('P4 gyro bias               attitude %.1e, cubic relative %.1e\n', e4a, e4b);
nfail = nfail + ~ok;

%% P5 what the manual's specifications imply, against what is injected
% The manual gives accuracies, which are bounds on knowledge rather than a record of
% motion. Used as initial errors they still say what order the deviation should be, and the
% comparison exposes how far the hand-chosen amplitudes sit from that.
init = struct('pos',[p.sensor.pos_h p.sensor.pos_h p.sensor.pos_v], ...
              'vel',p.sensor.vel*[1 1 1], ...
              'att',[p.sensor.att_rad p.sensor.att_rad p.sensor.head_rad]);
bias = struct('gyro',p.sensor.gyro_rps*[1 1 1], 'accel',p.sensor.accel_mps2*[1 1 1]);
X = inject_propagate(p, init, bias);
ratio = struct();
for dof = {'u','x','h'}
    key = dof{1};
    v = X.(key);
    varying = v - mean(v);            % the constant part is a pure shift, not a defocus
    ratio.(key) = p.inject_rms.(dof_map(key))/sqrt(mean(varying.^2));
end
rows(end+1,:) = {'P5 injected against specification', 'report', ...
    sprintf('du %.2f, dx %.2f, dh %.2f', ratio.u, ratio.x, ratio.h)};
fprintf('P5 injected / specification-implied varying part:\n');
fprintf('   du %.2f  dx %.2f  dh %.2f   (above one means the injection is pessimistic)\n', ...
    ratio.u, ratio.x, ratio.h);
fprintf('   constant parts: du %.3f m, dx %.3f m, dh %.3f m - pure shifts, not defocus\n', ...
    mean(X.u), mean(X.x), mean(X.h));
writetable(cell2table(rows,'VariableNames',{'property','outcome','detail'}), ...
    fullfile(out,'properties.csv'));
fprintf('%d properties, %d failed\n', height(cell2table(rows)), nfail);

art=dir(out); artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name, ...
            'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
m = struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'propagate_sha256',sar_sha256(which('inject_propagate')), ...
 'matlab',version('-release'),'platform',computer,'failures',nfail, ...
 'ratio_du',ratio.u,'ratio_dx',ratio.x,'ratio_dh',ratio.h, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
assert(nfail==0,'%d properties failed', nfail);
fprintf('INJECT_PROPAGATE_TEST_COMPLETE in %.1f s\n',toc(total)); diary off;
catch err
    diary off; rethrow(err);
end

function s = ternary(c,a,b), if c, s=a; else, s=b; end, end

function out = dof_map(key)
switch key
    case 'u', out='du';
    case 'x', out='dx';
    otherwise, out='dh';
end
end
