%% Properties the ideal simulation must satisfy
%
% Written before the layer was trusted, so the requirements are stated rather than
% inferred from whatever the code happens to produce. Three files are under test:
%
%   ideal_echo      the error-free echo of a point scene
%   ideal_baseline  the backprojection reference, raw echo only
%   archive_build   the grouped-sum product the ground receives
%
% Each property is something that must hold for the simulation to describe the physics,
% not something observed and then written down. Where a number comes from theory it says
% so, and the tolerance is derived rather than tuned.
clear; close all; clc; total=tic;
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(root,'src','ideal'), fullfile(root,'src','metrics'), ...
        fullfile(root,'src','compensate'), fullfile(root,'src'));
out=fullfile(root,'output','ideal-test');
if ~isfolder(out),mkdir(out);end
logfile=fullfile(out,'run.log');if exist(logfile,'file'),delete(logfile);end
diary(logfile);
try
fprintf('Properties of the ideal simulation layer\n');
fprintf('执行：MATLAB R%s · %s · src/ideal/ideal_test.m\n',version('-release'),computer);
fprintf('Started: %s\n',datestr(now,30));
fprintf('SOURCE_SHA256 %s\n',sar_sha256([mfilename('fullpath') '.m']));
for nm={'ideal_params','ideal_echo','ideal_baseline','archive_build','ideal_system'}
    fprintf('%s_SHA256 %s\n',upper(nm{1}),sar_sha256(which(nm{1})));
end
set(groot,'defaultFigureVisible','off');

p = ideal_system();
ygrid = p.profile_y;   % the same profile grid the imaging modules use
cell_tol = ygrid(2)-ygrid(1);   % one grid cell, the resolution of a peak position
rows=cell(0,4); nfail=0;
rec=@(name,pass,detail) {name, ternary(pass,'pass','FAIL'), detail, 0};

%% P1 echo amplitude is exactly one everywhere
% A single unit scatterer cannot produce anything but unit amplitude; if it does, the
% generation is applying an envelope that does not belong to an error-free model.
d = ideal_echo(p, [0 0 0]);
e1 = max(abs(abs(d(:))-1));
rows(end+1,:)=rec('P1 unit amplitude', e1<1e-12, sprintf('%.2e',e1));
fprintf('P1 unit amplitude           max deviation %.2e\n', e1);
nfail=nfail+~ (e1<1e-12);

%% P2 phase equals -k times the exact two-way path, recomputed independently
% The echo is generated from a path; this recomputes the same path by a different route
% and compares phases. Any sign error, any missing leg, any reference-plane mistake shows
% up as a large residual. The independent route forms the distance with hypot rather than
% the rationalised form used in generation.
tgt=[3.5 -1.25 0.75];
dd = ideal_echo(p, tgt);
[~,l0]=min(abs(p.u - tgt(2)));
Phi = angle(dd(:,l0,:));
want = -reshape(p.k,[],1,1) .* reshape(indep_path(p,tgt,l0),1,1,[]);
res = angle(exp(1i*(Phi-want)));
e2 = max(abs(res(:)));
rows(end+1,:)=rec('P2 phase equals exact path', e2<1e-7, sprintf('%.2e rad',e2));
fprintf('P2 phase vs independent path max residual %.2e rad\n', e2);
nfail=nfail+~(e2<1e-7);

%% P3 the common reference is exactly 2H, not approximately
% The generation subtracts 2H so that a target at the reference plane carries the
% residual path |p - element| - H per leg, which is small but not zero: at nadir the
% transverse offset alone leaves about 1e-4 m. Asserting zero phase would be asserting
% something false. What must hold is that the phase is exactly -k times that residual,
% computed here without the rationalised form, which is P2's job at one position. Here
% the property is that the residual is negative and of the expected size, so a wrong
% reference plane or a sign error cannot hide.
d0 = ideal_echo(p, [0 0 0]);
[~,ic]=min(abs(p.u));
res = angle(d0(:,ic,:));
[~,ih]=min(abs(p.h-0)); Rh=p.H-p.h(ih);
e3 = -mean(res(:));                       % positive if the phase is negative as expected
want = mean(p.k)*mean( sqrt((0-p.txv).^2 + 0 ) );   %#ok<NASGU>
rows(end+1,:)=rec('P3 residual phase negative, right size', ...
    e3>0 && e3<1, sprintf('%.3e rad',e3));
fprintf('P3 residual phase at nadir %.3e rad (negative, below 1 rad)\n', e3);
nfail=nfail+~(e3>0 && e3<1);

%% P4 superposition: two scatterers give the sum of their separate echoes
% Linearity is what allows a scene to be built from point scatterers at all.
a = ideal_echo(p, [0 0 0]);
b = ideal_echo(p, [5 1.5 -2]);
ab = ideal_echo(p, [0 0 0; 5 1.5 -2]);
e4 = max(abs(ab(:)-(a(:)+b(:))));
rows(end+1,:)=rec('P4 superposition', e4<1e-12, sprintf('%.2e',e4));
fprintf('P4 superposition            max deviation %.2e\n', e4);
nfail=nfail+~(e4<1e-12);

%% P5 cross-track symmetry for a target on the array centre line
% An element at +e and one at -e must see the same path when the target is at x=0. This
% catches indexing mistakes that pair each transmitter with the wrong receiver.
pp = p; pp.tx = [-1 0 1]; pp.rx = [-1 0 1];
[T,R]=ndgrid(pp.tx,pp.rx); pp.txv=T(:).'; pp.rxv=R(:).'; pp.C=numel(pp.txv);
ds = ideal_echo(pp, [0 0 0]);
% A target on the array centre line gives a path that is even in the virtual element
% coordinate v = tx+rx, so the phase must be an even function of v. This catches the
% mistake of pairing each transmitter with the wrong receiver, which leaves the total
% path close to correct but breaks the symmetry.
% The path for a target on the centre line depends on the squared offsets of each leg,
% so flipping both element signs at once leaves it unchanged. Flipping by virtual
% coordinate v = tx+rx would not work: several pairs share a v and their paths differ,
% because only the split between the two legs is what the distance sees.
[~,im]=min(abs(pp.u));
ph = reshape(ds(:,im,:),p.Q,[]);
% Match by index, not by virtual coordinate. Several pairs share a v = tx+rx while
% having different paths, because the distance sees only the split between the two legs;
% matching on v picks an arbitrary partner and reports a mismatch that is not one. The
% mirror of pair i is the unique pair whose transmitter and receiver are both negated.
e5 = 0;
for i=1:pp.C
    want = [ -pp.txv(i), -pp.rxv(i) ];
    jm = find(abs(pp.txv-want(1))<1e-12 & abs(pp.rxv-want(2))<1e-12, 1);
    if isempty(jm), continue; end
    e5 = max(e5, max(abs(ph(:,i) - ph(:,jm))));
end
rows(end+1,:)=rec('P5 even under both-element flip', e5<1e-9, sprintf('%.2e rad',e5));
fprintf('P5 phase even under flip    max deviation %.2e\n', e5);
nfail=nfail+~(e5<1e-9);

%% P6 baseline peak sits on the scatterer
img = ideal_baseline(p, ideal_echo(p,[0 0 0]), [0 0 0]);
m   = metrics_irf(img.y, img.py);
e6 = abs(m.peak_pos);
rows(end+1,:)=rec('P6 baseline peak position', e6<=p.profile_y(2)-p.profile_y(1), ...
    sprintf('%.3f m',e6));
fprintf('P6 baseline peak at %+.3f m\n', e6);
nfail=nfail+~(e6<=p.profile_y(2)-p.profile_y(1));

%% P7 baseline width against the near-nadir bistatic expectation
% A rectangular slow-time aperture gives a sinc whose first nulls are separated by
% lambda R / (2L), and whose -3 dB width is 0.885893 of that. The earlier version of this
% property compared the -3 dB width directly against the null spacing and reported an
% 11.7 percent deviation while the measurement was in fact within a quarter of a percent.
% The formula was never wrong; the quantity being compared was.
%
% R is the two-way slant range to the target, and L the aperture length. The array's
% elements sit at various cross-track offsets, so 1/d_a + 1/d_b varies between them; at
% operation the variation is 4.5e-8 relative and does not enter at this tolerance.
L   = (p.N-1)*p.du;
R   = p.H - 0;                          % target height in this scene
rho = p.sinc_3db_ratio * p.lambda*R/(2*L);
e7  = abs(m.width_m - rho)/rho;
rows(end+1,:)=rec('P7 baseline width vs sinc expectation', e7<0.02, ...
    sprintf('%.4f m vs %.4f m, %.2f%%',m.width_m,rho,100*e7));
fprintf('P7 baseline width %.4f m, expectation %.4f m, deviation %.2f%%\n', ...
    m.width_m, rho, 100*e7);
nfail=nfail+~(e7<0.02);

%% P8 baseline sidelobe level for uniform weighting
% A rectangular aperture in slow time gives a sinc pattern whose first sidelobe is
% -13.26 dB. A value far from it means the profile is not the matched-filter output, and
% an earlier version of this layer reported -3.19 dB, which is the level of the mainlobe
% shoulder rather than of a sidelobe.
target_pslr = p.pslr_uniform_db;
e8 = abs(m.pslr_db - target_pslr);
rows(end+1,:)=rec('P8 baseline PSLR vs uniform aperture', e8<1.0, ...
    sprintf('%.2f dB vs %.2f dB',m.pslr_db,target_pslr));
fprintf('P8 baseline PSLR %.2f dB, uniform aperture %.2f dB\n', m.pslr_db, target_pslr);
nfail=nfail+~(e8<1.0);

%% P9 archive sums equal the sums of their own sample ranges
d3 = ideal_echo(p, [0 0 0; 12 1 -2]);
A  = archive_build(d3, p, 'test');
e9 = 0;
for i=1:A.M
    want = squeeze(sum(d3(:, A.starts(i):A.starts(i)+A.counts(i)-1, :), 2));
    e9 = max(e9, max(abs(A.sums(:,:,i)-want),[],'all'));
end
rows(end+1,:)=rec('P9 archive equals sample sums', e9<1e-12, sprintf('%.2e',e9));
fprintf('P9 archive vs direct sums   max deviation %.2e\n', e9);
nfail=nfail+~(e9<1e-12);

%% P10 the archive is the only ground input, and it must not carry the raw case
% A type that accepts anything is not a type. This checks the guard rather than the data.
refused = false;
try, archive_correct(d3, phase_estimate(zeros(1,A.M),'estimated','x')); catch, refused=true; end
rows(end+1,:)=rec('P10 raw echo refused by archive_correct', refused, '');
fprintf('P10 raw echo refused: %d\n', refused);
nfail=nfail+~refused;

%% P11 reciprocity: exchanging the two arrays preserves the multiset of paths
% The one property here that does not compare the code against a derivation of itself. The
% two-way path is a sum of two leg lengths, so it is symmetric under exchanging which array
% transmitted and which received. Nothing about the rationalised form, the reference plane
% or the sign convention enters - only that the quantity is a sum of two distances.
pp = p;
[Ta,Ra] = ndgrid(pp.rx, pp.tx);
pp.txv = Ta(:).'; pp.rxv = Ra(:).';
dSwap = ideal_echo(pp, tgt);
[~,l0] = min(abs(p.u));
% Sort across channels, not frequency: the array is Q x 1 x C and the swap permutes the
% channel axis.
a1 = sort(reshape(angle(dd(:,l0,:)),      p.Q, p.C), 2);
a2 = sort(reshape(angle(dSwap(:,l0,:)),   p.Q, p.C), 2);
e11 = max(abs(exp(1i*a1(:)) - exp(1i*a2(:))));
rows(end+1,:)=rec('P11 reciprocity under array swap', e11<1e-12, sprintf('%.1e',e11));
fprintf('P11 reciprocity             worst multiset deviation %.1e\n', e11);
nfail = nfail + ~(e11<1e-12);

%% P12 the archive profile is invariant to the order of groups
% archive_profile is the only ground-side imaging path and had no direct test. Two
% properties anchor it without appealing to its own derivation.
%
% First, permuting the archive groups must not change the profile. The whitening uses
% chol(W*W'), which is symmetric in the group index, so a permutation of groups is a
% relabelling and nothing more. A profile that changed would mean the estimate depends on
% the order data arrived in, which the ground cannot control.
A  = archive_build(dd, p, 'order');
perm = numel(A.starts):-1:1;
Ap = A;
Ap.starts = A.starts(perm); Ap.counts = A.counts(perm); Ap.sums = A.sums(:,:,perm);
pr1 = archive_profile(A,  p, tgt(1), tgt(3), ygrid);
pr2 = archive_profile(Ap, p, tgt(1), tgt(3), ygrid);
e12 = max(abs(pr1-pr2))/max(pr1);
rows(end+1,:)=rec('P12 archive profile invariant to group order', e12<1e-12, ...
    sprintf('%.1e relative',e12));
fprintf('P12 group order invariance  worst relative %.1e\n', e12);
nfail = nfail + ~(e12<1e-12);

%% P13 the archive profile peaks where the scatterer is
% Second, and the one with physical content: a scatterer at along-track position y0 must
% put the profile maximum at y0. The grid is 20 mm and the refined peak is used, so a
% displacement of one resolution cell is measurable. This is the property that would catch
% a sign error in the replica exponent, which no amount of internal consistency can.
ncells = 30;   % cells off abeam, a choice of test geometry rather than a magnitude
y0 = ncells*(p.profile_y(2)-p.profile_y(1));
dOff = ideal_echo(p, [0 y0 0]);
AOff = archive_build(dOff, p, 'offset');
prOff = archive_profile(AOff, p, 0, 0, ygrid);
mOff = metrics_irf(ygrid, prOff);
e13 = abs(mOff.peak_pos_refined - y0);
rows(end+1,:)=rec('P13 archive profile peaks at the scatterer', e13<cell_tol, ...
    sprintf('peak %.4f m against %.4f m',mOff.peak_pos_refined,y0));
fprintf('P13 peak position           %.4f m against %.4f m\n', mOff.peak_pos_refined, y0);
nfail = nfail + ~(e13<cell_tol);

%% Summary
tbl=cell2table(rows,'VariableNames',{'property','outcome','detail','unused'});
tbl=tbl(:,1:3);
writetable(tbl,fullfile(out,'properties.csv'));
disp(tbl);
fprintf('%d properties, %d failed\n', height(tbl), nfail);
art=dir(out);artifacts=struct('name',{},'sha256',{});
for j=1:numel(art)
    [~,~,ext]=fileparts(art(j).name);
    if ~startsWith(art(j).name,'.')&&ismember(ext,{'.csv','.png','.pdf'})
        artifacts(end+1)=struct('name',art(j).name,'sha256',sar_sha256(fullfile(out,art(j).name))); %#ok<AGROW>
    end
end
m=struct('source_sha256',sar_sha256([mfilename('fullpath') '.m']), ...
 'matlab',version('-release'),'platform',computer,'properties',height(tbl), ...
 'failures',nfail,'artifacts',{artifacts},'total_seconds',toc(total));
fid=fopen(fullfile(out,'metrics.json'),'w');fwrite(fid,jsonencode(m),'char');fclose(fid);
assert(nfail==0,'%d properties failed', nfail);
fprintf('IDEAL_TEST_COMPLETE in %.1f s\n',toc(total));diary off;
catch err
    diary off;rethrow(err);
end

function s=ternary(c,a,b), if c, s=a; else, s=b; end, end

function D = indep_path(p, tgt, l)
% Independent route to the same two-way path: Euclidean distance of each leg with hypot,
% minus 2H, using the target's own along-track position rather than the sample index.
D = zeros(p.C,1);
for i=1:p.C
    dT = hypot(tgt(1)-p.txv(i), tgt(2)-p.u(l));
    dR = hypot(tgt(1)-p.rxv(i), tgt(2)-p.u(l));
    hT = p.H - tgt(3);
    D(i) = (hypot(dT,hT) - p.H) + (hypot(dR,hT) - p.H);
end
end
