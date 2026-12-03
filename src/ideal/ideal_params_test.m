%% Properties of the geometry constructor
%
% ideal_params is the type for geometry: five physical inputs in, one consistent set of
% counts out, every invariant asserted. This checks that the type behaves, which is
% cheaper and far more convincing than checking any single configuration.
%
% Two properties, both required:
%
%   legal    every input set satisfying the stated rules is accepted, and the derived
%            counts agree with their own definitions
%   illegal  every input set violating a rule is rejected, by the assertion meant to
%            catch it
%
% The second property is the one that pays. A validator that silently accepts a bad
% geometry is worse than none, because it gets trusted.
%
% Inputs are chosen in positions rather than round metric values. The along-track spacing
% is 1/66 m, so a block of 0.25 m is 16.5 positions and does not exist; picking round
% numbers would test the rounding rather than the type.
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src'));
out=fullfile(root,'output','ideal-params-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the geometry constructor\n');
fprintf('执行：MATLAB R%s · %s · src/ideal/ideal_params_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
fprintf('CTOR_SHA256 %s\n',sar_sha256(which('ideal_params')));

% The along-track spacing is a system parameter, not something this test may restate.
du = ideal_system().du;
%% Legal: the cross product of sensible values, in positions
tracks_pos = [12*66+1, 14*66+1, 20*66+1];
nbp_set    = [33 66];          % block length in positions
bsp_set    = [1 3 11 33];      % candidate strides, kept when they divide nbp
nblk_set   = [4 8 16];
stepmul    = [1 2 4];          % window stride = k * block stride
rows = cell(0,9); nok = 0;
for Np = tracks_pos
    for nbp = nbp_set
        for bsp = bsp_set
            if mod(nbp,bsp) ~= 0, continue; end
            for nb = nblk_set
                for m = stepmul
                    N = round((Np-1)/66)*66 + 1;
                    if nb*nbp > N, continue; end
                    p = ideal_params((N-1)*du, nbp*du, nb, m*bsp*du, bsp);
                    % Derived counts must agree with their own definitions.
                    assert(p.N  == N);
                    assert(p.nb == nbp);
                    assert(p.bs == bsp);
                    assert(p.n  == nb*nbp);
                    assert(p.s  == m*bsp);
                    assert(abs(p.win_m - (p.n-1)*p.du) < 1e-12);
                    assert(mod(p.nb,p.bs) == 0);
                    assert(p.nblocks == numel(1:p.bs:p.N));
                    % Groups must cover the track without reaching past it.
                    assert(all(p.starts>=1));
                    assert(all(p.starts + p.n - 1 <= p.N));
                    rows(end+1,:) = {p.track_m, p.block_m, p.nblk, p.step_m, ...
                        p.bs, p.nb, p.n, p.M, p.overlap_short}; %#ok<AGROW>
                    nok = nok + 1;
                end
            end
        end
    end
end
fprintf('legal sets accepted: %d\n', nok);
writetable(cell2table(rows,'VariableNames',{'track_m','block_m','nblk','step_m', ...
    'bs_pos','nb_pos','n_pos','M','overlap_short'}), fullfile(out,'legal.csv'));

%% Illegal: each must be refused
bad = {};
bad{end+1} = {'track zero',              @() ideal_params(0, 0.5, 8, 1, 11)};
bad{end+1} = {'track negative',          @() ideal_params(-14, 0.5, 8, 1, 11)};
bad{end+1} = {'block zero',              @() ideal_params(14, 0, 8, 1, 11)};
bad{end+1} = {'block shorter than stride', @() ideal_params(14, 0.5, 8, 1, 40)};
bad{end+1} = {'stride not dividing block', @() ideal_params(14, 0.5, 8, 1, 7)};
bad{end+1} = {'window longer than track',  @() ideal_params(2, 0.5, 8, 1, 11)};
bad{end+1} = {'step not a stride multiple', @() ideal_params(14, 0.5, 8, 0.7, 11)};
bad{end+1} = {'nblk zero',               @() ideal_params(14, 0.5, 0, 1, 11)};
bad{end+1} = {'step zero',               @() ideal_params(14, 0.5, 8, 0, 11)};
bad{end+1} = {'stride zero',             @() ideal_params(14, 0.5, 8, 1, 0)};

res = cell(0,3); nrej = 0;
for j = 1:numel(bad)
    outcome = 'accepted'; note = '';
    try
        bad{j}{2}();
    catch err
        outcome = 'rejected'; note = err.message; nrej = nrej + 1;
    end
    res(end+1,:) = {bad{j}{1}, outcome, note}; %#ok<AGROW>
    fprintf('  %-30s %s\n', bad{j}{1}, outcome);
end
writetable(cell2table(res,'VariableNames',{'case','outcome','message'}), ...
    fullfile(out,'illegal.csv'));
assert(nrej == numel(bad), 'A malformed geometry was accepted; the type is not doing its job.');

fprintf('\n%d legal accepted, %d malformed rejected, %d/%d\n', ...
    nok, nrej, nrej, numel(bad));

%% Provenance
art = dir(out); artifacts = struct('name',{},'sha256',{});
for j = 1:numel(art)
    [~,~,ext] = fileparts(art(j).name);
    if ~startsWith(art(j).name,'.') && ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1) = struct('name',art(j).name, ...
            'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
assert(strcmp(sar_sha256([mfilename('fullpath') '.m']), ...
       sar_sha256(which('ideal_params_test'))), 'Source changed during run');
m = struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'ctor_sha256',sar_sha256(which('ideal_params')), ...
 'matlab',version('-release'),'platform',computer, ...
 'legal_accepted',nok,'illegal_total',numel(bad),'illegal_rejected',nrej, ...
 'artifacts',{artifacts},'total_seconds',toc(total));
fid = fopen(fullfile(out,'metrics.json'),'w'); fwrite(fid,jsonencode(m),'char'); fclose(fid);
fprintf('IDEAL_PARAMS_TEST_COMPLETE in %.3f s\n', m.total_seconds); diary off;
catch err
    diary off; rethrow(err);
end
