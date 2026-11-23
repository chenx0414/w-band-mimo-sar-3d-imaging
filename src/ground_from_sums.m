function [image,x,y,h] = ground_from_sums(manifest)
% Read one self-contained flight product; image axes are x, y, height in metres.
m = jsondecode(fileread(manifest));
assert(strcmp(m.format,'SAR-SUM-IQ32LE-v1'));
file = fullfile(fileparts(manifest),m.payload);
assert(strcmp(sar_sha256(file),m.sha256),'Packet checksum mismatch');
M = numel(m.starts);
Q = numel(m.hz);
[tx,rx] = ndgrid(m.tx,m.rx);
C = numel(tx);
fid = fopen(file,'rb','ieee-le');
assert(fid >= 0);
guard = onCleanup(@() fclose(fid));
iq = fread(fid,[2,Inf],'int32=>double');
assert(numel(iq) == 2*Q*C*M,'Unexpected packet length');
sums = reshape(complex(iq(1,:),iq(2,:)),Q,C,M)/m.counts_per_unit;
W = zeros(M,m.positions);
for j = 1:M
    W(j,m.starts(j)+(0:m.counts(j)-1)) = 1;
end
% White raw sample noise becomes correlated after overlapping sums.
L = chol(W*W','lower');
x = m.x(:); h = m.h(:); y = (m.y_min:0.05:m.y_max)';
u = m.u_first+(0:m.positions-1)'*m.du;
image = complex(zeros(numel(x),numel(y),numel(h)));
k = 2*pi*m.hz(:)/m.c;
for ih = 1:numel(h)
    R = m.H-h(ih);
    % Stable, centered two-leg distance in the transverse section.
    at = (x-tx(:).').^2;
    ar = (x-rx(:).').^2;
    transverse = at./(sqrt(R^2+at)+R) + ar./(sqrt(R^2+ar)+R) - 2*h(ih);
    along2 = (u-y.').^2;
    along = 2*along2./(sqrt(R^2+along2)+R);
    numerator = complex(zeros(numel(x),numel(y)));
    energy = zeros(1,numel(y));
    for q = 1:Q
        replica = L \ (W*exp(-1i*k(q)*along));
        section = exp(1i*k(q)*transverse)*reshape(sums(q,:,:),C,M);
        white = L \ section.';
        numerator = numerator + white.'*conj(replica);
        energy = energy + sum(abs(replica).^2,1);
    end
    % Unit-norm templates suppress spurious bright peaks where little energy
    % survived presumming. Calibrate absolute amplitude at the middle of the aperture.
    [~,center] = min(abs(y-(m.y_min+m.y_max)/2));
    image(:,:,ih) = numerator./(C*sqrt(energy(center)*energy));
end
end
