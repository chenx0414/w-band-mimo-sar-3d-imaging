%% End to end for all six degrees of freedom
%
% Each degree of freedom runs the same chain:
%
%   ideal echo -> inject -> archive -> compensate from the archive alone -> image
%
% and the question is not whether each one can be corrected but which ones this
% architecture can correct at all. That distinction is the point of the measurement.
%
% Ground-side correction rotates each group sum by one phase, a scalar per group. A
% degree of freedom whose phase depends on the channel cannot be removed by a scalar, no
% matter how well that scalar is estimated, because the error varies across the very
% quantity the correction holds fixed. The phase of each degree of freedom is
%
%   du     -k t (1/d_a + 1/d_b) * du          channel-dependent through the two ranges
%   dx     -k v / d * dx                       linear in the virtual element v
%   dh     -2 k * dh                           common in channel, Q-dependent only
%   roll   k v * phi                           linear in v, the dominant case
%   pitch  0                                   degenerate
%   yaw    -k t v / d * psi                    channel-dependent
%
% so only dh is common-mode. The rest are expected to be partially or wholly out of reach,
% and the measured table says how far each gets.
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','inject'), ...
        fullfile(root,'src','compensate'), fullfile(root,'src','metrics'), fullfile(root,'src'));
out=fullfile(root,'output','integration-e2e');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('End to end across all six degrees of freedom\n');
fprintf('执行：MATLAB R%s · %s · src/integration/integration_e2e_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
set(groot,'defaultFigureVisible','off');

p   = ideal_system();
tgt = p.target;
d0  = ideal_echo(p, tgt);
yg  = p.profile_y;
dofs = {'du','dx','dh','roll','pitch','yaw'};
amp  = struct('du',0.02,'dx',0.02,'dh',2e-4,'roll',1e-3,'pitch',1e-3,'yaw',1e-3);
% Amplitude per degree of freedom chosen at the scale where the effect is visible but the
% phase stays interpretable; see docs/parameters.md for where each scale comes from.

A0 = archive_build(d0, p, 'no error');
mClean = metrics_irf(yg, archive_profile(A0, p, tgt(1), tgt(3), yg));
fprintf('clean archive width %.4f m, PSLR %.2f dB\n', mClean.width_m, mClean.pslr_db);

rows = cell(0,7);
for i=1:numel(dofs)
    dof = dofs{i};
    switch dof
        case 'du',   prof = amp.du*p.u;                 % velocity error
        case 'dx',   prof = amp.dx*ones(p.N,1);         % constant cross-track offset
        case 'dh',   prof = amp.dh*sin(2*pi*4*p.u/p.track_m);   % heave, four cycles
        case 'roll', prof = amp.roll*ones(p.N,1);       % constant roll
        case 'pitch',prof = amp.pitch*ones(p.N,1);      % degenerate
        case 'yaw',  prof = amp.yaw*ones(p.N,1);        % constant yaw
    end
    E  = inject_apply(d0, p, dof, prof, tgt, dof);
    Ae = archive_build(E.d, p, dof);
    % Compensation sees the archive and nothing else.
    P  = compensate_estimate(Ae, p, tgt(1), tgt(3), yg, dof);
    Ax = archive_correct(Ae, P);
    pE = archive_profile(Ae, p, tgt(1), tgt(3), yg);
    pX = archive_profile(Ax, p, tgt(1), tgt(3), yg);
    mE = metrics_irf(yg, pE);
    mX = metrics_irf(yg, pX);
    rE = metrics_residual(d0, E.d, p);
    % Residual after correction, measured against the uncorrected echo so the reduction is
    % attributable to the ground-side operation alone.
    rX = metrics_residual(A0.sums, Ax.sums, p);
    r0 = metrics_residual(A0.sums, Ae.sums, p);
    rows(end+1,:) = {dof, max(abs(prof)), mE.width_m, mX.width_m, ...
        r0.phase_rms_rad, rX.phase_rms_rad, ...
        20*log10(rX.phase_rms_rad/r0.phase_rms_rad)}; %#ok<AGROW>
    fprintf('%-6s amp %8.2e | width %.4f -> %.4f | archive phase %.3e -> %.3e (%.1f dB)\n', ...
        dof, max(abs(prof)), mE.width_m, mX.width_m, ...
        r0.phase_rms_rad, rX.phase_rms_rad, rows{end,7});
end
tbl = cell2table(rows,'VariableNames',{'dof','amplitude','width_before_m', ...
    'width_after_m','archive_phase_before','archive_phase_after','reduction_db'});
writetable(tbl,fullfile(out,'e2e.csv'));
disp(tbl);

%% Every degree of freedom must at least reach the archive and back
% A degree of freedom that crashes or produces a non-finite profile is a wiring fault,
% not a correction limit, and the two must not be confused in the table.
bad = 0;
for i=1:height(tbl)
    if ~isfinite(tbl.width_before_m(i)), bad = bad+1;
        fprintf('  %s did not produce a finite width before correction\n', tbl.dof{i});
    end
end
fprintf('%d degrees of freedom produced no finite uncorrected width\n', bad);

%% Summary of what this architecture can and cannot reach
db_reach = -3;    % decibels of phase reduction counted as reaching the error
reached = {};
for i=1:height(tbl)
    if tbl.reduction_db(i) < db_reach, reached{end+1} = tbl.dof{i}; end %#ok<AGROW>
end
fprintf('degrees of freedom reduced by more than 3 dB: %s\n', strjoin(reached,', '));
fprintf('expected to be out of reach for a scalar-per-group correction: du dx roll yaw\n');

%% Provenance
art=dir(out); artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name, ...
            'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
m = struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'matlab',version('-release'),'platform',computer,'dofs',{dofs}, ...
 'width_clean_m',mClean.width_m,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
fprintf('INTEGRATION_E2E_COMPLETE in %.1f s\n',toc(total)); diary off;
catch err
    diary off; rethrow(err);
end
