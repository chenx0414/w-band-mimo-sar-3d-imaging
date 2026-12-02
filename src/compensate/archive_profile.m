function prof = archive_profile(A, p, x0, h0, ygrid)
%ARCHIVE_PROFILE Along-track profile reconstructed from an archive alone.
%
% The estimate is the best linear unbiased one for grouped sums. W is the group
% indicator and overlapping groups make their sums correlated, so the matched filter is
% whitened by chol(W*W'). Omitting that treats overlapping groups as independent
% measurements and biases the reconstruction.
%
% Dimensions follow the reference implementation in ground_from_sums:
%   transverse  1 x C    cross-track phase per transmit-receive pair
%   section     1 x M    one archive row, summed over channels through transverse
%   replica     M x ny   the group matrix applied to the along-track exponent
%   white       M x 1    because a single cross-track point collapses the channel axis

if ~(isstruct(A) && isfield(A,'kind') && strcmp(A.kind,'sar-archive'))
    error('archive_profile takes an archive, not raw echo');
end
Q=p.Q; C=p.C; ny=numel(ygrid);
W=zeros(A.M,p.N);
for i=1:A.M
    W(i,A.starts(i):(A.starts(i)+A.counts(i)-1))=1;
end
L=chol(W*W','lower');

[~,ih]=min(abs(p.h-h0)); hv=p.h(ih); Rh=p.H-hv; z=2*p.H*hv-hv^2;
ax=(x0-p.txv).^2; bx=(x0-p.rxv).^2;
transverse=ax./(sqrt(Rh^2+ax)+p.H)+bx./(sqrt(Rh^2+bx)+p.H)-2*hv;

numerator=zeros(1,ny); energy=zeros(1,ny);
for q=1:Q
    along2=(p.u-ygrid.').^2;
    along=2*along2./(sqrt(Rh^2+along2)+p.H);
    replica=L\(W*exp(-1i*p.k(q)*along));          % M x ny
    section=exp(1i*p.k(q)*transverse)*reshape(A.sums(q,:,:),C,A.M);  % 1 x M
    white=L\section.';                            % M x 1
    numerator=numerator+reshape(white.'*conj(replica),1,ny);
    energy=energy+sum(abs(replica).^2,1);
end
[~,c]=min(abs(ygrid-mean(ygrid)));
prof=abs(numerator)./sqrt(energy(c)*energy);
prof=prof(:);
end
