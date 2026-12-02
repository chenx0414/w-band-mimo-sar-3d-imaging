function [width,pslr,islr,peakPos,mainlobe]=sar_irf(axis,p)
%SAR_IRF Impulse-response figures of merit for one cut through an image.
%
%   [width,pslr,islr,peakPos,mainlobe] = SAR_IRF(axis,p)
%
% axis  monotonic coordinate vector (m), p complex or real profile of equal length
% width -3 dB full width of the main lobe (m), NaN if it is not bracketed
% pslr  peak sidelobe ratio (dB): strongest sidelobe over main-lobe peak
% islr  integrated sidelobe ratio (dB): sidelobe energy over main-lobe energy
% peakPos  peak coordinate (m)
% mainlobe [left right] coordinate bounds used for the split
%
% The main lobe is delimited by the first local minima either side of the peak,
% which is the conventional definition and does not assume a particular window.
% A profile whose sidelobes never fall before the record edge yields NaN for
% pslr and islr rather than a value computed against a truncated record.
%
% This exists as its own file because every error experiment needs the same two
% ratios, and -3 dB width alone stops being monotonic once sidelobes reach the
% main-lobe level.

axis = axis(:); a = abs(p(:));
if numel(axis) ~= numel(a)
    error('axis and profile must have the same length');
end

[peak,ip] = max(a);
peakPos = axis(ip);
width = NaN; pslr = NaN; islr = NaN;
mainlobe = [NaN NaN];
if ~isfinite(peak) || peak <= 0
    return
end

% First local minimum travelling outwards from the peak on each side.
left = ip;
while left > 1 && a(left-1) < a(left)
    left = left - 1;
end
right = ip;
while right < numel(a) && a(right+1) < a(right)
    right = right + 1;
end
% If neither side turns over, the lobe is not bracketed by this record.
if left == 1 && right == numel(a)
    return
end
mainlobe = [axis(left) axis(right)];

% -3 dB width, interpolated. The crossing is generally well inside the first
% null, so it has to be located by walking down the level rather than by using
% the null positions; using the nulls leaves both samples below the level and
% yields NaN for any reasonably fine grid.
level = peak * 10^(-3/20);
j = ip - 1;
while j >= 1 && a(j) >= level
    j = j - 1;
end
if j >= 1
    xl = interp1(a([j j+1]), axis([j j+1]), level);
else
    xl = NaN;
end
j = ip + 1;
while j <= numel(a) && a(j) >= level
    j = j + 1;
end
if j <= numel(a)
    xr = interp1(a([j-1 j]), axis([j-1 j]), level);
else
    xr = NaN;
end
if isfinite(xl) && isfinite(xr)
    width = xr - xl;
end

% Sidelobe statistics, excluding the main lobe itself.
mask = true(numel(a),1);
mask(left:right) = false;
side = a(mask);
if isempty(side) || all(side <= 0)
    return
end
pslr = 20*log10(max(side)/peak);
mainEnergy = sum(a(left:right).^2);
sideEnergy = sum(side.^2);
if mainEnergy > 0
    islr = 10*log10(sideEnergy/mainEnergy);
end
end
