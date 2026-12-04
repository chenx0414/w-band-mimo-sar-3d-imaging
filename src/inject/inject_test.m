%% Properties the injection layer must satisfy
%
% Injection is the interface between the ideal world and the perturbed one, so its
% requirements are unusually strict: an injection that is subtly wrong makes every
% downstream number describe geometry that never existed, and it does so silently
% because a perturbed echo still looks like an echo.
%
% Written before the layer was trusted. Five properties, each stating where its
% expectation comes from rather than reading it off the current output.
%
%   P1  zero amplitude leaves the echo bit-identical, for every degree of freedom
%   P2  the injected phase equals -k times the change in two-way path, recomputed by an
%       independent route, for every degree of freedom
%   P3  pitch is degenerate: elements lie on its rotation axis, so nothing moves
%   P4  the phase per unit amplitude reproduces the measured sensitivity table
%   P5  the type refuses a degree of freedom it does not know, and a profile of the
%       wrong length
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), fullfile(root,'src'));
out=fullfile(root,'output','inject-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the error injection layer\n');
fprintf('执行：MATLAB R%s · %s · src/inject/inject_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
for nm={'inject_apply','inject_type','ideal_system'}
    fprintf('%s_SHA256 %s\n',upper(nm{1}),sar_sha256(which(nm{1})));
end
set(groot,'defaultFigureVisible','off');

p = ideal_system();
tgt = p.target;
d0  = ideal_echo(p, tgt);
dofs = {'du','dx','dh','roll','pitch','yaw'};
units = struct('du','mm','dx','mm','dh','mm','roll','mrad','pitch','mrad','yaw','mrad');
% One unit of each degree of freedom in its own natural scale, and a fraction of it used
% for measurement. The phase must stay well inside the principal branch or angle() wraps
% it: one millimetre of vertical displacement is 3.93 rad, past pi, and the wrapped value
% is not the increment. Measuring at a twentieth of a unit keeps every phase below 0.2 rad
% and the result is scaled back, with linearity itself checked by the comparison.
unit  = struct('du',1e-3,'dx',1e-3,'dh',1e-3,'roll',1e-3,'pitch',1e-3,'yaw',1e-3);
frac  = 1/20;

rows = cell(0,3); nfail = 0;

%% P1 zero amplitude is the identity, bit for bit
e1 = 0;
for i=1:numel(dofs)
    E = inject_apply(d0, p, dofs{i}, zeros(p.N,1), tgt, 'zero');
    e1 = max(e1, max(abs(E.d(:)-d0(:))));
end
rows(end+1,:) = {'P1 zero amplitude is identity', ternary(e1==0,'pass','FAIL'), sprintf('%.1e',e1)};
fprintf('P1 zero identity            max deviation %.1e\n', e1);
nfail = nfail + ~(e1==0);

%% P2 phase equals -k times the independent path change
% The independent route computes element positions after the same displacement and forms
% the distance with hypot, without the rationalised expression used in generation.
e2 = 0; worst = '';
for i=1:numel(dofs)
    a = unit.(dofs{i})*frac;
    prof = a*linspace(-1,1,p.N)';
    E  = inject_apply(d0, p, dofs{i}, prof, tgt, 'sweep');
    Phi = angle(E.d .* conj(d0));
    want = -reshape(p.k,[],1,1) .* reshape(indep_delta(p, tgt, dofs{i}, prof), 1, p.N, p.C);
    r = max(abs(angle(exp(1i*(Phi-want)))),[],'all');
    if r>e2, e2=r; worst=dofs{i}; end
end
rows(end+1,:) = {'P2 phase equals independent path', ternary(e2<1e-7,'pass','FAIL'), ...
    sprintf('%.1e rad (%s)',e2,worst)};
fprintf('P2 phase vs independent     max %.1e rad (%s)\n', e2, worst);
nfail = nfail + ~(e2<1e-7);

%% P3 pitch is degenerate
% The array runs along x and pitch rotates about x, so every element sits on the
% rotation axis. A non-zero effect means the rotation is being applied about the wrong
% axis, which is exactly the error section 10 of the note records having made once.
Ep = inject_apply(d0, p, 'pitch', unit.pitch*frac*ones(p.N,1), tgt, 'degenerate');
e3 = max(abs(Ep.d(:)-d0(:)));
rows(end+1,:) = {'P3 pitch degenerate', ternary(e3==0,'pass','FAIL'), sprintf('%.1e',e3)};
fprintf('P3 pitch degeneracy         max deviation %.1e\n', e3);
nfail = nfail + ~(e3==0);

%% P4 the phase per unit amplitude reproduces the sensitivity table exactly
% The table is now produced by metrics_sensitivity, which runs this same injection rather
% than repeating the geometry in a second piece of code. The two therefore agree to
% rounding, and the tolerance reflects that: one tenth of a percent, not the factor of two
% that was needed while the table carried a four-thirds error from pairing 24 channels
% instead of 576 pairs.
%
% The comparison is worth keeping even though both sides share a code path, because it
% pins the *stored* constants. If someone edits p.sensitivity, or changes the injection and
% forgets to regenerate the table, this is what notices.
e4 = 0; detail = ''; worst = 0;
for i=1:numel(dofs)
    dof = dofs{i};
    a = unit.(dof)*frac;
    E = inject_apply(d0, p, dof, a*ones(p.N,1), tgt, 'unit');
    Phi = angle(E.d .* conj(d0));
    got = sqrt(mean(Phi(:).^2));
    want = p.sensitivity.(dof)*a*1e3;      % table is per unit, measured at frac of one
    if strcmp(dof,'pitch')
        ok = (got==0 && want==0);
        if ~ok, e4=1; detail=[detail sprintf('%s must be 0, got %.2e; ',dof,got)]; end
    else
        dev = abs(got-want)/want;
        worst = max(worst, dev);
        ok = dev < 1e-3;
        if ~ok, e4=1; end
        detail = [detail sprintf('%s %.2e ', dof, dev)]; %#ok<AGROW>
    end
end
rows(end+1,:) = {'P4 sensitivity table reproduced', ternary(e4==0,'pass','FAIL'), ...
    sprintf('worst relative %.2e: %s', worst, detail)};
fprintf('P4 sensitivity table        worst relative %.2e\n', worst);
fprintf('   %s\n', detail);
nfail = nfail + ~(e4==0);

%% P5 the type refuses what it does not know
nbad = 3; refused = 0;
try, inject_apply(d0, p, 'wobble', zeros(p.N,1), tgt, 'bad'); catch, refused=refused+1; end
try, inject_type(d0, 'du', zeros(p.N-1,1), 'short');    catch, refused=refused+1; end
try, inject_type(d0, 'du', inf(p.N,1), 'infinite');     catch, refused=refused+1; end
rows(end+1,:) = {'P5 type refuses malformed input', ternary(refused==nbad,'pass','FAIL'), sprintf('%d of 3',refused)};
fprintf('P5 malformed input refused  %d of %d\n', refused, nbad);
nfail = nfail + ~(refused==nbad);

%% Summary
tbl = cell2table(rows,'VariableNames',{'property','outcome','detail'});
writetable(tbl,fullfile(out,'properties.csv'));
disp(tbl);
fprintf('%d properties, %d failed\n', height(tbl), nfail);

art = dir(out); artifacts = struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext] = fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1) = struct('name',art(j).name, ...
            'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
m = struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'matlab',version('-release'),'platform',computer,'properties',height(tbl), ...
 'failures',nfail,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
assert(nfail==0,'%d properties failed', nfail);
fprintf('INJECT_TEST_COMPLETE in %.1f s\n',toc(total)); diary off;
catch err
    diary off; rethrow(err);
end

function s = ternary(c,a,b), if c, s=a; else, s=b; end, end

function D = indep_delta(p, tgt, dof, prof)
% Change in two-way path from the displacement, computed without the rationalised
% expression the generator uses: element positions after the displacement, then hypot.
D = zeros(p.N, p.C);
for l = 1:p.N
    a = prof(l);
    for leg = 1:2
        if leg==1, e = p.txv; else, e = p.rxv; end
        switch dof
            case 'du',    ex=e;        ey=a;        ez=0;
            case 'dx',    ex=e+a;      ey=0;        ez=0;
            case 'dh',    ex=e;        ey=0;        ez=a;
            case 'roll',  ex=cos(a)*e; ey=0;        ez=-sin(a)*e;
            case 'pitch', ex=e;        ey=0;        ez=0;
            case 'yaw',   ex=cos(a)*e; ey=sin(a)*e; ez=0;
        end
        R  = p.H - tgt(3);
        dyN = p.u(l) - tgt(2);
        % An element lifted by ez sits at height H+ez, so the vertical separation from
        % the target is R+ez. Writing R-ez reverses it, and the resulting phase disagrees
        % with the generator by twice the increment.
        dNew = hypot(hypot(tgt(1)-ex, dyN+ey), R+ez);
        dOld = hypot(hypot(tgt(1)-e,  dyN),    R);
        D(l,:) = D(l,:) + (dNew - dOld);
    end
end
end
