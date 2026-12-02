function P = compensate_estimate(A, p, x0, h0, ygrid, tag)
%COMPENSATE_ESTIMATE One phase per group, from the archive alone.
%
% The only compensation that a flight can perform: reconstruct, locate the scatterer,
% then estimate the phase each group contributes at that position. No reference echo, no
% truth. The result is labelled 'estimated' so archive_correct will accept it in
% production mode.
%
% The estimate is approximate by construction. Within a group the true error varies while
% the correction is held constant, and that approximation is the subject of
% error_ground_correction's measurement rather than something to be hidden here.

prof = archive_profile(A, p, x0, h0, ygrid);
[~,i] = max(prof);
pk = ygrid(i);

th = zeros(1, A.M);
for m=1:A.M
    idx = A.starts(m):(A.starts(m)+A.counts(m)-1);
    acc = 0;
    for q=1:p.Q
        hv=-1.2; Rh=p.H-hv; z=2*p.H*hv-hv^2;
        ax=(x0-p.txv).^2; bx=(x0-p.rxv).^2;
        dy=(pk-p.u(idx)).^2;
        Aa=ax+dy; Bb=bx+dy;
        Dn=(Aa-z)./(sqrt(Rh^2+Aa)+p.H)+(Bb-z)./(sqrt(Rh^2+Bb)+p.H);
        sec=reshape(A.sums(q,:,m),p.C,1);
        % sec is C x 1 and mean(Dn,1) is 1 x C, so the product is C x C unless the
        % path is first reduced to one value per channel. Taking the mean over the
        % positions in the group keeps it 1 x C, and the transpose aligns it with sec.
        acc=acc+sum(sec.'.*exp(1i*p.k(q)*mean(Dn,1)));
    end
    th(m)=angle(acc);
end
P = phase_estimate(th, 'estimated', tag);
P.peak = pk;
end
