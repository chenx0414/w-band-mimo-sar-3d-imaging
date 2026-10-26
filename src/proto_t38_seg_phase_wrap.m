%% #38 积累段相位缠绕核算：8 / 16 / 32 脉冲 × 姿态 / 位置 / W 波段
% 口径来源：docs/adr/0009 §1（分析单元 = 积累段内双程相位缠绕）、docs/adr/0002（pitch 惰性）、
%           docs/adr/0003 §4（参数包络）、docs/adr/0006 §1–§2（敏感度与最坏投影）。
% 本票新增三项口径在本文件 §3 写死：参考系（几何走动 / 偏差位移）、峰峰 / 单边、基线 L_v。
% 运行：cd src; matlab -batch "proto_t38_seg_phase_wrap"
% 产物：output/simulation_output_matlab_v4/t38_{系统模型,段内结构,缠绕量}.png、t38_运行日志.txt

%% 1. 参数：冻结常量 + 本机采样模型
c_0       = 299792458;                     % 真空光速 (m/s)，不用 3e8
f_c       = 93.6e9;                        % 载频 (Hz)
lambda_c  = c_0 / f_c;                     % 波长 (m)，= 3.2029 mm
k_lam     = 2*pi / lambda_c;               % 双程相位前因子 2π/λ (rad/m)，两项共用的公共换算
v_a       = 41.6666667;                    % 平台沿航迹速度 (m/s)
H_p       = 5000;                          % 平台高度，坐标 z 向下为正 (m)
x_t       = -5.0;                          % 目标跨航迹坐标 (m)
y_t       = 2.5;                           % 目标方位坐标 (m)
z_t       = H_p - 3.0;                     % 目标距离向坐标，与 #34 同口径 (m)
R_0       = sqrt(x_t^2 + z_t^2);           % 最近斜距 (m)
W_k       = sqrt(R_0*lambda_c);            % 窗长 W = L_e（取 #34 的 R_0 口径）(m)
T_win     = W_k / v_a;                     % 本机真正的相干窗时长 (s)
f_prf     = 66e3;                          % 本机 PRF (Hz)
T_pri     = 1 / f_prf;                     % 脉冲重复间隔 (s)
N_slot    = 24;                            % 24 时隙 TDMA
f_snap    = f_prf / N_slot;                % 快照率 (Hz)
T_snap    = 1 / f_snap;                    % 单快照时长 (s)
f_prf_alt = [1.6e3, 2.0e3];                % 主任口述隐含 PRF 两档 (Hz)
N_pulse   = [8, 16, 32];                   % 主任给的通用算例：发射脉冲数

R1 = pi/8;                                 % 粗图档：双程相位 π/8（可忽略）
R3 = pi/2;                                 % 细图档：双程相位 π/2（主瓣增宽 ≤10%，#22）

% 敏感度：姿态用「偏离阵列均值」（公共项只造成全局相位），位置用「含公共项最大投影」
S_gam_sa = 1.4975;                         % roll 偏离阵列均值的投影 = L_v (m/rad)
S_gam_pp = 2*S_gam_sa;                     % roll 阵列两端之差，峰峰 = 2×单边 (m/rad)
S_alp_sa = 7.7e-4;                         % yaw 偏离阵列均值 (m/rad)
S_x      = 2.58e-3;                        % x_c 含公共项最大投影 (m/m)
S_y      = 1.02e-3;                        % y_c 含公共项最大投影 (m/m)
S_z      = 2.00;                           % z_c 含公共项最大投影 (m/m)
dR_beta  = 3e-8;                           % pitch 惰性上界（双程路差，ADR-0002 交叉项，β ≤ 1°）(m)

% 参数档：率 = 2πfA，出处 docs/adr/0003 §4
A_att_mob = 1.0;        f_att_mob = 1;      % 刚体机动包络：1° @ 1 Hz
A_att_vib = 0.05;       f_att_vib = 100;    % 结构振动包络：0.05° @ 100 Hz
rate_mob  = 2*pi*f_att_mob*A_att_mob;       % 机动姿态率 (°/s)，= 6.283，ADR 圆整 6.3
rate_vib  = 2*pi*f_att_vib*A_att_vib;       % 振动姿态率 (°/s)，= 31.42
rate_run  = 0.5;                            % #18 实跑粗图裂化点（corr=0.5）(°/s)
rate_gate = 0;                              % 免补偿门限率占位，§4 由 π/8 反解后填入
A_pos_mob = 0.5;        f_pos_mob = 1;      % 位置机动包络：0.5 m @ 1 Hz
A_pos_v10 = 1e-3;       f_pos_v10 = 10;     % 位置振动包络：1 mm @ 10 Hz
A_pos_v100 = 1e-3;      f_pos_v100 = 100;   % 位置振动包络：1 mm @ 100 Hz

out_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'output', 'simulation_output_matlab_v4');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
log_path = fullfile(out_dir, 't38_运行日志.txt');
fid = fopen(log_path, 'w', 'n', 'UTF-8');
logf = @(varargin) fprintf(fid, varargin{:});

% 参数自检：冻结常量与采样模型必须复现 ADR / 票面的读数
assert(abs(lambda_c*1e3 - 3.2029) < 5e-4, '波长应为 3.2029 mm。');
assert(abs(R_0 - 4997.003) < 0.01, '最近斜距应为 4997.003 m。');
assert(abs(W_k - 4.001) < 0.01, 'L_e 应约为 4.001 m（W = √(Rλ)）。');
assert(abs(T_win*1e3 - 96.0) < 0.05, 'T_win 应约为 96.0 ms。');
assert(abs(T_pri*1e6 - 15.15) < 0.01, 'PRI 应为 15.15 µs。');
assert(abs(T_snap/T_pri - 24) < 1e-9, '一个快照应跨 24 个发射脉冲。');
assert(abs(T_win/T_snap - 264) < 0.1, '窗内应约 264 个快照。');
assert(rate_run > 0 && rate_vib > rate_mob, '姿态率档位序错。');

logf('=== #38 积累段相位缠绕核算：8/16/32 脉冲 × 姿态/位置/W 波段 ===\n');
logf('执行：MATLAB R2021b · macOS · src/proto_t38_seg_phase_wrap.m\n');   % 执行凭据（AGENTS.md）
logf('λ = %.4f mm | 2π/λ = %.3f rad/m | v_a = %.4f m/s | R_0 = %.3f m | W = %.4f m\n', ...
    lambda_c*1e3, k_lam, v_a, R_0, W_k);
logf('T_win = %.4f ms | PRI = %.4f µs | T_snap = %.4f µs = %.0f 脉冲 | 窗内 %.1f 快照 / %.0f 脉冲\n', ...
    T_win*1e3, T_pri*1e6, T_snap*1e6, round(T_snap/T_pri), T_win/T_snap, T_win/T_pri);

%% 2. 系统模型：(a) 三维场景 + (b) 一个积累段的俯视放大
% 只画本票用到的对象：飞机、航线、目标、阵列基线 L_v、积累段（窗）、偏差位移。
% 坐标约定与 #34 一致：z 向下为正（z = H_p 为地面），x 跨航迹，y 沿航迹。
L_v    = S_gam_sa;                          % 实际 VPC 跨度，= 本票姿态项基线 (m)
L_ill  = 2*H_p*tan(lambda_c*f_snap/(2*v_a)/2);  % 驻留（照射区）长度 (m)
K_zoom = 40;                                % 亚米级几何（阵列 / 横向偏移）放大倍数
Y_half = 120;                               % 沿航迹显示半宽 (m)
X_lo   = -260;  X_hi = 80;                  % 跨航迹显示范围 (m)
p_tgt  = [x_t*K_zoom, y_t, z_t];            % 目标显示位置（横向放大）[x,y,z] (m)
y_s0   = -W_k/2;                            % 段首平台方位坐标 (m)
y_s1   = +W_k/2;                            % 段末平台方位坐标 (m)
d_dev  = 0.30;                              % 偏差位移真值（0.5 m@1 Hz 在窗内）(m)
L_ico  = 0.010*H_p;                         % 飞机图标长度尺度 (m)，放大显示
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];  % 飞机局部顶点
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];   % 机身 / 主翼 / 尾翼 / 垂尾三角面
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;   % 机头转向 -y（沿航迹）
x_tx   = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
           0.015  0.030  0.045  0.060  1.325  1.340  1.355  1.370 ...
           1.390  1.405  1.420  1.435  1.455  1.470  1.485  1.500].';
x_v    = (x_tx + (0:23)*0.060)/2; x_v = x_v(:);           % 576 个 VPC 的跨航迹坐标 (m)
d_gam_win = min(deg2rad(rate_mob)*T_win, 2*deg2rad(A_att_mob));  % 窗内 roll 变化 (rad)
ramp_end  = k_lam * 2 * x_v * d_gam_win;                  % 段末沿 x_v 的双程相位斜坡 (rad)
assert(abs((max(ramp_end) - min(ramp_end)) - k_lam*S_gam_pp*d_gam_win) < 1e-6, '峰峰斜坡不一致。');

figure('Name', '积累段相位缠绕核算系统模型（#38）', 'Color', 'w', 'Position', [60,60,1460,700]);
subplot(1,2,1); hold on;
patch([X_lo, X_hi, X_hi, X_lo], -Y_half*[1,1,-1,-1], H_p*[1,1,1,1], ...
    [0.85,0.91,0.85], 'FaceAlpha', 0.45, 'EdgeColor', 'none', 'HandleVisibility', 'off');
h_path = plot3(zeros(2,1), [-Y_half; Y_half], [0; 0], '-', ...
    'Color', [0.10,0.35,0.70], 'LineWidth', 1.8);
quiver3(0, 0.45*Y_half, 0, 0, 0.30*Y_half, 0, 0, 'Color', [0.10,0.35,0.70], ...
    'LineWidth', 2, 'MaxHeadSize', 0.6, 'HandleVisibility', 'off');
h_jet = patch('Vertices', V_jet, 'Faces', F_jet, 'FaceColor', [0.20,0.35,0.50], ...
    'EdgeColor', [0.10,0.15,0.20]);
h_arr = plot3([0, L_v*K_zoom], [0, 0], [0, 0], '-', 'Color', [0.55,0.20,0.65], 'LineWidth', 4);
h_tgt = plot3(p_tgt(1), p_tgt(2), p_tgt(3), 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.90,0.25,0.15], 'MarkerEdgeColor', 'k');
h_los = plot3([0, p_tgt(1)], [0, p_tgt(2)], [0, p_tgt(3)], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.6);
h_aux = plot3([0, 0], [0, 0], [0, H_p], '--', 'Color', [0.35,0.35,0.35], 'LineWidth', 1.2);
h_win = plot3(zeros(2,1), [y_s0; y_s1], [0; 0], '-', 'Color', [0.15,0.60,0.30], 'LineWidth', 7);
plot3(zeros(2,1), [y_s0; y_s1], [0; 0], 's', 'MarkerSize', 6, ...
    'MarkerFaceColor', [0.15,0.60,0.30], 'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
text(0, 0.26*Y_half, -900, '航向 v_a', 'Color', [0.10,0.35,0.70]);
text(p_tgt(1)+20, p_tgt(2), p_tgt(3)-300, '目标');
text(0, 0, H_p*0.45, sprintf('H_p = %.1f km', H_p/1e3));
text(X_lo*0.85, -Y_half*0.85, H_p*0.55, sprintf( ...
    '飞机图标放大；阵列与目标横向偏移按 ×%.0f 显示（非等比）。积累段与偏差位移见 (b)。', K_zoom));
xlabel('x：跨航迹 / 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向（向下为正）(m)');
title(sprintf('(a) 三维场景（亚米级几何 ×%.0f，非等比示意）', K_zoom));
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_arr, h_win], ...
    {'飞机', '航线（名义匀速直线）', '目标（横向偏移）', '斜距视线 R_0', ...
     '高度 H_p / 地距辅助线', sprintf('VPC 阵列基线 L_v（×%.0f）', K_zoom), ...
     sprintf('积累段 W = %.3f m', W_k)}, 'Location', 'northwest', 'FontSize', 8);
xlim([X_lo, X_hi]); ylim([-Y_half, Y_half]);
zlim([0, H_p]); set(gca, 'ZDir', 'reverse');   % z 向下为正：zlim 必须递增，方向用 ZDir 反
view(-62, 22); grid on; box on;

% 绘图：(b) 一个积累段的俯视放大（真比例）
subplot(1,2,2); hold on;
h_geo = plot([0, 0], [y_s0, y_s1], '-', 'Color', [0.10,0.35,0.70], 'LineWidth', 2);
h_real = plot([0, 0], [y_s0, y_s1 + d_dev], 'o--', 'Color', [0.85,0.55,0.10], ...
    'LineWidth', 2, 'MarkerSize', 7, 'MarkerFaceColor', [0.85,0.55,0.10]);
quiver(0, y_s1, 0, d_dev, 0, 'Color', [0.85,0.55,0.10], 'LineWidth', 2, 'MaxHeadSize', 3);
h_vpc = scatter(x_v, zeros(size(x_v)), 12, ramp_end, 'filled');
colormap(gca, parula(64));
h_b0 = plot(x_v([1, end]), (y_s0-0.55)*[1, 1], '-', 'Color', [0.55,0.20,0.65], 'LineWidth', 1.4);
plot([min(x_v), max(x_v)], y_s0*[1, 1], ':', 'Color', [0.15,0.60,0.30], 'LineWidth', 1.0);
plot([min(x_v), max(x_v)], y_s1*[1, 1], ':', 'Color', [0.15,0.60,0.30], 'LineWidth', 1.0);
text(min(x_v), y_s0-0.35, '段首 t = 0', 'Color', [0.15,0.60,0.30]);
text(min(x_v), y_s1+0.30, sprintf('段末 t = %.1f ms', T_win*1e3), 'Color', [0.15,0.60,0.30]);
text(mean(x_v), y_s0-1.0, sprintf('L_v = %.4f m（阵列基线）', L_v), ...
    'Color', [0.55,0.20,0.65], 'HorizontalAlignment', 'center');
xlabel('x_v：跨航迹 / 阵列 (m)'); ylabel('y：沿航迹 (m)');
title('(b) 一个积累段的俯视放大（真比例）：几何走动 vs 偏差位移');
legend([h_geo, h_real, h_vpc], {sprintf('名义匀速直线：s_{geo} = %.3f m = %.0f λ（一程）', ...
    v_a*T_win, v_a*T_win/lambda_c), sprintf('实际轨迹（含偏差位移 %.3f m = %.0f λ 一程）', ...
    d_dev, d_dev/lambda_c), '576 个 VPC（颜色 = 段末 roll 相位）'}, 'Location', 'northeast', 'FontSize', 8);
xlim([min(x_v)-0.3, max(x_v)+0.3]); ylim([y_s0-1.4, y_s1+d_dev+1.1]);
grid on; box on; drawnow;
print(gcf, '-dpng', '-r150', fullfile(out_dir, 't38_系统模型.png'));

%% 3. 三项口径写死（表前必须先有本节）
% 口径① 参考系（位置项）：阵列中心位移拆两列，各自带来源
%   几何走动 s_geo = v_a·T —— 名义匀速直线的沿航迹位移，是名义模型的一部分，被 ω-k / BP / 距离走动吸收；
%   偏差位移 Δq_dev = min(|q̇|·T, 2A) —— 相对名义匀速直线的残差，只有它破坏相干积累。
% 口径② 峰峰 / 单边（姿态项）：单边 = 偏离阵列均值的最坏投影（= ADR-0003/0006 门限口径）；
%   峰峰 = 阵列两端之差 = 2×单边（= ADR-0009「10 圈」的口径）。判据比对一律用单边，圈数一律用峰峰。
% 口径③ 基线（姿态项）：L_v = 1.4975 m = 实际 VPC 跨度；投影取最坏方向（roll 一阶线性于 x_v，
%   ∂ΔR_2way/∂γ = 2x_v）。发射阵名义口径 1.615 m 作 1.08× 保守旁注。
s_geo   = v_a * T_win;                     % 几何走动：名义匀速在窗内的沿航迹位移 (m)
n_geo   = s_geo / lambda_c;                % 几何走动的一程读数（λ）(圈)
phi_geo = k_lam * 2 * s_geo;               % 若把位移当路程差的双程相位（错读，仅作标尺）(rad)
n_geo2  = phi_geo / (2*pi);                % 上述错读的圈数 (圈)
phi_fre = k_lam * (v_a*T_win/2)^2 / R_0;   % 名义匀速真正进双程相位的二次（Fresnel）项（窗边缘）(rad)
assert(abs(phi_fre - pi/2) < 1e-3, 'W = √(Rλ) 时窗边缘 Fresnel 相位应为 π/2。');
logf('\n--- §3 口径定义与自检 ---\n');
logf('口径①参考系：几何走动 s_geo = %.4f m = %.1f λ（一程）；偏差位移 Δq_dev 单独一列。\n', s_geo, n_geo);
logf('  若（错读）把 s_geo 当双程路程差：Δφ = %.1f rad = %.1f 圈 —— 这就是「照字面算第一行即废数」的来源。\n', ...
    phi_geo, n_geo2);
logf('  名义匀速真正进双程相位的二次项（窗边缘）= %.4f rad = %.2f 圈，且完全落在匹配核内 → 残余 0。\n', ...
    phi_fre, phi_fre/(2*pi));
logf('口径②峰峰/单边：姿态给两列，峰峰 = 2×单边；判据用单边，圈数用峰峰。\n');
logf('口径③基线：L_v = %.4f m（实际 VPC 跨度）；口径旁注 名义口径 1.615 m → S = 1.615（1.08×）。\n', L_v);

%% 4. 两种失相干机制各自的门限（由 π/8 / π/2 反解）
% 角度失相干：Δφ = (2π/λ)·S_γ^eff·Δγ ≤ 门限  →  Δγ_allow = 门限/((2π/λ)·S_γ^eff)
% 位移失相干：Δφ = (2π/λ)·S_z·Δz    ≤ 门限  →  Δz_allow  = 门限/((2π/λ)·S_z)
d_gam_R1 = R1 / (k_lam*S_gam_sa);           % 角度失相干的 Δγ 容差，R1 (rad)
d_gam_R3 = R3 / (k_lam*S_gam_sa);           % 角度失相干的 Δγ 容差，R3 (rad)
d_z_R1   = R1 / (k_lam*S_z);                % 位移失相干的 Δz 容差，R1 (m)，双程 λ/16
d_z_R3   = R3 / (k_lam*S_z);                % 位移失相干的 Δz 容差，R3 (m)，双程 λ/4
rate_gate = rad2deg(d_gam_R1) / T_win;      % 免补偿姿态率门限 @ T_win (°/s)
rate_z_gate = d_z_R1 / T_win * 1e3;         % 免补偿垂直抖动率门限 @ T_win (mm/s)
assert(abs(d_z_R1 - lambda_c/16/2) < 1e-9, 'Δz 容差应折到双程路差 λ/16。');
assert(abs(rate_gate - 0.080) < 5e-4, '免补偿姿态率门限应为 0.080 °/s（ADR-0003 §3）。');
assert(abs(rate_z_gate - 1.04) < 5e-3, '免补偿垂直抖动率门限应为 1.04 mm/s（ADR-0003 §3）。');
logf('\n--- §4 两种失相干机制的门限 ---\n');
logf('角度失相干：Δγ_allow(R1) = %.4e rad = %.6f° → 率门限 %.4f °/s @ T_win\n', ...
    d_gam_R1, rad2deg(d_gam_R1), rate_gate);
logf('            Δγ_allow(R3) = %.4e rad = %.6f°\n', d_gam_R3, rad2deg(d_gam_R3));
logf('位移失相干：Δz_allow(R1) = %.4f mm（双程路差 λ/16 = %.4f mm）→ 率门限 %.4f mm/s @ T_win\n', ...
    d_z_R1*1e3, 2*d_z_R1*1e3, rate_z_gate);
logf('            Δz_allow(R3) = %.4f mm（双程路差 λ/4  = %.4f mm）\n', d_z_R3*1e3, 2*d_z_R3*1e3);

% 绘图：段内结构 —— (a) 阵列维的线性斜坡（峰峰 = 2×单边）；(b) 偏差位移的段内累计最大偏离
t_line = linspace(0, T_win, 200);                          % 段内时间轴 (s)
figure('Name', '积累段内的两项结构（#38）', 'Color', 'w', 'Position', [80,80,1320,560]);
subplot(1,2,1); hold on;
plot(x_v, ramp_end, '.', 'Color', [0.10,0.45,0.75], 'MarkerSize', 8);
plot(x_v, zeros(size(x_v)), '-', 'Color', [0.55,0.55,0.55], 'LineWidth', 1.2);
plot([max(x_v), max(x_v)], [min(ramp_end), max(ramp_end)], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.6);
plot(mean(x_v)*[1, 1], [mean(ramp_end), max(ramp_end)], '-', ...
    'Color', [0.20,0.60,0.30], 'LineWidth', 1.6);
text(max(x_v)*0.72, mean(ramp_end), sprintf('峰峰 = %.1f rad = %.2f 圈', ...
    max(ramp_end)-min(ramp_end), (max(ramp_end)-min(ramp_end))/(2*pi)), ...
    'Color', [0.85,0.25,0.15], 'HorizontalAlignment', 'right');
text(mean(x_v)*1.05, 0.97*max(ramp_end), sprintf('单边 = %.1f rad', ...
    0.5*(max(ramp_end)-min(ramp_end))), 'Color', [0.20,0.60,0.30]);
xlabel('x_v：虚拟相位中心跨航迹坐标 (m)'); ylabel('双程相位 Δφ (rad)');
title('(a) 姿态项：roll 在阵列维上是线性斜坡（峰峰 = 2 × 单边）');
legend({'段末 t = T_{win}', '段首 t = 0'}, 'Location', 'southeast');
grid on; box on;

subplot(1,2,2); hold on;
pos_show = [0.5, 1.0; 1e-3, 100; 1e-3, 10];      % 三档位置偏差：幅度 (m) / 频率 (Hz)
clr_pos = [0.85,0.25,0.15; 0.55,0.30,0.70; 0.10,0.45,0.75];
for idx_s = 1:3
    dev = abs(pos_show(idx_s,1)*sin(2*pi*pos_show(idx_s,2)*t_line));   % 相对名义直线的偏离 (m)
    semilogy(t_line*1e3, cummax(dev)*1e3, '-', 'Color', clr_pos(idx_s,:), 'LineWidth', 1.9);
end
plot([0, T_win*1e3], d_z_R1*1e3*[1, 1], '--', 'Color', [0.20,0.60,0.30], 'LineWidth', 1.5);
plot([0, T_win*1e3], lambda_c*1e3*[1, 1], ':', 'Color', [0.30,0.30,0.30], 'LineWidth', 1.3);
xlabel('段内时间 t (ms)'); ylabel('段内累计最大偏离 max|δp| (mm)');
title('(b) 位置项：偏差位移（相对名义匀速直线）的段内累计最大偏离');
legend({'0.5 m @ 1 Hz', '1 mm @ 100 Hz', '1 mm @ 10 Hz', ...
    sprintf('Δz 容差（R1）= %.3f mm', d_z_R1*1e3), sprintf('λ_W = %.3f mm', lambda_c*1e3)}, ...
    'Location', 'southeast');
grid on; box on; drawnow;
print(gcf, '-dpng', '-r150', fullfile(out_dir, 't38_段内结构.png'));

%% 5. 段长表：两套 PRF 并列
% 本机：PRF = 66 kHz；主任口述：PRF = 1.6–2.0 kHz（差 66/1.6 = 41.25×）
f_prf_all = [f_prf, f_prf_alt];             % 三套 PRF：本机 + 口述两档 (Hz)
T_p_all   = N_pulse.' ./ f_prf_all;         % 段长矩阵，行 = 脉冲数，列 = PRF 档 (s)
logf('\n--- §5 段长表（两套 PRF 并列，不许只留一套）---\n');
for idx_c = 1:numel(f_prf_all)
    logf('PRF = %6.1f kHz：', f_prf_all(idx_c)/1e3);
    for idx_r = 1:numel(N_pulse)
        logf('  N_p=%2d → T=%8.4f ms', N_pulse(idx_r), T_p_all(idx_r, idx_c)*1e3);
    end
    logf('  | 占 T_snap 的 %.2f / %.2f / %.2f 个\n', T_p_all(:, idx_c)/T_snap);
end
logf('两套 PRF 之比 = %.2f×（本机 66 kHz vs 主任口述 1.6 kHz）\n', f_prf/f_prf_alt(1));
assert(abs(f_prf/f_prf_alt(1) - 41.25) < 0.01, '两套 PRF 之比应为 41.25×。');

%% 6. 姿态项：roll 逐档 × 逐段长（yaw 并列，pitch 惰性）
% Δq_seg = min(|q̇|·T, 2A)（时间维峰峰；fT 大时被正弦峰峰 2A 截断）
rate_att = [rate_mob, rate_vib, rate_run, rate_gate];      % 四档姿态率 (°/s)
name_att = {'机动 1°@1Hz', '振动 0.05°@100Hz', '实跑裂化点 0.5°/s', '免补偿门限'};
A_att    = [A_att_mob, A_att_vib, 1e9, 1e9];               % 对应幅度 (deg)，1e9 = 不截断
logf('\n--- §6 姿态项（roll；yaw 并列；pitch 按 ADR-0002 惰性）---\n');
logf('档位              段长 T        Δγ(°)      Δφ_sa(rad)  Δφ_pp(rad)  圈_pp     ×R1     ×R3\n');
for idx_a = 1:numel(rate_att)
    for idx_c = 1:numel(f_prf_all)
        for idx_r = 1:numel(N_pulse)
            T_s   = T_p_all(idx_r, idx_c);                 % 段长 (s)
            d_gam = min(deg2rad(rate_att(idx_a))*T_s, 2*deg2rad(A_att(idx_a)));  % 段内 roll 变化 (rad)
            p_sa  = k_lam * S_gam_sa * d_gam;              % 单边双程相位 (rad)
            p_pp  = k_lam * S_gam_pp * d_gam;              % 峰峰双程相位 (rad)
            logf('%-17s %7.1f kHz/%2d %9.4f° %10.4f %11.4f %8.5f %7.3f %7.3f\n', ...
                name_att{idx_a}, f_prf_all(idx_c)/1e3, N_pulse(idx_r), rad2deg(d_gam), ...
                p_sa, p_pp, p_pp/(2*pi), p_sa/R1, p_sa/R3);
        end
    end
end
d_alp = deg2rad(rate_mob) * T_win;                             % 窗内 yaw 变化 (rad)
p_alp_sa = k_lam * S_alp_sa * d_alp;                           % yaw 单边双程相位 @ T_win (rad)
p_beta   = k_lam * dR_beta;                                    % pitch 惰性上界的双程相位 (rad)
assert(p_alp_sa < 0.02, 'yaw 项应远低于 π/8。');
assert(p_beta < 1e-4, 'pitch 项应可忽略。');
logf('并列（@ T_win）：yaw 6.3°/s → Δα = %.5f° → Δφ_sa = %.5f rad（%.1f× 低于 π/8）；\n', ...
    rad2deg(d_alp), p_alp_sa, R1/p_alp_sa);
logf('并列（@ T_win）：pitch（ADR-0002 惰性上界 双程 %.1e m）→ Δφ = %.2e rad。\n', dR_beta, p_beta);

%% 7. 位置项：几何走动 / 偏差位移 两列分开
% 偏差位移列：ΔR_2way = S_axis·Δq_dev，Δφ = (2π/λ)·ΔR_2way
logf('\n--- §7 位置项（两列分开：几何走动 vs 偏差位移）---\n');
logf('列 A 几何走动（名义匀速，被成像几何吸收；不是相干性破坏）：\n');
for idx_c = 1:numel(f_prf_all)
    for idx_r = 1:numel(N_pulse)
        s_g = v_a * T_p_all(idx_r, idx_c);                     % 段内沿航迹位移 (m)
        logf('  %5.1f kHz / %2d 脉冲：s_geo = %9.4f m = %.3f λ（一程）= %.3f 圈（双程，仅作标尺）\n', ...
            f_prf_all(idx_c)/1e3, N_pulse(idx_r), s_g, s_g/lambda_c, 2*s_g/lambda_c);
    end
end
rate_pos = 2*pi*[f_pos_mob*A_pos_mob, f_pos_v10*A_pos_v10, f_pos_v100*A_pos_v100];  % 三档位置率 (m/s)
A_pos    = [A_pos_mob, A_pos_v10, A_pos_v100];                       % 三档幅度 (m)
name_pos = {'0.5 m@1 Hz', '1 mm@10 Hz', '1 mm@100 Hz'};
S_pos    = [S_x, S_y, S_z];                                          % x / y / z 三项敏感度 (m/m)
axes_id  = 'xyz';                                                   % 轴名（字面量不能直接索引，先赋给变量）
logf('列 B 偏差位移（相对名义匀速直线的残差；破坏相干积累的就是它）：\n');
logf('档位          轴  Δq_dev(mm)  ΔR_2way(mm)   Δφ(rad)    圈        ×R1      ×R3\n');
for idx_p = 1:numel(rate_pos)
    for idx_c = 1:numel(f_prf_all)
        for idx_r = 1:numel(N_pulse)
            T_s  = T_p_all(idx_r, idx_c);
            d_q  = min(rate_pos(idx_p)*T_s, 2*A_pos(idx_p));         % 段内偏差位移 (m)
            for idx_ax = 1:3
                dR2 = S_pos(idx_ax) * d_q;                           % 双程路差 (m)
                p_d = k_lam * dR2;                                   % 双程相位 (rad)
                logf('%-13s %s %5.1fk/%2d %8.3f %11.4f %10.4f %8.4f %8.2f %7.2f\n', ...
                    name_pos{idx_p}, axes_id(idx_ax), f_prf_all(idx_c)/1e3, N_pulse(idx_r), ...
                    d_q*1e3, dR2*1e3, p_d, p_d/(2*pi), p_d/R1, p_d/R3);
            end
        end
    end
end

%% 8. W 波段：公共换算，不加第三条路程差
% 身份：1 λ_W 的双程路差 ↔ 2π rad ↔ 1.000 圈；故 Δφ = (2π/λ_W)·ΔR_2way 对姿态、位置两支通用。
logf('\n--- §8 W 波段（只作公共换算）---\n');
logf('λ_W = %.4f mm | 2π/λ_W = %.3f rad/m | 1 mm 双程路差 ↔ %.4f rad | 1 λ_W 双程 ↔ 2π rad ↔ 1.000 圈\n', ...
    lambda_c*1e3, k_lam, k_lam*1e-3);
p_att_win = k_lam * S_gam_sa * min(deg2rad(rate_mob)*T_win, 2*deg2rad(A_att_mob));
p_pos_win = k_lam * S_z * min(rate_pos(1)*T_win, 2*A_pos(1));
assert(abs((p_att_win + p_pos_win) - (k_lam*(S_gam_sa*deg2rad(rate_mob)*T_win ...
    + S_z*rate_pos(1)*T_win))) < 1e-9, 'W 项相加应等价于同一前因子的和，不得出现第二次。');
logf('验证：Δφ_att + Δφ_pos = %.3f + %.3f = %.3f rad（= (2π/λ)·（ΔR_att + ΔR_pos），前因子只出现一次）\n', ...
    p_att_win, p_pos_win, p_att_win + p_pos_win);

%% 9. 本机真实窗 96.0 ms 的一行 + 细图段
logf('\n--- §9 本机真实窗（主任问的「这段能不能直接相加」）---\n');
p_pp_win = 2*p_att_win;                                        % 姿态峰峰 @ T_win (rad)
logf('T_win = %.4f ms = %.1f 快照 = %.0f 发射脉冲（不是 16 个脉冲）\n', ...
    T_win*1e3, T_win/T_snap, T_win/T_pri);
logf('姿态 6.283°/s：Δγ = %.4f° → Δφ_sa = %.3f rad，Δφ_pp = %.3f rad = %.2f 圈（峰峰口径，ADR-0009 的「约 10 圈」）\n', ...
    rad2deg(deg2rad(rate_mob)*T_win), p_att_win, p_pp_win, p_pp_win/(2*pi));
logf('位置 0.5 m@1 Hz（z 轴）：Δz = %.3f mm → ΔR_2way = %.3f mm = %.1f λ → Δφ = %.1f rad = %.1f 圈\n', ...
    min(rate_pos(1)*T_win, 2*A_pos(1))*1e3, S_z*min(rate_pos(1)*T_win,2*A_pos(1))*1e3, ...
    2*min(rate_pos(1)*T_win,2*A_pos(1))/lambda_c, p_pos_win, p_pos_win/(2*pi));
logf('「10 圈」引用的三个必要限定：T_win = 96.0 ms、峰峰口径、姿态率 6.3°/s。缺一不可。\n');
logf('位置项 @ T_win：三档 × 三轴（S_x = %.2e、S_y = %.2e、S_z = %.2f，含公共项最大投影）\n', S_x, S_y, S_z);
logf('档位          轴  Δq_dev(mm)  ΔR_2way(mm)   Δφ(rad)    圈       ×R1      ×R3\n');
for idx_p = 1:numel(rate_pos)
    d_q_win = min(rate_pos(idx_p)*T_win, 2*A_pos(idx_p));      % 窗内偏差位移 (m)
    for idx_ax = 1:3
        dR2 = S_pos(idx_ax) * d_q_win;                         % 双程路差 (m)
        p_d = k_lam * dR2;                                      % 双程相位 (rad)
        logf('%-13s %s %10.3f %11.4f %10.4f %8.4f %8.2f %7.2f\n', name_pos{idx_p}, ...
            axes_id(idx_ax), d_q_win*1e3, dR2*1e3, p_d, p_d/(2*pi), p_d/R1, p_d/R3);
    end
end
T_dw = 528.97 / v_a;                                           % 整段驻留（细图相干孔径）(s)
d_gam_dw = min(deg2rad(rate_mob)*T_dw, 2*deg2rad(A_att_mob));  % 驻留内 roll 变化（被 2A 截断）(rad)
p_dw = k_lam * S_gam_sa * d_gam_dw;                            % 细图段姿态双程相位 (rad)
logf('细图段（整段驻留 %.2f s）：Δγ = %.4f°（已按正弦峰峰 2A 截断）→ Δφ_sa = %.1f rad → ×R3 = %.1f\n', ...
    T_dw, rad2deg(d_gam_dw), p_dw, p_dw/R3);

%% 10. 采样耦合：可直接相加的最大脉冲数 N_p,max 与「平稳段能多抽」
% N_p,max = T_allow / PRI，T_allow = Δq_allow / |q̇|；多抽倍率 = T_win / T_allow
logf('\n--- §10 采样耦合（PRF / T_snap / 可用脉冲数）---\n');
name_cpl = {'姿态 6.283°/s', '姿态 0.5°/s', '姿态 0.080°/s', ...
            '位置 z 0.5 m@1 Hz', '位置 z 1 mm@10 Hz', '位置 z 1 mm@100 Hz'};
rate_cpl = [deg2rad(rate_mob), deg2rad(rate_run), deg2rad(rate_gate), rate_pos];
dch_cpl  = [d_gam_R1, d_gam_R1, d_gam_R1, repmat(d_z_R1, 1, 3)];   % 对应 R1 的 Δq 容差
logf('档位                  Δq_allow       T_allow     N_p@66k  N_p@1.6k  多抽倍率\n');
for idx_q = 1:numel(rate_cpl)
    T_all = dch_cpl(idx_q) / rate_cpl(idx_q);                  % 该档下可直接相加的时长 (s)
    logf('%-20s %.6e %10.2f µs %8.2f %8.2f %9.2f\n', name_cpl{idx_q}, dch_cpl(idx_q), ...
        T_all*1e6, T_all/T_pri, T_all*1.6e3, T_win/T_all);
end

%% 11. 结论行（一条结论只引一档）
logf('\n--- §11 结论 ---\n');
T_8 = N_pulse(1) / f_prf;                                      % 8 个发射脉冲的段长 (s)
p_8_att = k_lam * S_gam_sa * deg2rad(rate_mob) * T_8;          % 8 脉冲段姿态相位 (rad)
p_8_pos = k_lam * S_z * rate_pos(1) * T_8;                     % 8 脉冲段位置相位 (rad)
logf('本机 66 kHz / 8 脉冲（%.1f µs）：姿态 %.3f×R1（过），位置 %.2f×R1（不过）→ 合计不能直接相加，差 %.2f×（R1）。\n', ...
    T_8*1e6, p_8_att/R1, p_8_pos/R1, (p_8_att + p_8_pos)/R1);
p_tot_win = p_att_win + p_pos_win;                             % 本机窗三项合并（W 不加第二次）(rad)
logf('本机 96.0 ms 窗：Δφ = %.1f rad（姿态 %.1f + 位置 %.1f），×R1 = %.0f；R3 下 ×%.0f。\n', ...
    p_tot_win, p_att_win, p_pos_win, p_tot_win/R1, p_tot_win/R3);
logf('结论口径：粗图只引 R1 π/8，细图只引 R3 π/2；R2 2π–3π 不在本票范围。\n');

%% 12. 绘图：缠绕量 vs 段长（对数），两条门限线
T_scan = logspace(log10(20e-6), log10(1), 400);                 % 段长扫描 (s)
p_scan_att = k_lam * S_gam_sa * deg2rad(rate_mob) * T_scan;     % 姿态 6.283°/s 单边 (rad)
p_scan_pos = k_lam * S_z * rate_pos(1) * T_scan;                % 位置 0.5 m@1 Hz 单边 (rad)
assert(all(p_scan_att > 0) && all(p_scan_pos > 0), '扫描相位应为正。');

figure('Name', '积累段相位缠绕 vs 段长（#38）', 'Color', 'w', 'Position', [120,120,940,620]);
h_att = loglog(T_scan*1e3, p_scan_att, '-', 'Color', [0.10,0.45,0.75], 'LineWidth', 2); hold on;
h_pos = loglog(T_scan*1e3, p_scan_pos, '-', 'Color', [0.85,0.25,0.15], 'LineWidth', 2);
h_r1  = yline(R1, '--', 'R1 = π/8（粗图）', 'Color', [0.20,0.60,0.30], 'LineWidth', 1.6, ...
    'LabelHorizontalAlignment', 'left');
h_r3  = yline(R3, '--', 'R3 = π/2（细图）', 'Color', [0.55,0.30,0.70], 'LineWidth', 1.6, ...
    'LabelHorizontalAlignment', 'left');
h_pts = loglog(T_p_all(:,1)*1e3, k_lam*S_gam_sa*deg2rad(rate_mob)*T_p_all(:,1), 'o', ...
    'MarkerSize', 7, 'MarkerFaceColor', 'w', 'Color', [0.10,0.45,0.75]);
xline(T_win*1e3, ':', sprintf('T_win = %.1f ms', T_win*1e3), ...
    'Color', [0.30,0.30,0.30], 'LineWidth', 1.4, 'LabelVerticalAlignment', 'bottom');
xline(T_snap*1e3, ':', sprintf('T_snap = %.1f µs', T_snap*1e6), ...
    'Color', [0.55,0.55,0.55], 'LineWidth', 1.2, 'LabelVerticalAlignment', 'top');
xlabel('积累段时长 T (ms)'); ylabel('单边双程相位缠绕 Δφ_{sa} (rad)');
title('两种失相干机制的门限达标段长：位置项比姿态项早 3 个数量级');
legend([h_att, h_pos, h_r1, h_r3, h_pts], ...
    {'姿态 roll 6.283 °/s', '位置 z 0.5 m @ 1 Hz', 'R1 = π/8（粗图）', 'R3 = π/2（细图）', ...
     '8 / 16 / 32 脉冲'}, 'Location', 'northwest', 'FontSize', 10);
grid on; box on; set(gca, 'FontSize', 11); drawnow;
print(gcf, '-dpng', '-r150', fullfile(out_dir, 't38_缠绕量.png'));

logf('\n结果已写入 %s\n', out_dir);
fclose(fid);
fprintf('t38 完成：日志 %s\n', log_path);
