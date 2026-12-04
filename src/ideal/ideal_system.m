function p = ideal_system(varargin)
%IDEAL_SYSTEM The radar constants, in one place, plus the geometry they operate on.
%
% Every value here is first-kind truth in docs/parameters.md: taken from the technical
% proposal, the contract, or the pose module manual. Nothing here is assumed except the
% items explicitly marked, which are simulation settings rather than physical claims.
%
% Calling with no arguments uses the project's current design point. Overrides are
% name-value pairs, so a sweep can change a length without any other number going
% stale.

ip = inputParser;
ip.addParameter('track_m',14);
ip.addParameter('block_m',0.5);
ip.addParameter('nblk',8);
ip.addParameter('step_m',1);
ip.addParameter('block_stride_pos',11);        % 0.167 m, threefold overlap
ip.addParameter('Q',33);                        % assumed: frequency count
ip.addParameter('F',2048);                      % assumed: range-profile length
ip.parse(varargin{:});
a = ip.Results;

% System parameters from docs/parameters.md, first kind.
p.c      = 299792458;
p.fc     = 93.6e9;                              % technical proposal
p.B      = 160e6;                               % technical proposal 9.1.1
p.lambda = p.c/p.fc;                            % 3.2 mm
p.H      = 5000;                                % design working altitude, proposal 9.1
p.pri    = 50/1e3;                              % assumed: 1 m along-track step at 50 m/s

% Array from technical proposal 7.1.3: 24 transmitters in two clusters, 24 receivers.
p.tx = [-.115,-.100,-.085,-.070,-.050,-.035,-.020,-.005,.015,.030,.045,.060, ...
         1.325,1.340,1.355,1.370,1.390,1.405,1.420,1.435,1.455,1.470,1.485,1.500];
p.rx = 0:.06:1.38;
shift = (mean(p.tx)+mean(p.rx))/2;
p.origin_shift = shift;
p.tx = p.tx - shift;
p.rx = p.rx - shift;
[T,R] = ndgrid(p.tx,p.rx);
p.txv = T(:).'; p.rxv = R(:).';
p.C   = numel(p.txv);
assert(p.C == 576, 'array must produce 576 transmit-receive pairs');

% Imaging grid, assumed. The profile grids are separate from p.x/p.h because a
% one-dimensional cut is sampled finely, and putting them here keeps every physical
% extent in one place rather than scattered through the imaging modules.
p.x = -24:2:24;
p.h = -6:.5:2;
p.profile_y = (-3:0.02:3)';      % along-track cut, 2 cm
p.profile_x = (-30:0.25:30)';    % cross-track cut, 25 cm

% Scene used by the entry point, first-kind truth for the simulated world.
p.target = [0 0 -1.2];

% Injected velocity error as a fraction of the along-track speed. Second-kind assumption:
% no measurement supports this magnitude, see docs/parameters.md.
p.du_fraction = 0.02;

% Root-mean-square magnitude of each degree of freedom used by the injection experiments,
% chosen so the effect is visible without saturating: displacement 80 mm is a two percent
% velocity error over the track, height 0.14 mm gives half a radian of phase, and the
% rotations are at the scale the inertial record shows. Second-kind assumptions, see
% docs/parameters.md - no position or velocity record exists for this aircraft.
p.inject_rms = struct( ...
    'du',   0.08,  ...      % metres
    'dx',   0.02,  ...      % metres
    'dh',   1.4e-4, ...     % metres
    'roll', 1e-3,  ...      % radians
    'pitch',1e-3,  ...      % radians, degenerate anyway
    'yaw',  1e-3);          % radians

% Power-law exponent of the deviation spectrum, and the component cycles. beta = 0 is
% white; larger values concentrate energy at long scales the way a gust spectrum does.
% Assumed, and meant to be swept, see docs/parameters.md.
p.spectrum_cycles = [1 2 4 8 16 32];

% Gravity and the ground speed the aperture is timed with. The speed is the upper end of
% the band the technical proposal's resolution analysis uses (38.9 to 50 m/s); the choice
% only stretches the time axis, since the deviation is a function of position.
% Sensor accuracies from the pose module manual, first-kind truths. These bound how well
% the platform state is known, not how far it departs from nominal - the two are different
% quantities and the injection amplitudes are not derived from these. Propagation does use
% them, as initial navigation errors, which is the only role they legitimately play.
p.sensor = struct( ...
    'pos_h',   0.05,    ...   % m,   RTK horizontal
    'pos_v',   0.10,    ...   % m,   RTK vertical
    'vel',     0.01,    ...   % m/s, RTK
    'att_rad', deg2rad(0.008), ...  % roll and pitch, 1 sigma
    'head_rad',deg2rad(0.04),  ...  % dual-antenna heading, 1 sigma
    'gyro_rps',deg2rad(0.1)/3600, ...  % rad/s, bias stability 0.1 deg/h
    'accel_mps2', 100e-6*9.81);        % m/s^2, bias stability 100 ug

p.gravity = 9.81;
p.ground_speed = 50;

% Theoretical references the tests assert against, kept here so no module carries them as
% literals. A uniform aperture in slow time gives a sinc whose first sidelobe sits at
% -13.26 dB; this is a property of the weighting, not a fitted number.
p.pslr_uniform_db = -13.26;
% For a rectangular slow-time aperture the matched-filter response is a sinc, whose -3 dB
% width is 0.885893 of the null-to-null spacing. That factor is a property of the function,
% not of this system, and it is what turns lambda R / 2L into a -3 dB width.
p.sinc_3db_ratio = 0.885893;

% Phase the injected error produces per unit, at nadir, one millimetre or one milliradian.
% Third-kind accuracy truths measured by the sensitivity script; the injection layer is
% required to reproduce them, which is what ties the geometry to the numbers in the note.
% A degree of freedom whose measured sensitivity disagrees is not a matter of tolerance,
% it means the injection and the model describe different geometry.
%
% Regenerated by metrics_sensitivity through inject_apply. The predecessor paired the i-th
% transmitter with the i-th receiver, twenty-four channels rather than 576 pairs, which
% inflated the virtual coordinate's spread by four thirds and overstated every degree of
% freedom whose phase carries it - cross-track, roll and yaw. Displacement and height
% carry no such factor and were already right.
p.sensitivity = struct( ...
    'du',    0.00317393119929911, ...   % rad per mm
    'dx',    0.000326768181700000, ...  % rad per mm
    'dh',    3.92342107761035, ...      % rad per mm
    'roll',  1.63423340720000, ...      % rad per mrad
    'pitch', 0, ...                     % degenerate: elements lie on the rotation axis
    'yaw',   0.0013220460000000);       % rad per mrad

% Frequency set and derived counts.
p.Q  = a.Q;
p.F  = a.F;
p.nu = linspace(-p.B/2, p.B/2, p.Q).';
p.k  = 2*pi*(p.fc + p.nu)/p.c;
p.kc = 2*pi/p.lambda;

% Geometry last, so a bad override fails before anything expensive happens.
g = ideal_params(a.track_m, a.block_m, a.nblk, a.step_m, a.block_stride_pos);
fn = fieldnames(g);
for i=1:numel(fn), p.(fn{i}) = g.(fn{i}); end

p.weights = 'rectangular in frequency, channel and slow time';
p.model   = 'all 576 bistatic pairs, ideal simultaneous snapshots, exact spherical paths';
end
