function m = metrics_irf(axis, profile)
%METRICS_IRF Width, sidelobe and mainlobe ratios of a one-dimensional response.
%
% Third-kind quantities, accuracy sub-kind: these say how good the image is. Whether a
% correction worked is the stability sub-kind and lives in metrics_residual.
%
% The mainlobe is delimited by the first local minimum either side of the peak, which is
% the conventional definition and assumes nothing about the window. The -3 dB width is
% then found by walking down the level inside those bounds; using the null positions
% instead leaves both neighbouring samples below the level and reports NaN on any
% reasonably fine grid.
%
% An earlier version bounded the mainlobe at the -3 dB points themselves. That puts the
% shoulders of the mainlobe outside the split, so a perfectly good rectangular response
% reports a PSLR of -3 dB. The two bounds answer different questions and the wrong one
% was being used.
%
% m.width_m   -3 dB full width, NaN if not bracketed
% m.pslr_db   peak sidelobe ratio, highest sidelobe over the peak
% m.islr_db   integrated sidelobe ratio, sidelobe energy over mainlobe energy
% m.peak_pos  axis coordinate of the peak
% m.mainlobe  [left right] bounds used for the split

axis = axis(:); a = abs(profile(:));
assert(numel(axis)==numel(a), 'axis and profile must have the same length');

[peak, ip] = max(a);
% Sub-sample peak position by a three-point parabola. Without it the peak is quantised to
% the axis grid, which is the whole measurement resolution for anything that reports a
% displacement: a 20 mm grid cannot confirm a 50 mm shift to better than half a step.
if ip>1 && ip<numel(a)
    y1=a(ip-1); y2=a(ip); y3=a(ip+1);
    den = y1 - 2*y2 + y3;
    if den ~= 0
        half = 1/2;   % interpolation coefficient
delta = half*(y1-y3)/den;
        if abs(delta) <= 1
            peak_pos_refined = axis(ip) + delta*(axis(2)-axis(1));
        else
            peak_pos_refined = axis(ip);
        end
    else
        peak_pos_refined = axis(ip);
    end
else
    peak_pos_refined = axis(ip);
end
m.width_m = NaN; m.pslr_db = NaN; m.islr_db = NaN;
m.peak_pos = axis(ip); m.peak_pos_refined = peak_pos_refined;
 m.peak = peak; m.mainlobe = [NaN NaN];
if ~isfinite(peak) || peak <= 0, return; end

left = ip;
while left > 1 && a(left-1) < a(left), left = left-1; end
right = ip;
while right < numel(a) && a(right+1) < a(right), right = right+1; end
% If neither side turns over, the lobe is not bracketed by this record and the ratios
% would be computed against a truncated profile.
if left == 1 && right == numel(a), return; end
m.mainlobe = [axis(left) axis(right)];

level = peak*10^(-3/20);
j = ip-1;
while j >= 1 && a(j) >= level, j = j-1; end
if j >= 1, xl = interp1(a([j j+1]), axis([j j+1]), level); else, xl = NaN; end
j = ip+1;
while j <= numel(a) && a(j) >= level, j = j+1; end
if j <= numel(a), xr = interp1(a([j-1 j]), axis([j-1 j]), level); else, xr = NaN; end
if isfinite(xl) && isfinite(xr), m.width_m = xr - xl; end

inside = false(size(a));
inside(left:right) = true;
side = a; side(inside) = 0;
if any(side), m.pslr_db = 20*log10(max(side)/peak); end
inE = sum(a(inside).^2); outE = sum(side.^2);
if inE > 0, m.islr_db = 10*log10(outE/inE); end
end
