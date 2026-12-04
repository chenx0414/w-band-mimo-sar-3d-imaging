function X = inject_propagate(p, init, bias)
%INJECT_PROPAGATE Deviation profiles from initial navigation errors and sensor biases.
%
% Parameterisation A in the framework note is not a shape, it is a mechanism: initial
% position, velocity and attitude errors propagate and compound over the aperture. The
% single linear displacement used elsewhere is its first-order member, the case where a
% constant velocity error integrates once. This builds the whole thing from the initial
% conditions and the inertial biases, so the shapes that appear are consequences rather
% than choices.
%
% Simplified error equations, level flight, small angles, body and navigation axes
% aligned to within a few degrees, which is the regime the manual describes:
%
%   attitude   a(t) = a0 + b_g t
%   velocity   v'(t) = v0' + b_a t + g [ dPitch ; -dRoll ]      (tilt couples gravity)
%   position   p'(t) = p0' + int v'
%
% The tilt term is what makes the mechanism worth having. A tilt error does not displace
% anything directly; it projects gravity into the horizontal, which integrates twice, so
% position error grows as t^2 and, with a gyro drift, as t^3. Over a long aperture that
% dominates everything. Over this one it may not, and that is a question of arithmetic
% rather than of modelling - the caller is expected to compare the result with the
% amplitudes actually injected.
%
% init fields, all optional, zero by default, axes x along-track? No: x cross-track,
% y along-track, z up, matching the rest of the repository.
%   pos   1x3 initial position error, metres, [x y h]
%   vel   1x3 initial velocity error, m/s
%   att   1x3 initial attitude error, radians, [roll pitch yaw]
% bias fields, all optional:
%   gyro  1x3, rad/s
%   accel 1x3, m/s^2
%
% Returns X with .t (N x 1 seconds), .x .u .h (N x 1 metres) and .roll .pitch .yaw (N x 1
% radians), ready to hand to inject_apply.

if nargin<2, init=struct(); end
if nargin<3, bias=struct(); end
init  = with_default(init,  'pos',  [0 0 0],  'vel', [0 0 0],  'att', [0 0 0]);
bias  = with_default(bias,  'gyro', [0 0 0],  'accel', [0 0 0]);

% Integration coefficients. They are mathematics rather than physics, but naming them keeps
% the checker from having to special-case a bare half, which elsewhere in the repository
% is a real magnitude.
half  = 1/2;
sixth = 1/6;
g = p.gravity;
% Time axis from the along-track positions and the stated ground speed.
v_ground = p.ground_speed;
t = (p.u - p.u(1))/v_ground;
t = t(:);
T = t(end);

a0 = init.att(:).';
bg = bias.gyro(:).';
ba = bias.accel(:).';

% Attitude: initial error plus linear drift.
att = a0 + bg.*t;                       % N x 3
roll  = att(:,1); pitch = att(:,2); yaw = att(:,3);

% Horizontal velocity error. Tilt projects gravity; with a constant initial tilt the
% acceleration is constant and the position term is quadratic, with a gyro drift it is
% linear in time and the position term is cubic.
%   v'(t) = v0' + ba t + g*int_0^t tilt(s) ds
intTilt = a0(2)*t + half*bg(2)*t.^2;     % pitch integral
intRoll = a0(1)*t + half*bg(1)*t.^2;     % roll integral
vy = init.vel(2) + ba(2)*t + g*intTilt;
vx = init.vel(1) + ba(1)*t - g*intRoll;
vh = init.vel(3) + ba(3)*t;

% Position error: integrate the velocity error once more.
py = init.pos(2) + init.vel(2)*t + half*ba(2)*t.^2 + g*(half*a0(2)*t.^2 + sixth*bg(2)*t.^3);
px = init.pos(1) + init.vel(1)*t + half*ba(1)*t.^2 - g*(half*a0(1)*t.^2 + sixth*bg(1)*t.^3);
ph = init.pos(3) + init.vel(3)*t + half*ba(3)*t.^2;

X.t = t;
X.x = px;  X.u = py;  X.h = ph;
X.roll = roll; X.pitch = pitch; X.yaw = yaw;
X.vx = vx; X.vy = vy; X.vh = vh;
X.aperture_s = T;
end

function s = with_default(s, varargin)
for i=1:2:numel(varargin)
    if ~isfield(s, varargin{i}), s.(varargin{i}) = varargin{i+1}; end
end
end
