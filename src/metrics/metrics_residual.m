function m = metrics_residual(dRef, dTest, p)
%METRICS_RESIDUAL How much phase an experiment left behind.
%
% Third-kind, stability sub-kind: these say whether a correction worked. The reference
% is the ideal echo, which is what a perfect correction would recover. It is used only
% to score, never as an input to any correction - that distinction is enforced by
% phase_estimate in the compensation folder.
%
% m.phase_rms_rad   rms of the residual phase over the whole data set
% m.phase_max_rad   largest absolute residual
% m.reduction_db    20 log10 of the ratio, negative means an improvement

Phi = angle(dTest .* conj(dRef));
m.phase_rms_rad = sqrt(mean(Phi(:).^2));
m.phase_max_rad = max(abs(Phi(:)));
m.reduction_db  = 20*log10(m.phase_rms_rad / sqrt(mean(angle(dRef.*conj(dRef)).^2) + eps));
end
