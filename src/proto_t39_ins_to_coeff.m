%% #39 惯导时间序列 → 窗内 3–4 个实系数的映射（D4 前置）
% 口径来源：docs/adr/0009 §4（闭环四段、低频惯导/高频自聚焦）、docs/adr/0004 §5（跨航迹线性必修）、
%           docs/adr/0006 §2（S_q^eff = 偏离阵列均值的最坏一阶投影）、docs/adr/0003 §3（惯导精度档位）。
% 镜像：tools/t39_ins_to_coeff_mirror.py（本机无 MATLAB 时的执行路径，逐式同构、断言同源）。
% 运行：cd src; matlab -batch "proto_t39_ins_to_coeff"
% 产物：output/simulation_output_matlab_v4/t39_{系统模型,映射与残差,精度与上送率}.png、t39_运行日志.txt
% 边界：本票只到「残余双程相位」；残余 → 散焦 → 还差多少精度是 #35。

%% 1. 参数：冻结常量 + 本机采样模型 + 惯导精度档位
c_0       = 299792458;                     % 真空光速 (m/s)，不用 3e8
f_rc      = 93.6e9;                        % 载频 (Hz)
lambda_c  = c_0 / f_rc;                    % 波长 (m)，= 3.2029 mm
k_lam     = 2*pi / lambda_c;               % 双程相位前因子 2π/λ (rad/m)
v_a       = 41.6666667;                    % 平台沿航迹速度 (m/s)
H_p       = 5000;                          % 平台高度，坐标 z 向下为正 (m)
x_t       = -5.0;                          % 目标跨航迹坐标 (m)
y_t       = 2.5;                           % 目标方位坐标 (m)
z_t       = H_p - 3.0;                     % 目标距离向坐标，与 #34 / #38 同口径 (m)
R_0       = sqrt(x_t^2 + z_t^2);           % 最近斜距 (m)
W_k       = sqrt(R_0*lambda_c);            % 窗长 W = L_e (m)
T_win     = W_k / v_a;                     % 本机相干窗时长 (s)
f_prf     = 66e3;                          % 本机 PRF (Hz)
f_snap    = f_prf / 24;                    % 快照率 (Hz)，24 时隙 TDMA

R1        = pi/8;                          % 粗图档：双程相位 π/8（可忽略）
R2_lo     = 2*pi;                          % 粗图容差下界（#18 实测 2π–3π，只作旁证，不进判据）

S_gam_sa  = 1.4975;                        % roll 偏离阵列均值投影 = L_v (m/rad)
S_alp_sa  = 7.7e-4;                        % yaw 偏离阵列均值 (m/rad)
S_x       = 2.58e-3;                       % x_c 含公共项最大投影 (m/m)
S_y       = 1.02e-3;                       % y_c 含公共项最大投影 (m/m)
S_z       = 2.00;                          % z_c 含公共项最大投影 (m/m)

% 惯导精度档位（ADR-0003 §3 的三档，本票把它们当「带内率误差 ε」用）
eps_att_gate = 0.080;                      % 免补偿门限档：角速率误差 (°/s)
eps_z_gate   = 1.04e-3;                    % 免补偿门限档：垂直速度误差 (m/s)
eps_att_run  = 0.5;                        % #18 实跑粗图裂化点 (°/s)
eps_att_mob  = 6.283185307179587;          % 保守机动包络：角速率 (°/s)
eps_z_mob    = 3.141592653589793;          % 保守机动包络：垂直速度 (m/s)

eps_z_run    = S_gam_sa * (eps_att_run*pi/180) / S_z;      % 与 roll 0.5°/s 同缠绕量的垂直率 (m/s)

% 运动档（ADR-0003 §4）
A_att_mob = 1.0;   f_att_mob = 1;          % 刚体机动包络：1° @ 1 Hz
A_att_vib = 0.05;  f_att_vib = 100;        % 结构振动包络：0.05° @ 100 Hz
A_pos_mob = 0.5;   f_pos_mob = 1;          % 位置机动包络：0.5 m @ 1 Hz

dt_list   = [1 2 5 10 20 50 100];          % 上送间隔扫描 (ms)，ADR-0003 §5

% 阵列：576 个 VPC 的跨航迹坐标，与 #38 同源
x_tx_set  = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
              0.015  0.030  0.045  0.060  1.325  1.340  1.355  1.370 ...
              1.390  1.405  1.420  1.435  1.455  1.470  1.485  1.500];   % 发射阵元跨航迹坐标 (m)
x_rx_set  = (0:23) * 0.060;                                              % 接收阵元臂长 (m)
X_V       = reshape((x_tx_set(:) + x_rx_set) / 2, [], 1);                % 576 个 VPC 的跨航迹坐标 (m)
CHI       = 2 * (X_V - mean(X_V)) / S_gam_sa;                            % 归一化跨航迹坐标，max|χ| = 1
CHI       = CHI(:).';                                                    % 行向量，便于外积 (1×576)
N_v       = numel(CHI);                                                  % 阵元数 = 576

T_grid    = linspace(-T_win/2, T_win/2, 265);               % 窗内相位评估网格 (s)
tau_grid  = 2 * T_grid / T_win;                             % 归一化慢时间 τ ∈ [−1, 1]
n_t       = numel(T_grid);                                  % 慢时刻样本数
phi_set   = (0:7) * (2*pi/8);                               % 窗在正弦中的 8 个相位（取最坏）

out_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'output', 'simulation_output_matlab_v4');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
log_path = fullfile(out_dir, 't39_运行日志.txt');
fid = fopen(log_path, 'w', 'n', 'UTF-8');
logf = @(varargin) fprintf(fid, varargin{:});

% 双程相位扰动（一阶、显式 x_v）：Δφ(t,χ) = k·(L_v·γ(t)·χ + S_z·z(t))
% 公共项（S_x·x + S_y·y）与 z 同构（无 χ 结构），本票只带 z 一路。
phase_true = @(t, g, z) k_lam * (S_gam_sa * (g(:) * CHI) + (S_z * z(:)) * ones(1, N_v));

% 两个口径（见 §5）：C1 = 段内变化（#38 口径，比对 π/8）；C2 = 窗内去均值单边（显示）
met_c1 = @(p) max(max(p, [], 1) - min(p, [], 1));           % 逐阵元 (max_t − min_t) 取最坏
met_c2 = @(p) max(abs(p(:) - mean(p(:))));                  % 窗内去均值后的最大偏离

% 参数自检：冻结常量与采样模型必须复现 ADR / #38 的读数
assert(abs(lambda_c*1e3 - 3.2029) < 5e-4, '波长应为 3.2029 mm。');
assert(abs(W_k - 4.001) < 0.01 && abs(T_win*1e3 - 96.0) < 0.05, '窗长/窗时应为 4.001 m/96.0 ms。');
assert(abs((max(X_V) - min(X_V)) - S_gam_sa) < 1e-9, 'VPC 跨度应等于 L_v。');
assert(abs(max(abs(CHI)) - 1) < 1e-12, 'χ 应按 L_v/2 归一化，max|χ| = 1。');
assert(abs(eps_z_run - 6.53e-3) < 1e-4, '同缠绕量的垂直率应约 6.53 mm/s。');
assert(cond(basis_mat(T_grid, CHI, T_win, 4)) < 100, '4 列基函数的设计矩阵条件数过大。');

logf('=== #39 惯导时间序列 → 窗内 3–4 个实系数的映射 ===\n');
logf('执行：MATLAB R2021b · macOS · src/proto_t39_ins_to_coeff.m\n');   % 执行凭据（AGENTS.md）
logf('λ = %.4f mm | 2π/λ = %.3f rad/m | W = %.4f m | T_win = %.4f ms | 1/T_win = %.3f Hz\n', ...
    lambda_c*1e3, k_lam, W_k, T_win*1e3, 1/T_win);
logf('基线 L_v = S_γ^eff = %g m | S_z = %g | S_x = %g | S_y = %g | S_α^eff = %g | VPC = %d\n', ...
    S_gam_sa, S_z, S_x, S_y, S_alp_sa, N_v);
logf('注：本日志与图由本 .m 直接产出；tools/t39_ins_to_coeff_mirror.py 是同构镜像（同批断言，可交叉复跑）。\n');

%% 2. 系统模型：(a) 三维场景 + (b) 窗内相位面
L_v    = S_gam_sa;                         % 实际 VPC 跨度，= 姿态项基线 (m)
K_zoom = 40;                               % 亚米级几何（阵列 / 横向偏移）放大倍数
Y_half = 120;                              % 沿航迹显示半宽 (m)
p_tgt  = [x_t*K_zoom, y_t, z_t];           % 目标显示位置（横向放大）[x,y,z] (m)
y_s0   = -W_k/2;                           % 段首平台方位坐标 (m)
y_s1   = +W_k/2;                           % 段末平台方位坐标 (m)
L_ico  = 0.010*H_p;                        % 飞机图标长度尺度 (m)，放大显示
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];  % 飞机局部顶点
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];                                % 机身 / 主翼 / 尾翼 / 垂尾三角面
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;                  % 机头转向 -y（沿航迹）

figure('Position', [80 80 1480 680], 'Color', 'w');
ax3 = subplot(1, 2, 1);
hold(ax3, 'on');
patch(ax3, [-260 80 80 -260], [-Y_half -Y_half Y_half Y_half], [H_p H_p H_p H_p], ...
      [0.85 0.91 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.45);
patch(ax3, 'Vertices', V_jet, 'Faces', F_jet, 'FaceColor', [0.20 0.35 0.50], ...
      'EdgeColor', [0.10 0.15 0.20]);
plot3(ax3, [0 0], [-Y_half Y_half], [0 0], '-', 'Color', [0.10 0.35 0.70], ...
      'LineWidth', 1.8, 'DisplayName', '航线（名义匀速直线）');
quiver3(ax3, 0, 0.45*Y_half, 0, 0, 0.3*Y_half, 0, 0, 'Color', [0.10 0.35 0.70], ...
        'LineWidth', 2, 'MaxHeadSize', 2);
plot3(ax3, [0 L_v*K_zoom], [0 0], [0 0], '-', 'Color', [0.55 0.20 0.65], 'LineWidth', 4, ...
      'DisplayName', sprintf('VPC 阵列基线 L_v = %.4f m（×%g）', L_v, K_zoom));
plot3(ax3, p_tgt(1), p_tgt(2), p_tgt(3), 'p', 'MarkerSize', 14, ...
      'MarkerFaceColor', [0.90 0.25 0.15], 'MarkerEdgeColor', 'k', ...
      'DisplayName', '目标（横向偏移 ×40）');
plot3(ax3, [0 p_tgt(1)], [0 p_tgt(2)], [0 p_tgt(3)], '-', 'Color', [0.85 0.25 0.15], ...
      'LineWidth', 1.8, 'DisplayName', '斜距视线 R_0');
plot3(ax3, [0 0], [0 0], [0 H_p], '--', 'Color', [0.35 0.35 0.35], ...
      'LineWidth', 1.2, 'DisplayName', '高度 H_p');
plot3(ax3, [0 p_tgt(1)], [0 p_tgt(2)], [H_p H_p], ':', 'Color', [0.45 0.45 0.45], ...
      'LineWidth', 1.2);
plot3(ax3, [0 0], [y_s0 y_s1], [0 0], '-', 'Color', [0.15 0.60 0.30], 'LineWidth', 10, ...
      'DisplayName', sprintf('一个预求和窗 W = %.3f m（%.1f ms）', W_k, T_win*1e3));
plot3(ax3, [0 0], [y_s0 y_s1], [0 0], 'o', 'MarkerSize', 8, 'MarkerFaceColor', 'w', ...
      'MarkerEdgeColor', [0.10 0.45 0.20], 'LineWidth', 2);
text(ax3, 0, 0.26*Y_half, -900, '航向 v_a', 'FontSize', 9, 'Color', [0.10 0.35 0.70]);
text(ax3, p_tgt(1)+20, p_tgt(2), p_tgt(3)-300, '目标', 'FontSize', 9);
text(ax3, 0, 0, H_p*0.45, sprintf('H_p = %.1f km', H_p/1e3), 'FontSize', 9);
text(ax3, 30, -60, 3400, sprintf('窗 W = %.2f m（%.1f ms）\n窗内相位面见右图 (b）', ...
     W_k, T_win*1e3), 'FontSize', 8.6, 'Color', [0.10 0.45 0.20]);
xlabel(ax3, 'x：跨航迹 / 阵列 (m)');
ylabel(ax3, 'y：方位向 / 沿航迹 (m)');
zlabel(ax3, 'z：距离向（向下为正）(m)');
title(ax3, '(a) 三维场景：一个预求和窗 + 阵列基线（亚米级几何 ×40，非等比）');
view(ax3, -62, 22);
xlim(ax3, [-260 80]); ylim(ax3, [-Y_half Y_half]); zlim(ax3, [0 H_p]);
grid(ax3, 'on');
legend(ax3, 'Location', 'northwest', 'FontSize', 7.6);

% 右图：窗内相位面 —— 四项取同一量级（各 ~20 rad），系数用 §4 的闭式，不是某一真实算例
ax2 = subplot(1, 2, 2);
[tau_m, chi_m] = meshgrid(linspace(-1, 1, 41), linspace(-1, 1, 41));
c1_demo = k_lam * S_z * 0.106 * T_win / 2;      % v_z = 0.106 m/s 对应的 c_1 (rad)
c2_demo = k_lam * S_gam_sa * 7e-3;              % γ̄ = 0.007 rad 对应的 c_2 (rad)
c3_demo = k_lam * S_gam_sa * 0.142 * T_win / 2; % γ̇ = 0.142 rad/s 对应的 c_3 (rad)
c4_demo = k_lam * S_z * 4.0 * T_win^2 / 8;      % a_z = 4 m/s² 对应的 c_4 (rad)
surf(ax2, tau_m, chi_m, c1_demo*tau_m + c2_demo*chi_m + c3_demo*tau_m.*chi_m + c4_demo*tau_m.^2, ...
     'EdgeColor', 'none');
xlabel(ax2, 'τ = 2t/T_win（沿航迹 / 慢时间）');
ylabel(ax2, 'χ = 2(x_v−均值)/L_v（跨航迹 / 阵列）');
zlabel(ax2, '双程相位 (rad)');
title(ax2, {'(b) 窗内相位面 = 5 个基函数的叠加（c0 常数略去，其余四项各 ~20 rad）', ...
            'c1τ ↔ 垂直速度 · c2χ ↔ roll 均值 · c3τχ ↔ roll 角速率 · c4τ² ↔ 垂直加速度'});
view(ax2, -52, 24);
grid(ax2, 'on');
text(ax2, -0.95, -0.95, 0.85*max(c1_demo + c2_demo + c3_demo + c4_demo), ...
     sprintf('c1 = %.1f\nc2 = %.1f\nc3 = %.1f\nc4 = %.1f  (rad)', ...
     c1_demo, c2_demo, c3_demo, c4_demo), 'FontSize', 8.5, 'BackgroundColor', [1 1 1]);
print(gcf, fullfile(out_dir, 't39_系统模型.png'), '-dpng', '-r150');
close(gcf);

%% 3. 映射：五个系数各吃惯导的哪一个窗内统计量（闭式 + 数值校核）
logf('\n--- §3 映射：五个系数各吃惯导的哪一个窗内统计量（τ = 2t/T_win、χ = 2(x_v−均值)/L_v）---\n');
g_bar = 0.01;   % 窗内 roll 均值 (rad)
g_dot = 0.05;   % 窗内 roll 角速率 (rad/s)
z_bar = 1.0;    % 窗内垂直位置均值 (m)
v_z   = 0.5;    % 窗内垂直速度 (m/s)
a_z   = 2.0;    % 窗内垂直加速度 (m/s²)
g_poly = g_bar + g_dot*T_grid;
z_poly = z_bar + v_z*T_grid + 0.5*a_z*T_grid.^2;
c_ls   = fit_coeff(T_grid, CHI, T_win, phase_true(T_grid, g_poly, z_poly), 5);
c_cf   = [k_lam*S_z*z_bar, ...                % c_0 ← 窗内垂直位置均值
          k_lam*S_z*v_z*T_win/2, ...          % c_1 ← 窗内垂直速度
          k_lam*S_gam_sa*g_bar, ...           % c_2 ← 窗内 roll 均值
          k_lam*S_gam_sa*g_dot*T_win/2, ...   % c_3 ← 窗内 roll 角速率
          k_lam*S_z*a_z*T_win^2/8].';         % c_4 ← 窗内垂直加速度
ls_err = max(abs(c_ls - c_cf));                                             % 闭式 vs 最小二乘的最大偏差 (rad)
ls_tol = 1e-9*max(1, max(abs(c_cf)));                                        % 相对 1e-9（ADR-0010 §1）
assert(ls_err < ls_tol, sprintf('闭式系数与最小二乘不一致：max|Δ| = %.3e rad，容差 %.3e rad（比值 %.1f×）。', ...
    ls_err, ls_tol, ls_err/ls_tol));
c_name = {'c_0 · 1', 'c_1 · τ', 'c_2 · χ', 'c_3 · τχ', 'c_4 · τ²'};
c_src  = {'窗内垂直位置均值 z̄', '窗内垂直速度 v_z', '窗内 roll 均值 γ̄', ...
          '窗内 roll 角速率 γ̇', '窗内垂直加速度 a_z'};
for idx_c = 1:5
    logf('  %-9s = %12.4f   ← 惯导统计量：%s\n', c_name{idx_c}, c_cf(idx_c), c_src{idx_c});
end
logf('  同构项：x_c / y_c 与 z_c 同一条（无 χ 结构，进 c_0/c_1/c_4）；α 与 γ 同一条（有 χ 结构，进 c_2/c_3），\n');
logf('          系数比 S_α^eff/S_γ^eff = %.3e。\n', S_alp_sa/S_gam_sa);

%% 4. 两个口径 + 与 #38 的对齐
logf('\n--- §4 两个口径 + 与 #38 的对齐（口径错 2× 就在这几行炸）---\n');
logf('口径① 段内变化 C1 = 逐阵元 (max_t − min_t)，取最坏阵元 → 与 #38 的 Δφ_sa 同口径，比对 π/8\n');
logf('口径② 窗内去均值单边 C2 = max|res − 均值| → 系数本身的量纲（显示列）\n');
g_r = (eps_att_gate*pi/180) * T_grid;                 % 门限档：roll 匀速斜坡 (rad)
z_r = eps_z_gate * T_grid;                            % 门限档：垂直匀速斜坡 (m)
c1_att = met_c1(phase_true(T_grid, g_r, 0*g_r));      % 姿态项 C1 (rad)
c1_pos = met_c1(phase_true(T_grid, 0*g_r, z_r));      % 位置项 C1 (rad)
p_tot  = phase_true(T_grid, g_r, z_r);
c1_tot = met_c1(p_tot);                               % 合计 C1 (rad)
c2_tot = met_c2(p_tot);                               % 合计 C2 (rad)
logf('门限档（%g °/s + %.2f mm/s，T_win）：\n', eps_att_gate, eps_z_gate*1e3);
logf('  姿态项 C1 = %.4f rad = %.4f×R1；位置项 C1 = %.4f = %.4f×R1\n', ...
     c1_att, c1_att/R1, c1_pos, c1_pos/R1);
logf('  合计 C1 = %.4f rad（#38 表里 0.79 rad）；C2_合计 = %.4f rad；C1/C2 = %.4f\n', ...
     c1_tot, c2_tot, c1_tot/c2_tot);
assert(abs(c1_att/R1 - 1) < 5e-3 && abs(c1_pos/R1 - 1) < 5e-3, '门限档单项应恰好 1×π/8。');
assert(abs(c1_tot - 0.79) < 0.01 && abs(c1_tot/c2_tot - 2) < 1e-6, '与 #38 的三个主数不一致。');
logf('  → #38 的三个主数逐位复现（姿态 0.393 / 位置 0.393 / 合计 0.79）：本票与 #38 同一把尺。\n');
logf('  → 两口径对「τ 型」残差恒差 2×；对「τ² 型」差 1.5×。不许用一个固定 2× 换算，两列各自算。\n');
logf('  → 若把「窗内去均值」实现成「减首点」，τ 型残差会读成 C1 而不是 C2 —— 正好 2×，量级看上去还是对的。\n');
tau_rep  = repmat(tau_grid(:), 1, N_v);
tau2_rep = tau_rep.^2;
assert(abs(met_c1(tau_rep)/met_c2(tau_rep) - 2) < 1e-9, 'τ 型的两口径比应为 2。');
assert(abs(met_c1(tau2_rep)/met_c2(tau2_rep) - 1.5) < 1e-2, 'τ² 型的两口径比应约 1.5。');
logf('  → 三种基函数形状的换算比（断言已过）：τ 与 τχ → %.2f；τ² → %.3f（连续极限 1.50）。\n', ...
     met_c1(tau_rep)/met_c2(tau_rep), met_c1(tau2_rep)/met_c2(tau2_rep));

%% 5. 档位梯：多少系数够（每个算例按 8 个窗相位取最坏）
logf('\n--- §5 档位梯（每个算例按 8 个窗相位取最坏；残余单位 rad）---\n');
tier_name = {'0p 无补偿', '3p {1,τ,χ}', '4p +τχ', '5p +τ²', '6p +τ²χ'};
tier_nb   = [0 3 4 5 6];
case_name = {'roll 1°@1 Hz', '垂直 0.5 m@1 Hz', '振动 0.05°@100 Hz'};
tier_c1   = zeros(5, 3);                   % 档位 × 算例 的 C1 (rad)
tier_c2   = zeros(5, 3);                   % 同一格的 C2 (rad)
nc_att    = 0;  nc_pos = 0;                % 无补偿的两项基准 (rad)
for idx_t = 1:5
    for idx_case = 1:3
        worst1 = 0; worst2 = 0;
        for ph = phi_set
            switch idx_case
                case 1
                    q = (A_att_mob*pi/180) * sin(2*pi*f_att_mob*T_grid + ph);
                    p = phase_true(T_grid, q, 0*q);
                case 2
                    q = A_pos_mob * sin(2*pi*f_pos_mob*T_grid + ph);
                    p = phase_true(T_grid, 0*q, q);
                otherwise
                    q = (A_att_vib*pi/180) * sin(2*pi*f_att_vib*T_grid + ph);
                    p = phase_true(T_grid, q, 0*q);
            end
            if tier_nb(idx_t) > 0
                p = p - recon_phase(T_grid, CHI, T_win, ...
                                    fit_coeff(T_grid, CHI, T_win, p, tier_nb(idx_t)), ...
                                    tier_nb(idx_t));
            end
            worst1 = max(worst1, met_c1(p));
            worst2 = max(worst2, met_c2(p));
        end
        tier_c1(idx_t, idx_case) = worst1;
        tier_c2(idx_t, idx_case) = worst2;
    end
    logf('%-11s C1: %9.4f %9.4f %9.4f  | C2: %9.4f %9.4f %9.4f\n', tier_name{idx_t}, ...
         tier_c1(idx_t, 1), tier_c1(idx_t, 2), tier_c1(idx_t, 3), ...
         tier_c2(idx_t, 1), tier_c2(idx_t, 2), tier_c2(idx_t, 3));
end
nc_att = tier_c1(1, 1);  nc_pos = tier_c1(1, 2);
assert(tier_c1(3,1) < tier_c1(2,1)/5, '交叉项应把 roll 残余压掉 5 倍以上。');
assert(tier_c1(4,2) < tier_c1(3,2)/5, 'τ² 应把垂直残余压掉 5 倍以上。');
assert(tier_c1(5,3) > 0.9*tier_c1(1,3), '振动档不应被多项式基改善。');
logf('  读法 1：roll 档靠「交叉」—— 3p→4p 是 %.1f→%.2f rad（%.0f×），缺交叉等于没补 roll（ADR-0004 §5）。\n', ...
     tier_c1(2,1), tier_c1(3,1), tier_c1(2,1)/tier_c1(3,1));
logf('  读法 2：垂直档靠 τ² —— 4p→5p 是 %.2f→%.2f rad；6p 的 τ²χ 对它无效（垂直项无 χ 结构）。\n', ...
     tier_c1(3,2), tier_c1(4,2));
logf('  读法 3：振动档全部无效（0.05°@100 Hz 窗内 ~10 周期，多项式基表示不了）→ 归自聚焦（#35）。\n');
logf('  读法 4：5p 在垂直 1 Hz/0.5 m 下仍是 %.2f rad > 2π —— R1 与 2π 都过不了；该档要 τ³、缩窗、或交自聚焦。\n', ...
     tier_c1(4,2));

%% 6. 误差传播：四条通道
logf('\n--- §6 误差传播：四条通道，别混（ε × Δt 不是相乘关系）---\n');
logf('通道  惯导里的什么        进哪里                     窗内残余 C1 闭式        与 Δt 的关系\n');
logf(' Ⅰ   带内低频（偏置/率偏置）  c_0/c_1/c_2/c_3         (2π/λ)·S_q^eff·|ε|·T_win  无关\n');
logf(' Ⅱ   带外测量噪声（抖）      被最小二乘平均掉          (2π/λ)·S_q^eff·A/(π f_v T) 无关\n');
logf(' Ⅲ   带外真运动（振动）      进不去（基函数表示不了）  全幅                    无关 → #35\n');
logf(' Ⅳ   实施方式（零阶保持）    ——                        (2π/λ)·S_q^eff·|q̇|·Δt/2   线性\n');
logf('关键读法：补偿把 π/8 判据从「真实运动」搬到「惯导误差」，判据形式不变、对象变了。\n');
logf('  所以「惯导精度 = 免补偿门限档」正好意味着「补偿后残余 = π/8」；要更好就得比门限档更准。\n');
logf('\n(a) 通道 Ⅰ（惯导带内率误差 ε）——系数误差与残余（与 Δt 无关）\n');
gate_name = {'免补偿门限档', '#18 裂化点档', '保守机动包络'};
gate_att  = [eps_att_gate, eps_att_run, eps_att_mob];    % 姿态率误差 (°/s)
gate_z    = [eps_z_gate,   eps_z_run,   eps_z_mob];      % 垂直速度误差 (m/s)
logf('档位              ε_γ̇(°/s)  δc_3(rad)  残余 C1(rad)  ×R1   ×2π  |  ε_ż(mm/s)  δc_1(rad)  残余 C1(rad)  ×R1\n');
for idx_g = 1:3
    dc3 = k_lam*S_gam_sa*(gate_att(idx_g)*pi/180)*T_win/2;   % 姿态系数误差 (rad)
    r3  = 2*dc3;                                             % 姿态残余 C1 (rad)
    dc1 = k_lam*S_z*gate_z(idx_g)*T_win/2;                   % 垂直系数误差 (rad)
    r1_ = 2*dc1;                                             % 垂直残余 C1 (rad)
    logf('%-16s %9.4f %10.4f %12.4f %6.2f %6.2f  | %9.3f %10.4f %12.4f %6.2f\n', ...
         gate_name{idx_g}, gate_att(idx_g), dc3, r3, r3/R1, r3/R2_lo, gate_z(idx_g)*1e3, dc1, r1_, r1_/R1);
end
assert(abs(k_lam*S_gam_sa*(eps_att_gate*pi/180)*T_win/R1 - 1) < 5e-3, '门限档姿态残余应恰好 π/8。');
assert(abs(k_lam*S_z*eps_z_gate*T_win/R1 - 1) < 5e-3, '门限档位置残余应恰好 π/8。');
logf('  → 门限档两行都恰好 1.00×π/8（档位定义的自洽性检验，与 #38 逐位一致）。\n');
logf('  → 粗图（2π）允许的带内误差：姿态 ≈ %.2f °/s，垂直 ≈ %.1f mm/s —— 与 #18 的 0.5 °/s 裂化点同量级。\n', ...
     (R2_lo/(k_lam*S_gam_sa*T_win))*180/pi, (R2_lo/(k_lam*S_z*T_win))*1e3);
g_true = g_bar + g_dot*T_grid;
g_bias = g_true + (0.3*pi/180)*T_grid;
r_bias = met_c1(phase_true(T_grid, g_true, 0*g_true) - ...
                recon_phase(T_grid, CHI, T_win, ...
                            fit_coeff(T_grid, CHI, T_win, phase_true(T_grid, g_bias, 0*g_bias), 4), 4));
cf_bias = k_lam*S_gam_sa*(0.3*pi/180)*T_win;
assert(abs(r_bias/cf_bias - 1) < 5e-3, '率偏置残余与闭式不一致。');
logf('  数值校核：0.3 °/s 率偏置（> 三条档位）→ 相对真值残余 C1 = %.4f rad，闭式 %.4f rad。\n', r_bias, cf_bias);

logf('\n(b) 通道 Ⅱ（带外测量噪声）——最小二乘是个低通，噪声被平均掉\n');
logf('  f_v·T_win   泄漏 P/A    闭式 1/(π f_v T)   |  A = 0.05° 的相位幅值 2.56 rad → 泄漏(rad)\n');
fv_t = [1 2 4 9.6 20];
leak = zeros(1, numel(fv_t));              % 各 f_v·T_win 的泄漏系数
for idx_f = 1:numel(fv_t)
    f_v = fv_t(idx_f)/T_win;
    v   = (A_att_vib*pi/180) * sin(2*pi*f_v*T_grid);
    c_v = fit_coeff(T_grid, CHI, T_win, phase_true(T_grid, v, 0*v), 4);
    leak(idx_f) = max(abs(c_v(2)), abs(c_v(4))) / (k_lam*S_gam_sa*(A_att_vib*pi/180));
    logf('%10.1f %10.4f %14.4f   | %9.4f (%.3f×R1)\n', fv_t(idx_f), leak(idx_f), ...
         1/(pi*fv_t(idx_f)), k_lam*S_gam_sa*(A_att_vib*pi/180)*leak(idx_f), ...
         k_lam*S_gam_sa*(A_att_vib*pi/180)*leak(idx_f)/R1);
end
assert(leak(4) < 0.1 && leak(1) > 0.5, '泄漏系数的趋势不对。');
logf('  → 带外测量噪声（100 Hz、0.05°）只泄漏 %.3f rad —— 相对 R1 可忽略；\n', ...
     k_lam*S_gam_sa*(A_att_vib*pi/180)*leak(4));
logf('    拟合本身就是抗混叠/降噪前端。闭式 1/(π f_vT) 只在 f_v·T_win ≳ 4 量级准；\n');
logf('    f_v·T_win ≲ 2 时噪声已落进带内，按通道 Ⅰ 处理。\n');

logf('\n(c) 通道 Ⅳ（实施方式决定 Δt 项）：零阶保持\n');
logf('  Δt(ms)  f_c(Hz)      roll 6.283 °/s       垂直 3.14 m/s\n');
sr_set = [(eps_att_mob*pi/180)*S_gam_sa, eps_z_mob*S_z];   % 两个运动档的「率 × 敏感度」(m/s)
for dt_ms = dt_list
    logf('%7.1f %8.1f  ', dt_ms, 1/(2*dt_ms*1e-3));
    for idx_s = 1:2
        r_iv = k_lam*sr_set(idx_s)*(dt_ms*1e-3)/2;      % 零阶保持残余 C1 (rad)
        logf('%10.3f (%6.1f×R1) ', r_iv, r_iv/R1);
    end
    logf('\n');
end
logf('  → 零阶保持下残余 = (2π/λ)·S_q^eff·|q̇|·Δt/2（= ADR-0003 §2 的「T = Δt/2」读法，逐位同形）。\n');
logf('  → 本票的设计取**逐脉冲多项式施加**：拟合出的多项式在每个脉冲上求值，不是保持。\n');
logf('     该路的 Δt 只受两条硬约束：① 样本数 N = T_win/Δt ≥ q → Δt ≤ T_win/q = %.1f ms（q=4）；\n', ...
     T_win/4*1e3);
logf('     ② 抗混叠 f_c ≥ 2f_max。违反 ② 时高频运动折进带内、被当成低频趋势拟合 —— 那不是补偿，是混叠。\n');
logf('  → 通道 Ⅲ（带外真运动）：0.05°@100 Hz 残余 C1 = %.2f rad，6 个系数后 %.2f rad（≈ 没动）→ 只能自聚焦。\n', ...
     tier_c1(1,3), tier_c1(5,3));

%% 7. worked example（同一窗，分通道）
logf('\n--- §7 worked example（同一窗，分通道：惯导 → 系数 → 补偿 → 残余，与真值系数比）---\n');
dt_ex   = 2e-3;                                              % 上送间隔 (s)
n_ex    = round(T_win/dt_ex);                                % 上送间隔数
t_k     = linspace(-T_win/2, T_win/2, n_ex+1);               % 上送采样时刻 (s)，两端含
phi_ex  = 0;                                                 % 窗内取「正弦过零点在窗心」
logf('窗：T_win = %.2f ms；roll 峰 1°、垂直峰 0.5 m（@1 Hz）；上送 Δt = %.1f ms（f_c = %.0f Hz，N = %d）\n', ...
     T_win*1e3, dt_ex*1e3, 1/(2*dt_ex), numel(t_k));
logf('上送率须 ≥ 2×100 Hz 才看得见振动项：Δt = 10 ms 时 100 Hz 正好折到 DC、看着「被吸收」，那是混叠不是补偿。\n');
ch_name = {'roll 1°@1 Hz', '垂直 0.5 m@1 Hz'};
ch_nb   = [4 5];
ex_c1   = zeros(2, 4);                     % 通道 × 四种补偿口径 的残余 C1 (rad)
for idx_ch = 1:2
    is_att = (idx_ch == 1);
    if is_att
        q_f    = @(t) (A_att_mob*pi/180) * sin(2*pi*f_att_mob*t + phi_ex);
        to_ph  = @(q) phase_true(T_grid, q, 0*q);
        eps_ch = eps_att_gate*pi/180;       % 带内率误差 (rad/s)
        vib_f  = @(t) (A_att_vib*pi/180) * sin(2*pi*f_att_vib*t);
    else
        q_f    = @(t) A_pos_mob * sin(2*pi*f_pos_mob*t + phi_ex);
        to_ph  = @(q) phase_true(T_grid, 0*q, q);
        eps_ch = eps_z_gate;                          % 带内速度误差 (m/s)
        vib_f  = @(t) 1e-3 * sin(2*pi*f_att_vib*t);   % 垂直 1 mm@100 Hz
    end
    q_true = q_f(T_grid);
    p_true = to_ph(q_true);
    p_vib  = to_ph(q_true + vib_f(T_grid));
    q_ins  = interp1(t_k, q_f(t_k) + eps_ch*t_k, T_grid, 'linear');
    q_noi  = interp1(t_k, q_f(t_k) + eps_ch*t_k + vib_f(t_k), T_grid, 'linear');
    cand   = {q_true, q_ins, q_noi, q_true + vib_f(T_grid)};
    cand_p = {p_true, p_true, p_true, p_vib};
    logf('\n%s（%d 个系数）：无补偿 C1 = %.2f rad\n', ch_name{idx_ch}, ch_nb(idx_ch), met_c1(p_true));
    for idx_k = 1:4
        ck = fit_coeff(T_grid, CHI, T_win, to_ph(cand{idx_k}), ch_nb(idx_ch));
        rc = met_c1(cand_p{idx_k} - recon_phase(T_grid, CHI, T_win, ck, ch_nb(idx_ch)));
        ex_c1(idx_ch, idx_k) = rc;
        switch idx_k
            case 1,   lab = '真值系数（上限）';
            case 2,   lab = '惯导 带内 ε（偏置）';
            case 3,   lab = '惯导 + 带外测量噪声';
            otherwise, lab = '载机真振动（通道 Ⅲ）';
        end
        logf('   %-22s 残余 C1 = %9.4f rad = %6.2f×R1   c = [%s]\n', lab, rc, rc/R1, ...
             strtrim(sprintf('%.3f ', ck)));
    end
end
assert(ex_c1(1,1) < nc_att/10, '真值 4p 应压掉 roll 主项。');
assert(ex_c1(1,4) > 3*ex_c1(1,1), '真振动应使 roll 残余大幅回弹。');
assert(ex_c1(2,2) > ex_c1(2,1), '惯导带内 ε 应加大垂直残余。');
logf('\n  读法：\n');
logf('   1. 真值系数行 = 本票映射的上限（只剩基函数截断）：roll 压掉 %.0f×、垂直压掉 %.0f×。\n', ...
     nc_att/ex_c1(1,1), nc_pos/ex_c1(2,1));
logf('   2. 惯导带内 ε 直接加到残余上（roll 差 %.3f rad ≈ (2π/λ)S_γ^eff εT = %.3f rad）。\n', ...
     ex_c1(1,2)-ex_c1(1,1), k_lam*S_gam_sa*(eps_att_gate*pi/180)*T_win);
logf('   3. 带外测量噪声几乎不动系数 —— 拟合平均掉了；残余 C1 的 max 位置会挪，别拿残余微降当「噪声有利」。\n');
logf('   4. 同样的抖动若是真振动（通道 Ⅲ）：roll %.2f rad、垂直 %.2f rad —— 归 #35，本票到此为止。\n', ...
     ex_c1(1,4), ex_c1(2,4));
sp_res = zeros(1, 24);                     % 24 个窗相位下的垂直档残余 (rad)
for idx_p = 1:24
    ph = (idx_p-1)*(2*pi/24);
    q  = A_pos_mob * sin(2*pi*f_pos_mob*T_grid + ph);
    pq = phase_true(T_grid, 0*q, q);
    sp_res(idx_p) = met_c1(pq - recon_phase(T_grid, CHI, T_win, ...
                     fit_coeff(T_grid, CHI, T_win, pq, 5), 5));
end
logf('   5. 垂直档换窗相位：残余 %.4f ~ %.2f rad（%.0f×）→ 必须按最坏相位或实测相位判。\n', ...
     min(sp_res), max(sp_res), max(sp_res)/min(sp_res));

%% 8. 先验：缺一项会怎样
logf('\n--- §8 先验：缺一项会怎样（量级，不是形容词）---\n');
logf('四个先验的共同点：错的都是系数偏置，不是残余形状 —— 窗内相干不塌，塌的是指向/几何/跨窗一致性（#35）。\n');
d_lev  = 0.050;                            % 杆臂未标定误差 δℓ (m)
d_th   = (eps_att_mob*pi/180) * T_win;     % 窗内姿态变化 (rad)
p_lev  = k_lam * 2 * d_lev * d_th;         % 杆臂 → 位置等效 → 双程相位 (rad)
lev_allow = R1 / (k_lam * 2 * d_th);       % R1 允许的杆臂误差 (m)
logf('① 杆臂 ℓ：δℓ = %.0f mm、roll 6.283 °/s → Δθ = %.4e rad → 位置等效 δθ×δℓ = %.4f mm（一程）\n', ...
     d_lev*1e3, d_th, d_lev*d_th*1e3);
logf('   → 双程相位 %.4f rad = %.2f×R1，但它是 c_0/c_1 的偏置（平移，不是散焦）；R1 要求 δℓ ≤ %.2f mm。\n', ...
     p_lev, p_lev/R1, lev_allow*1e3);
logf('   机理：δℓ 不产生基函数上的新结构，是「姿态误差 → 位置等效」的偏置（量级 ω×δℓ）。\n');
assert(abs(lev_allow - 0.00954) < 1e-3, '杆臂允许值与手算不一致。');
dt_sync   = 1e-3;                                                 % 时间同步误差 (s)
sync_c2   = k_lam * S_gam_sa * (eps_att_mob*pi/180) * dt_sync;    % 进 c_2 的偏置 (rad)
sync_c0   = k_lam * S_z * eps_z_mob * dt_sync;                    % 进 c_0 的偏置 (rad)
sync_allow = R1 / (k_lam * S_gam_sa * (eps_att_mob*pi/180));      % 姿态项允许的 δt (s)
logf('② 时间同步 δt：%.1f ms × roll 6.283 °/s → Δγ = %.5f° → δc_2 = %.4f rad（跨航迹线性；指向偏 %.2f m）\n', ...
     dt_sync*1e3, eps_att_mob*dt_sync, sync_c2, R_0*(eps_att_mob*pi/180)*dt_sync);
logf('   %.1f ms × 垂直 3.14 m/s → δc_0 = %.4f rad（常数；距离偏 %.2f mm）\n', ...
     dt_sync*1e3, sync_c0, eps_z_mob*dt_sync*1e3);
logf('   δt 允许值（按 δc = π/16 反解）：姿态 ≤ %.2f ms、位置 ≤ %.1f µs（机动包络）。\n', ...
     sync_allow*1e3, R1/2/(k_lam*S_z*eps_z_mob)*1e6);
logf('   为什么上送率治不了它：提高 f_up 只压通道 Ⅳ（∝Δt）；δt 是与 Δt 无关的平移。\n');
assert(abs(sync_allow - 1.219e-3) < 5e-5, '时间同步允许值与手算不一致。');
frame_phi = k_lam * S_alp_sa * (eps_att_mob*pi/180) * T_win;     % yaw 折成相位 (rad)
eps_psi   = 0.1*pi/180;                                          % 航向估计误差 (rad)
head_phi  = k_lam * S_alp_sa * eps_psi;                          % 航向误差 → c_2 偏置 (rad)
logf('③ 坐标系（机体基准 vs 航向基准）：放松 = 用航向投影（yaw 折等效 roll 比值 %.3e，积分轴取航向）\n', ...
     S_alp_sa/S_gam_sa);
logf('   yaw 6.283 °/s 折成的相位 %.4f rad = %.3f×R1（可忽略）；ε_ψ = 0.1° → δc_2 = %.4f rad = %.3f×R1。\n', ...
     frame_phi, frame_phi/R1, head_phi, head_phi/R1);
logf('   → 用错坐标系不炸相位，但会把 yaw 记到 roll 名下、丢掉 24.7× 的放松收益；体基准下 yaw 也必须显式进 c_2/c_3。\n');
assert(abs(frame_phi - 0.0159) < 1e-3, 'yaw 折算相位应与 #38 §10 的 0.0159 rad 一致。');
mount_drift = 0.02*pi/180;                 % 一个架次内安装角漂移 (rad)
mount_phi   = k_lam * S_gam_sa * mount_drift;
logf('④ 安装角：恒定偏角落在 χ 上 → 进 c_2 的偏置、残余 0；一个架次漂 0.02° 折成 %.2f rad = %.1f×R1（若当成不可吸收）。\n', ...
     mount_phi, mount_phi/R1);
logf('   要让漂移率单独超 R1 需 ≥ %g °/s（≈ %.0f °/min，不可能）→ 标定一次，每架次不必重标。\n', ...
     eps_att_gate, eps_att_gate*60);
logf('   与杆臂不同类：杆臂错折成位置（c_0/c_1），安装角错折成姿态（c_2）。\n');

%% 9. 有效带宽（#35 要引的分界线）
logf('\n--- §9 有效带宽（#35 要引的分界线）---\n');
logf('三个频率，别混：\n');
logf('  f_c = 1/(2Δt)：上送序列的 Nyquist —— 票面点名要显式给出、#35 直接引的那条\n');
logf('  f_m = 1/T_win = %.3f Hz：3–4 个多项式基函数的结构上限（阶数决定）\n', 1/T_win);
logf('  f_eff：使残余 C1 = π/8（或 2π）的最大运动频率 —— 工程可用带宽，依赖幅度\n');
for dt_ms = [1 10 100]
    logf('    Δt = %5.1f ms → f_c = %7.1f Hz\n', dt_ms, 1/(2*dt_ms*1e-3));
end
f_scan = logspace(log10(0.02), log10(20), 50);   % 频率扫描 (Hz)
f_eff  = zeros(2, 2);                            % 行 = 档，列 = (π/8 门限, 2π 门限)
for idx_ch = 1:2
    is_att = (idx_ch == 1);
    if is_att
        amp = A_att_mob*pi/180;                  % 该档的运动幅值 (rad 或 m)
    else
        amp = A_pos_mob;
    end
    f1 = NaN; f2 = NaN;
    for f_v = f_scan
        worst = 0;
        for ph = phi_set
            q = amp * sin(2*pi*f_v*T_grid + ph);
            if is_att
                pq = phase_true(T_grid, q, 0*q);
            else
                pq = phase_true(T_grid, 0*q, q);
            end
            worst = max(worst, met_c1(pq - recon_phase(T_grid, CHI, T_win, ...
                          fit_coeff(T_grid, CHI, T_win, pq, 5), 5)));
        end
        if worst <= R1,    f1 = f_v; end
        if worst <= R2_lo, f2 = f_v; end
    end
    f_eff(idx_ch, :) = [f1 f2];
    logf('  %-10s（5 个系数、最坏窗相位）：f_eff(π/8) = %.3f Hz，f_eff(2π 粗图) = %.3f Hz\n', ...
         ch_name{idx_ch}, f1, f2);
end
assert(f_eff(1,2) > f_eff(1,1), 'f_eff 应随门限放宽而升高。');
logf('  → 分工线取 f_eff：f < f_eff 归惯导/系数（本票），f > f_eff 归自聚焦（#35）。\n');
logf('     f_c 只是上限：上送率再高也越不过 f_m 与 f_eff。\n');

%% 10. 图：映射与残差
x_pos = 0:2;                               % 算例横坐标
wid   = 0.16;                              % 柱宽
tier_col = [0.55 0.55 0.55; 0.85 0.25 0.16; 0.91 0.52 0.23; 0.20 0.60 0.30; 0.10 0.45 0.75];
figure('Position', [80 80 1400 580], 'Color', 'w');
subplot(1, 2, 1);
hold on;
h_bar = zeros(1, 5);
for idx_t = 1:5
    h_bar(idx_t) = bar(x_pos + (idx_t-3)*wid, tier_c1(idx_t, :), wid, ...
                       'FaceColor', tier_col(idx_t, :), 'EdgeColor', 'none');
end
set(gca, 'YScale', 'log');
plot([-0.6 2.8], [R1 R1], '--', 'Color', [0.20 0.60 0.30], 'LineWidth', 1.6);
plot([-0.6 2.8], [R2_lo R2_lo], ':', 'Color', [0.85 0.25 0.16], 'LineWidth', 1.6);
text(2.72, R1*1.3, 'R1 = π/8', 'Color', [0.20 0.60 0.30], 'FontSize', 9, 'HorizontalAlignment', 'right');
text(2.72, R2_lo*1.35, '2π（#18 粗图容差下界，旁证）', 'Color', [0.85 0.25 0.16], ...
     'FontSize', 9, 'HorizontalAlignment', 'right');
set(gca, 'XTick', x_pos, 'XTickLabel', case_name);
ylabel('残余双程相位 C1 (rad，对数)');
title('(a) 多少系数够：roll 要交叉项、垂直要 τ²、振动全都不管用');
grid on; ylim([1e-2 5e3]); xlim([-0.6 2.8]);
legend(h_bar, tier_name, 'Location', 'northeast', 'FontSize', 8.5, 'NumColumns', 2);

subplot(1, 2, 2);
hold on;
idx_show = [2 3 4];                        % 3p / 4p / 5p
h_show = gobjects(1, numel(idx_show));     % 只把这 3 条线收进图例（否则 π/8 参考线会以 data1 混进去）
for idx_s = 1:numel(idx_show)
    h_show(idx_s) = plot([1 2], [tier_c1(idx_show(idx_s), 1), tier_c2(idx_show(idx_s), 1)], 'o-', ...
         'LineWidth', 1.8, 'MarkerSize', 7, 'Color', tier_col(idx_show(idx_s), :), ...
         'DisplayName', sprintf('%s（C1/C2 = %.2f）', tier_name{idx_show(idx_s)}, ...
         tier_c1(idx_show(idx_s),1)/tier_c2(idx_show(idx_s),1)));
end
set(gca, 'YScale', 'log');
h_r1 = plot([0.9 2.1], [R1 R1], '--', 'Color', [0.20 0.60 0.30], 'LineWidth', 1.4, ...
            'DisplayName', '\pi/8（R1 图：粗图可忽略档）');
text(1.02, R1*1.2, 'π/8', 'Color', [0.20 0.60 0.30], 'FontSize', 9);
set(gca, 'XTick', [1 2], 'XTickLabel', {'C1 段内变化 (#38 口径)', 'C2 窗内去均值单边'});
ylabel('残余双程相位 (rad，对数)');
title('(b) 两个口径：τ 型恒差 2×、τ² 型差 1.5×（实测比值标在图例）');
grid on; xlim([0.9 2.1]);
legend([h_show, h_r1], 'Location', 'west', 'FontSize', 9);   % 显式传句柄：'center left' 不是合法 Location
print(gcf, fullfile(out_dir, 't39_映射与残差.png'), '-dpng', '-r150');
close(gcf);

%% 11. 图：精度 × 上送率
figure('Position', [80 80 1400 590], 'Color', 'w');
subplot(1, 2, 1);
hold on;
col_e = [0.20 0.60 0.30; 0.91 0.52 0.23; 0.85 0.25 0.16];
h_e = zeros(1, 3);
for idx_g = 1:3
    y_v = k_lam*S_gam_sa*(gate_att(idx_g)*pi/180)*T_win;
    h_e(idx_g) = plot([1 100], [y_v y_v], '-', 'Color', col_e(idx_g, :), 'LineWidth', 1.8);
end
h_iv = zeros(1, 2);
for idx_s = 1:2
    r_iv = k_lam * sr_set(idx_s) * (dt_list*1e-3) / 2;
    h_iv(idx_s) = loglog(dt_list, r_iv, '--o', 'Color', tier_col(idx_s+3, :), 'MarkerSize', 6);
end
set(gca, 'YScale', 'log', 'XScale', 'log');
plot([1 100], [R1 R1], ':', 'Color', [0.20 0.60 0.30], 'LineWidth', 1.4);
plot([1 100], [R2_lo R2_lo], ':', 'Color', [0.85 0.25 0.16], 'LineWidth', 1.4);
text(1.05, R1*1.35, 'R1 = π/8', 'Color', [0.20 0.60 0.30], 'FontSize', 9);
text(1.05, R2_lo*1.35, '2π', 'Color', [0.85 0.25 0.16], 'FontSize', 9);
xlabel('上送间隔 Δt (ms)');
ylabel('残余双程相位 C1 (rad)');
title({'(a) 两条独立通道：Ⅰ 水平（惯导精度，上送率治不了）', 'Ⅳ 斜线（实施方式的零阶保持，∝Δt）'});
grid on; ylim([5e-2 5e3]);
legend([h_e h_iv], {'Ⅰ：ε_γ̇ = 0.08 °/s（与 Δt 无关）', 'Ⅰ：ε_γ̇ = 0.5 °/s（与 Δt 无关）', ...
       'Ⅰ：ε_γ̇ = 6.283 °/s（与 Δt 无关）', 'Ⅳ：roll q̇ = 6.283 °/s（∝Δt/2）', ...
       'Ⅳ：垂直 q̇ = 3.14 m/s（∝Δt/2）'}, 'Location', 'northwest', 'FontSize', 7.8);

subplot(1, 2, 2);
hold on;
loglog(dt_list, 1./(2*dt_list*1e-3), 'o-', 'Color', [0.10 0.45 0.75], 'MarkerSize', 6);
plot([1 100], [1/T_win 1/T_win], '--', 'Color', [0.85 0.25 0.16], 'LineWidth', 1.6);
plot([1 100], [f_eff(1,2) f_eff(1,2)], ':', 'Color', [0.20 0.60 0.30], 'LineWidth', 1.5);
plot([1 100], [f_eff(2,2) f_eff(2,2)], '-.', 'Color', [0.55 0.30 0.70], 'LineWidth', 1.2);
set(gca, 'YScale', 'log', 'XScale', 'log');
xlabel('上送间隔 Δt (ms)');
ylabel('频率 (Hz)');
title('(b) 三个频率别混：上送提得再高也越不过 f_m / f_eff');
grid on; ylim([0.4 900]);
legend({'f_c = 1/(2Δt)（上送 Nyquist）', ...
        sprintf('f_m = 1/T_win = %.2f Hz（基函数结构上限）', 1/T_win), ...
        sprintf('f_eff 粗图(roll 1°) ≈ %.2f Hz', f_eff(1,2)), ...
        sprintf('f_eff 粗图(垂直 0.5 m) ≈ %.2f Hz', f_eff(2,2))}, ...
       'Location', 'southwest', 'FontSize', 8.2);
print(gcf, fullfile(out_dir, 't39_精度与上送率.png'), '-dpng', '-r150');
close(gcf);

%% 12. 结论
logf('\n=== 结论 ===\n');
logf('1. 映射 = 惯导的五个窗内统计量各投一块基函数：z̄→c_0、v_z→c_1、γ̄→c_2、γ̇→c_3、a_z→c_4。\n');
logf('2. 误差走四条通道：Ⅰ 带内低频 → 1:1 进系数（残余 (2π/λ)S_q^eff ε T_win，与上送率无关）；\n');
logf('   Ⅱ 带外测量噪声 → 被最小二乘平均（泄漏 ~A/(π f_vT)）；Ⅲ 带外真振动 → 全幅进残余，只能自聚焦；\n');
logf('   Ⅳ 零阶保持实施 → 残余 (2π/λ)S_q^eff q̇ Δt/2（这才是「上送率」那一轴；本票取逐脉冲多项式，故无此项）。\n');
logf('3. 补偿的收益是**把 π/8 判据从真实运动搬到惯导误差**：判据形式不变、对象变了 ——\n');
logf('   所以「惯导精度 = 免补偿门限档」正好 ⟺「补偿后残余 = π/8」，要更小就得比门限档更准。\n');
logf('4. 有效带宽：f_c = 1/(2Δt) 是上限；工程分界取 f_eff（残余 = π/8 或 2π 的频率），\n');
logf('   roll 1° 档 f_eff(2π) ≈ %.2f Hz、垂直 0.5 m 档 f_eff(2π) ≈ %.2f Hz。\n', f_eff(1,2), f_eff(2,2));
logf('结果已写入 %s\n', out_dir);
fclose(fid);

%% 局部函数：基函数、最小二乘、相位重建
function B = basis_mat(t, chi, T_win, n_b)
% 基函数列序 = {1, τ, χ, τχ, τ², τ²χ}；行 = (慢时刻, 阵元) 展开
n_t   = numel(t);                               % 慢时刻数
n_v   = numel(chi);                             % 阵元数
% 行序必须与 `phi(:)` 一致：MATLAB 列主序 ⇒ 同一阵元内 t 变化最快、χ 最慢。
% 反过来（t 慢、χ 快）会让 `B \ phi(:)` 拟合错位的行，并让 `recon_phase` 的 reshape 错位 ——
% 相位面本身没问题，是「行」与「量」没对齐；本文件 §3 的闭式 vs 最小二乘断言就是为抓它写的。
tau_v = kron(ones(n_v, 1), t(:) * 2 / T_win);   % τ 展开（t 最快）
chi_v = kron(chi(:), ones(n_t, 1));             % χ 展开（χ 最慢）
one_v = ones(n_t * n_v, 1);                     % 常数项
B = [one_v, tau_v, chi_v, tau_v .* chi_v, tau_v.^2, tau_v.^2 .* chi_v];
B = B(:, 1:n_b);
end

function c = fit_coeff(t, chi, T_win, phi, n_b)
% 窗内最小二乘：把相位面投到 n_b 个基函数上，返回该窗的实系数
c = basis_mat(t, chi, T_win, n_b) \ phi(:);
end

function p = recon_phase(t, chi, T_win, c, n_b)
% 由该窗系数重建相位面（用于算残余）
n_t = numel(t);
p   = reshape(basis_mat(t, chi, T_win, n_b) * c, n_t, []);
end
