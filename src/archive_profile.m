function prof = archive_profile(A, p, x0, h0, ygrid, k)
%ARCHIVE_PROFILE Along-track profile reconstructed from an archive alone.
%
% ground_from_sums reconstitutes a volume but takes a manifest path, which makes it
% unusable inside a loop and unusable on an in-memory archive. This does the same
% arithmetic for one profile, so a production script can reconstruct, locate, correct
% and reconstruct again without touching a file.
%
% The estimate is the best linear unbiased one for grouped sums. W is the group
% indicator, and because groups overlap their sums are correlated, so the matched
% filter is whitened by chol(W*W'). Omitting that whitening treats overlapping groups
% as independent measurements and biases the reconstruction.
%
% A must come from archive_type. The profile is returned as magnitude, one value per
% candidate along-track position.

if ~(isstruct(A) && isfield(A,'kind') && strcmp(A.kind,'sar-archive'))
    error('archive_profile takes an archive, not raw echo');
end
Q=p.Q; C=p.C; N=p.N;
W=zeros(A.M,N);
for i=1:A.M
    W(i,A.starts(i):(A.starts(i)+A.counts(i)-1))=1;
end
L=chol(W*W','lower');

[~,ih]=min(abs(p.h-h0)); hv=p.h(ih); Rh=p.H-hv; z=2*p.H*hv-hv^2;
% The transverse phase runs over all transmit-receive pairs, not over the 24 elements:
% the archive's channel axis is the 576-pair product.
[T_,R_]=ndgrid(p.tx,p.rx); txv_=T_(:).'; rxv_=R_(:).';
assert(numel(txv_)==C,'channel axis must be the element product');
ax=(x0-txv_).^2; bx=(x0-rxv_).^2;
transverse=ax./(sqrt(Rh^2+ax)+p.H)+bx./(sqrt(Rh^2+bx)+p.H)-2*hv;

ny=numel(ygrid);
numerator=zeros(C,ny);
energy=zeros(1,ny);
for q=1:Q
    along2=(p.u-ygrid.').^2;
    along=2*along2./(sqrt(Rh^2+along2)+p.H);
    replica=L\(W*exp(-1i*k(q)*along));              % M x ny
    section=exp(1i*k(q)*transverse)*reshape(A.sums(q,:,:),C,A.M);  % C x M
    white=L\section.';                              % M x C
    numerator=numerator+white.'*conj(replica);
    energy=energy+sum(abs(replica).^2,1);
end
[~,center]=min(abs(ygrid-mean(ygrid)));
mag=sqrt(sum(abs(numerator).^2,1))./sqrt(energy(center)*energy);
prof=mag(:);
end
