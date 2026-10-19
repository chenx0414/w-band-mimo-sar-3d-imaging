%% ticket #15 第 2 条 · 三维耦合：方位维两叉与跨航迹、距离维联合后的可分离性
% 【一次性原型 · 非生产代码】wayfinder ticket #15 第 2 条；上游 docs/adr/0001 ~ 0007 不重开。
%
% 问题：方位维两叉（机上：加窗滑动求和 W + 抽取 Δ → 地面：细支路 BP）与跨航迹（576 个虚拟
%   相位中心阵列）、距离维（LFM 距离压缩）**联合**成像后，-3 dB 分辨率 / PSLR / 定位误差 /
%   图像熵 是否仍等于「三维各自 1D 指标」的可分离预测（= 三个 1D 指标之积）？
%   不成立处量化耦合项（随 x_t / y_t / W 的变化）。
%
% 方法：
%   §2 三维回波解析模型（双程 sinc^2 方向图 + 精确球面波相位，逐虚拟通道）+ 机上两叉链；
%   §3 三维各自 1D 指标（方位链单通道 / 跨航迹平面波阵列响应 / 距离 Dirichlet 核）；
%   §4 联合 2D（方位 × 跨航迹）精确球面波 BP vs 两个 1D PSF 之积 → 可分离性偏差；
%   §5 耦合项随 x_t / y_t / W 的变化 + 非可分离（交叉）相位 + ADR-0001 静态组合判据；
%   §6 距离维联合剖面 vs 1D 距离响应 + 斜距迁移耦合；
%   §7 三点小场景联合成像：定位误差 + 图像熵（ADR-0005 §6 核心四项之二）。
%
% 坐标（AMCS）：x 跨航迹/阵列、y 方位/沿航迹、z 距离/斜距（向下为正）。
% 规模裁剪：处理孔径取方案口径 12 m（L_sar，同 v4 / v5）；联合面 = 方位 × 跨航迹，
%   距离维取目标点剖面（不在三维栅格上做全 BP 立方体）。
% 运行：D:/MATLAB/bin/matlab -sd "<项目根>" -batch "addpath('src'); proto_t15b_3d_coupling"

clear; clc; close all;
rng(20261105, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
t_script = tic;                                                    % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir); script_dir = pwd; end
out_dir = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
if ~isfolder(out_dir); mkdir(out_dir); end
fid_log = fopen(fullfile(out_dir, 't15b_运行日志.txt'), 'w', 'n', 'UTF-8');

%% 1. 参数与三维 AMCS 系统模型
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
B_r      = 150e6;                          % LFM 调频带宽 (Hz) -> rho_z = c_0/(2B_r) = 0.9993 m
T_p      = 5e-6;                           % 发射脉宽 (s)
f_s      = 200e6;                          % 去斜拍频采样率 (Hz)
N_b      = round(f_s*T_p) + 1;             % 拍频维采样点数
w_t      = hann_win(N_b);                  % 拍频维 Hann 窗（距离压缩口径，同 v4）
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿航迹速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                   % 方位快照率 (Hz) = 2750 Hz
lambda_c = c_0/f_c;                        % 中心波长 (m) = 3.2029 mm
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad) = 6.056°
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径方位尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m) = 528.97 m
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留方位采样点数（奇数）
L_sar    = 12.0;                           % 处理孔径（方案口径，同 v4 / v5）(m)
N_s      = 2*round(L_sar/2/dy_snap) + 1;   % 处理孔径内方位样点数（奇数）= 769
R_ref    = H_p;                            % 去斜参考斜距 (m)
rho_z    = c_0/(2*B_r);                    % 距离向名义分辨率 (m)
SNR_dB   = 30;                             % 归一化回波信噪比 (dB)
phi_R1   = pi/8;                           % R1 双程相位门限 (rad)，本票只作对照不判定

z_t   = H_p - 3.0;                         % 基准目标距离向坐标 (m)
x_t   = -5.0;                              % 基准目标跨航迹位置（离轴）(m)
y_t   = 2.5;                               % 基准目标方位位置（离轴）(m)
R_0   = sqrt(x_t^2 + z_t^2);               % 基准目标零多普勒斜距 (m) = 4997.012 m
L_e   = sqrt(R_0*lambda_c);                % 非聚焦有效孔径 (m)，ADR-0001

% 收发阵列（跨航迹 x，沿用 v4）：576 个虚拟相位中心
d_rx = 0.060;                              % 接收阵元间距 (m)
x_rx = (0:23).'*d_rx;                      % 接收阵元跨航迹位置 (m)，24x1
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060  1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435  1.455  1.470  1.485  1.500].';
x_v  = (x_tx + x_rx.')/2; x_v = x_v(:);    % 虚拟相位中心跨航迹位置 (m)，576x1
L_v  = max(x_v) - min(x_v);                % 虚拟孔径长度 (m)
D_vpc = 1.5;                               % 收发阵元间距上界 |x_t - x_r| (m)，ADR-0001
w_x  = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));   % 跨航迹 Hann 加权

% 三点小场景（幅度 1.0 / 0.8 / 0.6）：[x 跨航迹, y 方位, z 距离, 幅度]
tgt_s = [x_t,  y_t,  z_t, 1.0
         x_t, -y_t,  z_t, 0.8
         10.0, y_t,  z_t, 0.6];

% 处理孔径内平台方位位置（孔径中心对准基准目标零多普勒）
y_ap = y_t + ((0:N_s-1).' - (N_s-1)/2)*dy_snap;    % N_s x1 (m)

% 细支路方位 -3 dB 预测：窗限 0.3635W 与「处理孔径 + 均匀照明的 -3 dB 底」取大
rho_ap_floor = 0.886*lambda_c*R_0/(2*L_sar);       % 孔径底（-3 dB）(m)

% ---- 自洽性断言（先写期望，再实现）----
assert(mod(N_s, 2) == 1, '处理孔径内方位样点数应为奇数。');
assert(numel(x_v) == 576 && numel(unique(round(x_v, 9))) == 576, '虚拟相位中心应为 576 个互异位置。');
assert(abs(L_v - 1.4975) < 5e-3, '虚拟孔径长度应为 1.4975 m。');
assert(abs(rho_z - 0.9993) < 1e-3, '距离向名义分辨率应为 0.9993 m。');
assert(abs(R_0 - 4997.0) < 1.0 && L_illum > 500 && L_illum < 540, '基准几何与驻留长度不符。');
assert(abs(L_e - 4.001) < 0.01, '非聚焦有效孔径应约为 4.001 m。');
assert(rho_ap_floor > 0.55 && rho_ap_floor < 0.65, '12 m 处理孔径的方位 -3 dB 底应约为 0.591 m。');

logf(fid_log, '=== ticket #15 第 2 条 · 三维耦合：联合成像 vs 可分离预测 ===\n');
logf(fid_log, ['lambda_c = %.4f mm | R_0 = %.3f m | L_e = %.3f m | 驻留 %.2f m / %d 快照\n' ...
    '处理孔径 %.1f m / %d 点（方位 -3 dB 底 %.4f m）| rho_z = %.4f m | 虚拟孔径 %.3f m（576 VPC）| SNR %d dB\n'], ...
    lambda_c*1e3, R_0, L_e, L_illum, N_illum, L_sar, N_s, rho_ap_floor, rho_z, L_v, SNR_dB);

% 绘图：AMCS 三维系统模型（目标横向偏移放大显示；非等比示意）
K_zoom = 60;                               % 目标横向偏移放大倍数
p_tgt  = [tgt_s(:,1)*K_zoom, tgt_s(:,2)*K_zoom, tgt_s(:,3)];   % 目标显示位置 [x,y,z] (m)
L_ico  = 0.020 * H_p;                      % 飞机图标长度尺度 (m)
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;        % 机头由 +x 旋到 +y（航向）
figure('Name', 'AMCS 三维系统模型（三维耦合）', 'Color', 'w', 'Position', [80,80,1180,780]);
hold on;
patch([-60, 60, 60, -60], [-L_illum/2, -L_illum/2, L_illum/2, L_illum/2], H_p*[1,1,1,1], ...
    [0.85,0.91,0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
h_path = plot3(zeros(2,1), [-L_illum/2; L_illum/2], [0; 0], '-', ...
    'Color', [0.10,0.35,0.70], 'LineWidth', 1.8);
quiver3(0, L_illum/5, 0, 0, L_illum/9, 0, 0, 'Color', [0.10,0.35,0.70], ...
    'LineWidth', 2, 'MaxHeadSize', 0.8, 'HandleVisibility', 'off');
h_jet = patch('Vertices', V_jet, 'Faces', F_jet, 'FaceColor', [0.20,0.35,0.50], ...
    'EdgeColor', [0.10,0.15,0.20]);
h_arr = plot3(x_v*K_zoom, zeros(576,1), zeros(576,1), '.', 'Color', [0.55,0.20,0.65], ...
    'MarkerSize', 4);
h_tgt = plot3(p_tgt(:,1), p_tgt(:,2), p_tgt(:,3), 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.90,0.25,0.15], 'MarkerEdgeColor', 'k');
h_los = plot3([0, p_tgt(1,1)], [0, p_tgt(1,2)], [0, p_tgt(1,3)], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.6);
h_aux = plot3([0,0,0], [0,0,-L_illum/6], [0,H_p,H_p], '--', ...
    'Color', [0.35,0.35,0.35], 'LineWidth', 1.2);
plot3(0, 0, 0, '^', 'MarkerSize', 10, 'MarkerFaceColor', [0.20,0.35,0.50], ...
    'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
text(0, -L_illum/2+40, 500, '飞机（图标放大）');
text(0, L_illum/4, 700, '航向 v_a');
text(p_tgt(1,1)+15, p_tgt(1,2), p_tgt(1,3), '目标 x = -5 m（横向偏移放大 60 倍）');
text(0, L_illum/8, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
text(p_tgt(1,1)/2, p_tgt(1,2)/2, H_p/2-400, sprintf('R_0 = %.2f km', R_0/1e3));
xlabel('x：跨航迹 / MIMO 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向 / 斜距（向下为正）(m)');
title('AMCS 三维系统模型：方位两叉 × 跨航迹 576 VPC 阵列 × 距离 LFM（联合成像）');
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_arr], ...
    {'飞机', '航线', '目标（3 点小场景）', '斜距视线', '高度/地距辅助线', 'VPC 阵列方向 x'}, ...
    'Location', 'northeastoutside');
axis equal; view(35, 44); set(gca, 'ZDir', 'reverse'); grid on; box on;
exportgraphics(gcf, fullfile(out_dir, 't15b_系统模型.png'));

%% 2. 三维回波数据（解析）+ 机上两叉方位链
% 回波（阵列中心-方位平面上的距离压缩复幅度，逐虚拟通道）：
%   S(n,v) = sum_p A_p * env(n,v;p) * exp(-1i*2*k_c*(r(n,v;p) - R_ref))
%   r(n,v;p) = sqrt((x_v(v) - x_p)^2 + (y_ap(n) - y_p)^2 + z_p^2)，
%   env = 双程 sinc^2 方位方向图（sin(theta) = (y_ap - y_p)/r）
% 两叉链（机上）：逐通道对 y 加窗滑动求和（Hann，窗长 W）→ 按 Δ 抽取 → 存下 C（复数）
S = echo_2d(tgt_s, y_ap, x_v, D_az, lambda_c, k_c, R_ref);
S = S + 10^(-SNR_dB/20)*(randn(size(S)) + 1i*randn(size(S)))/sqrt(2);   % 复高斯噪声
assert(all(isfinite(S(:))), '回波数据应有限。');
logf(fid_log, '\n[回波] 数据规模 %d（方位）× %d（VPC），处理孔径 %.2f m\n', ...
    size(S,1), size(S,2), y_ap(end)-y_ap(1));

%% 3. 三维各自 1D 指标（可分离预测的分量）
W_ref = 1.0;                               % 参照窗长（v5 的设计点之一）(m)
D_ref = W_ref/4;                           % 抽取步长（抗混叠推荐 Δ = W/4）(m)
S_1t  = echo_2d(tgt_s(1,:), y_ap, x_v, D_az, lambda_c, k_c, R_ref);    % 单目标（基准）回波
S_1t  = S_1t + 10^(-SNR_dB/20)*(randn(size(S_1t)) + 1i*randn(size(S_1t)))/sqrt(2);

% (a) 方位维 1D：阵列中心通道上的两叉链 + 一维 BP（跨航迹固定在目标 x_t）
[~, i_ch] = min(abs(x_v - mean(x_v)));                % 阵列中心通道索引
x_ch = x_v(i_ch);                                     % 单通道跨航迹位置 (m)
S_1d = S_1t(:, i_ch);                                 % 单通道方位回波（N_s x1）
y_gf = y_t + (-3.5:0.01:3.5).';                       % 方位细网格 (m)，0.01 m
x_gf = (-22:0.02:22).';                               % 跨航迹细网格 (m)，0.02 m
[C1, kk1] = chain_1d(S_1d, W_ref, D_ref, dy_snap);    % 加窗滑动求和 + 抽取
p_az1 = bp_az1(C1, y_ap(kk1), y_gf, x_ch, x_t, z_t, R_ref, k_c);        % 1D 方位 PSF
[w_az1, pslr_az1] = psf_metrics(y_gf, p_az1);

% (b) 跨航迹维 1D：平面波（Fraunhofer）阵列响应 A_x（Hann 加权，口径同 v4 / v5）
A_x1 = ax_psf(x_gf, x_v, w_x, x_t/R_0, R_0, k_c);     % 1D 跨航迹 PSF
[w_x1, pslr_x1] = psf_metrics(x_gf, A_x1);

% (c) 距离维 1D：去斜距离压缩解析响应（Hann 窗，口径同 v4）
d_gf = (-3:0.01:3).';                                 % 距离失配网格 (m)
psi1 = range_psi(d_gf, N_b, B_r, c_0, w_t);
[w_z1, pslr_z1] = psf_metrics(d_gf, psi1);

logf(fid_log, '\n=== §3 三维各自 1D 指标（可分离预测的分量，W = %.2f m，Δ = %.3f m）===\n', ...
    W_ref, D_ref);
logf(fid_log, '  方位维（两叉单通道）      -3 dB %.4f m（窗限 0.3635W = %.4f m / 孔径底 %.4f m / 预测 %.4f m），PSLR %.1f dB\n', ...
    w_az1, 0.3635*W_ref, rho_ap_floor, max(0.3635*W_ref, rho_ap_floor), pslr_az1);
logf(fid_log, '  跨航迹维（576 VPC 平面波）-3 dB %.4f m（v5 实测 7.681 m / v4 7.333 m），PSLR %.1f dB\n', ...
    w_x1, pslr_x1);
logf(fid_log, '  距离维（Dirichlet 核+Hann）-3 dB %.4f m（名义 c_0/(2B_r) = %.4f m），PSLR %.1f dB\n', ...
    w_z1, rho_z, pslr_z1);
assert(w_x1 > 7.0 && w_x1 < 8.0, '跨航迹 1D 应落在 v5（7.681 m）/ v4（7.333 m）读数附近。');
assert(abs(w_z1 - 1.437) < 0.10, 'Hann 加窗距离 -3 dB 应约为 1.438 rho_z。');
assert(abs(w_az1 - max(0.3635*W_ref, rho_ap_floor))/max(0.3635*W_ref, rho_ap_floor) < 0.20, ...
    '方位 1D 应落在 max(0.3635W, 孔径底) 的 20% 内。');

%% 4. 联合 2D（方位 × 跨航迹）成像 vs 可分离预测
% 联合成像用**精确球面波**相位（不做加法可分离近似）；跨航迹 Hann 加权与 1D 口径一致。
W_scan = [0.5 1 2 4];                                 % 窗长扫描（同 v5）(m)
w_v5   = [0.1747 0.3492 0.6983 1.4001];                % v5 实跑细图 -3 dB（整段 529 m 驻留）(m)
nW     = numel(W_scan);
[w_az_j, w_x_j, pslr_az_j, pslr_x_j] = deal(nan(1,nW));
[dev_db, ent_j, ent_p, w_az_1dk]     = deal(nan(1,nW));
x_2d = (-20:0.5:20).';                                % 联合面跨航迹网格 (m)，0.5 m
y_2d = y_t + (-1.2:0.06:1.2).';                       % 联合面方位网格 (m)，0.06 m
logf(fid_log, '\n=== §4 联合 2D（方位 × 跨航迹）vs 可分离预测（两个 1D 之积）===\n');
logf(fid_log, '%-6s %-10s %-10s %-11s %-11s %-9s %-9s %-12s %-13s %-10s\n', ...
    'W(m)', '方位1D', '方位联合', '跨航迹1D', '跨航迹联合', 'PSLR_y', 'PSLR_x', '二维偏差dB', '熵(联合/预测)', 'v5 细图');
for kw = 1:nW
    W_k = W_scan(kw); D_k = W_k/4;
    [C, kk] = chain_1d(S_1t, W_k, D_k, dy_snap);       % 逐通道加窗滑动求和 + 抽取
    y_c = y_ap(kk);                                    % 抽取后方位位置 (m)
    Cw  = C .* w_x(:).';                               % 跨航迹 Hann 加权（口径同 1D）

    % (1) 联合像的两条细剖面：跨航迹在 y_q = y_t，方位在 x_q = x_t
    p_xj = bp_x_profile(y_t, x_gf, Cw, y_c, x_v, z_t, R_ref, k_c);
    p_yj = bp_az_profile(x_t, y_gf, Cw, y_c, x_v, z_t, R_ref, k_c);
    [w_x_j(kw), pslr_x_j(kw)]   = psf_metrics(x_gf, p_xj);
    [w_az_j(kw), pslr_az_j(kw)] = psf_metrics(y_gf, p_yj);

    % (2) 1D 对照（同一 W；方位用单通道链，跨航迹用平面波 A_x）
    [C1k, kk1k] = chain_1d(S_1d, W_k, D_k, dy_snap);
    w_az_1dk(kw) = psf_width(y_gf, bp_az1(C1k, y_ap(kk1k), y_gf, x_ch, x_t, z_t, R_ref, k_c));

    % (3) 联合 2D 面（精确球面波）与可分离预测面（两个 1D 之积）
    I_j  = bp_joint2d(x_2d, y_2d, Cw, y_c, x_v, z_t, R_ref, k_c);
    A_xp = ax_psf(x_2d, x_v, w_x, x_t/R_0, R_0, k_c);  % 跨航迹 1D（平面波）
    P_azp = bp_az1(C1k, y_ap(kk1k), y_2d, x_ch, x_t, z_t, R_ref, k_c);   % 方位 1D
    I_p  = (A_xp./max(abs(A_xp))) * (P_azp./max(abs(P_azp))).';          % 外积
    dj = db_norm(I_j); dp = db_norm(I_p);
    msk = dj > -25;                                    % 只在 -25 dB 以上比较（深零陷无意义）
    dev_db(kw) = max(abs(dj(msk) - dp(msk)));
    ent_j(kw)  = img_entropy(I_j); ent_p(kw) = img_entropy(I_p);
    if kw == 2                                          % 细网格联合面与 W=1 数据留作图 1 / §7
        x_2f = (-20:0.25:20).'; y_2f = y_t + (-1.2:0.04:1.2).';
        I_f  = bp_joint2d(x_2f, y_2f, Cw, y_c, x_v, z_t, R_ref, k_c);
        C_f  = Cw; y_cf = y_c; C1r = C1k; y_c1r = y_ap(kk1k);
    end

    logf(fid_log, '%-6.2f %-10.4f %-10.4f %-11.4f %-11.4f %-9.1f %-9.1f %-12.3f %.4f/%.4f %-10.4f\n', ...
        W_k, w_az_1dk(kw), w_az_j(kw), w_x1, w_x_j(kw), pslr_az_j(kw), pslr_x_j(kw), ...
        dev_db(kw), ent_j(kw), ent_p(kw), w_v5(kw));
end
logf(fid_log, ['  注：方位 1D 随 W 变（窗限 0.3635W 与 12 m 孔径底取大），跨航迹 1D 与 W 无关（阵列决定）；\n' ...
    '      「二维偏差」= 联合 2D 面与两个 1D 之积在 -25 dB 以上区域的最大 dB 差；\n' ...
    '      「v5 细图」= v5 实跑（整段 529 m 驻留）：W ≥ 4 m 时与本票一致（1.40 vs 1.35 m），\n' ...
    '      W ≤ 2 m 时本票被 12 m 处理孔径限住（等效孔径 2*lambda*R/W = %.1f ~ %.1f m 超孔径）。\n'], ...
    2*lambda_c*R_0/2, 2*lambda_c*R_0/0.5);
assert(all(abs(w_az_j - w_az_1dk)./w_az_1dk < 0.10), '联合方位宽度应与 1D 单通道一致。');
assert(max(dev_db) < 1.0, '联合 2D 面与可分离预测的偏差应 < 1 dB。');

%% 5. 耦合项：随 x_t / y_t / W 的变化 + 非可分离（交叉）相位 + 静态组合判据
% 解析：把两维相位写成 Φ(v,n) = 2*k_c*(r - R_ref)，取「加法可分离模型」
%   Φ_ap(v,n) = Φ(v,n0) + Φ(v0,n) - Φ(v0,n0)，则不可分残差 Φ_ns = Φ - Φ_ap。
%   四阶展开给 Φ_ns ≈ -k_c*u^2*w^2/(2R^3)（u 跨航迹偏移、w 方位偏移）。
x_sw = [0.0; -5.0; -15.0; -30.0];                      % 跨航迹偏移扫描 (m)
y_sw = [0.0; 2.5; 10.0];                               % 方位偏移扫描 (m)
x_rel = (-20:0.1:20).';                                % 跨航迹相对目标的网格 (m)
y_rel = (-2.0:0.03:2.0).';                             % 方位相对目标的网格 (m)
logf(fid_log, ['\n=== §5 耦合项：随 x_t / y_t / W 的变化（单点目标；跨航迹列 = 联合 / 1D，' ...
    '方位列 = 联合 / 1D）===\n']);
logf(fid_log, '%-14s %-8s %-14s %-14s %-9s %-14s %-14s %-11s\n', ...
    '扫描量', '取值(m)', '跨航迹联合(m)', '跨航迹1D(m)', '相对差', '方位联合(m)', '方位1D(m)', 'max|Phi_ns|');
phi_ns_max = 0;
for ix = 1:numel(x_sw)                                  % 扫跨航迹偏移
    xp = x_sw(ix);
    Sx = echo_2d([xp, y_t, z_t, 1], y_ap, x_v, D_az, lambda_c, k_c, R_ref);
    [Cx, kkx] = chain_1d(Sx, W_ref, D_ref, dy_snap); ycx = y_ap(kkx);
    Rx = sqrt(xp^2 + z_t^2);
    wx1d = psf_width(xp + x_rel, ax_psf(xp + x_rel, x_v, w_x, xp/Rx, Rx, k_c));
    wxj  = psf_width(xp + x_rel, bp_x_profile(y_t, xp + x_rel, Cx.*w_x(:).', ycx, x_v, z_t, R_ref, k_c));
    [Cx1, kkx1] = chain_1d(Sx(:, i_ch), W_ref, D_ref, dy_snap);
    waz1 = psf_width(y_gf, bp_az1(Cx1, y_ap(kkx1), y_gf, x_ch, xp, z_t, R_ref, k_c));
    wazj = psf_width(y_t + y_rel, bp_az_profile(xp, y_t + y_rel, Cx.*w_x(:).', ycx, x_v, z_t, R_ref, k_c));
    dphi = coupled_phase_2d(x_v, ycx, xp, y_t, z_t, R_ref, k_c);
    phi_ns_max = max(phi_ns_max, dphi);
    logf(fid_log, '%-14s %-8.1f %-14.4f %-14.4f %-9.3f %-14.4f %-14.4f %-11.2e\n', ...
        'x_t', xp, wxj, wx1d, abs(wxj-wx1d)/wx1d, wazj, waz1, dphi);
end
for iy = 1:numel(y_sw)                                  % 扫方位偏移（孔径随目标重定心）
    yp = y_sw(iy);
    y_apy = yp + ((0:N_s-1).' - (N_s-1)/2)*dy_snap;
    Sy = echo_2d([x_t, yp, z_t, 1], y_apy, x_v, D_az, lambda_c, k_c, R_ref);
    [Cy, kky] = chain_1d(Sy, W_ref, D_ref, dy_snap); ycy = y_apy(kky);
    [Cy1, kky1] = chain_1d(Sy(:, i_ch), W_ref, D_ref, dy_snap);
    waz1 = psf_width(yp + y_rel, bp_az1(Cy1, y_apy(kky1), yp + y_rel, x_ch, x_t, z_t, R_ref, k_c));
    wazj = psf_width(yp + y_rel, bp_az_profile(x_t, yp + y_rel, Cy.*w_x(:).', ycy, x_v, z_t, R_ref, k_c));
    wxj  = psf_width(x_t + x_rel, bp_x_profile(yp, x_t + x_rel, Cy.*w_x(:).', ycy, x_v, z_t, R_ref, k_c));
    dphi = coupled_phase_2d(x_v, ycy, x_t, yp, z_t, R_ref, k_c);
    phi_ns_max = max(phi_ns_max, dphi);
    logf(fid_log, '%-14s %-8.1f %-14.4f %-14.4f %-9.3f %-14.4f %-14.4f %-11.2e\n', ...
        'y_t', yp, wxj, w_x1, abs(wxj-w_x1)/w_x1, wazj, waz1, dphi);
end
for iw = 1:nW                                           % 扫窗长 W
    Wk = W_scan(iw);
    [Cw_, kkw] = chain_1d(S_1t, Wk, Wk/4, dy_snap); ycw = y_ap(kkw);
    [Cw1, kkw1] = chain_1d(S_1d, Wk, Wk/4, dy_snap);
    waz1 = psf_width(y_gf, bp_az1(Cw1, y_ap(kkw1), y_gf, x_ch, x_t, z_t, R_ref, k_c));
    wazj = psf_width(y_t + y_rel, bp_az_profile(x_t, y_t + y_rel, Cw_.*w_x(:).', ycw, x_v, z_t, R_ref, k_c));
    wxj  = psf_width(x_t + x_rel, bp_x_profile(y_t, x_t + x_rel, Cw_.*w_x(:).', ycw, x_v, z_t, R_ref, k_c));
    logf(fid_log, '%-14s %-8.2f %-14.4f %-14.4f %-9.3f %-14.4f %-14.4f %-11s\n', ...
        'W', Wk, wxj, w_x1, abs(wxj-w_x1)/w_x1, wazj, waz1, '-');
end
logf(fid_log, '  非可分离相位 max|Phi_ns| = %.3e rad（R1 π/8 = %.4f rad，比值 %.2e）\n', ...
    phi_ns_max, phi_R1, phi_ns_max/phi_R1);
% 解析对照：非可分离残差的主项 = 「方位曲率 1/R 随跨航迹偏移变化」
%   f(a+u,w) - f(a+u,0) - f(a,w) + f(a,0) ≈ -(w^2/2)*u*a/R_a^3（R_a = sqrt(a^2+z^2)）
%   故 max|Phi_ns| ≈ k_c*w^2*u*a/R_a^3，随目标横向距离 a = |x_v0 - x_t| 线性增长。
a_ns = abs(x_v(1) - x_sw(end));                        % 最坏扫描下的横向参考距离 (m)
R_ns = sqrt(a_ns^2 + z_t^2);                           % 参考斜距 (m)
phi_ns_ap = k_c*(L_sar/2)^2*L_v*a_ns/R_ns^3;           % 解析预测 (rad)
logf(fid_log, ['  解析对照：Phi_ns ≈ k_c*w^2*u*a/R_a^3（a = |x_v0 - x_t| 线性律）：a = %.2f m、' ...
    'u = %.3f m、w = %.2f m 时 %.3e rad（数值 %.3e rad）\n'], ...
    a_ns, L_v, L_sar/2, phi_ns_ap, phi_ns_max);
% ADR-0001 静态组合判据：方位窗（D_ap = W）与跨航迹 VPC 基线（D_vpc）共享同一相位预算
W_max = sqrt(R_0*lambda_c - D_vpc^2);                  % 组合判据允许的最大方位窗长 (m)
phi_ratio_Le = (pi*(L_e^2 + D_vpc^2)/(2*R_0*lambda_c))/(pi/2);
logf(fid_log, ['  ADR-0001 静态组合判据 D_ap^2 + D_vpc^2 <= R*lambda：D_vpc = %.2f m 时 ' ...
    'W_max = %.3f m（纯菲涅尔 L_e = %.3f m，收窄 %.1f%%）\n'], ...
    D_vpc, W_max, L_e, 100*(1 - W_max/L_e));
logf(fid_log, '  取 W = L_e = %.2f m 时 Phi_total = %.3f ×(π/2)（口径见 §8）\n', L_e, phi_ratio_Le);
assert(phi_ns_max < phi_R1/100, '非可分离相位应远小于 R1 门限。');

%% 6. 距离维：联合距离剖面 vs 1D 距离响应 + 斜距迁移耦合
dr_t = sqrt((x_v(:).' - x_t).^2 + (y_ap(:) - y_t).^2 + z_t^2) - R_ref;   % 目标双程路差 (m)，N_s x 576
dRCM_ap = max(dr_t(:)) - min(dr_t(:));                 % 处理孔径内 + 阵列上的斜距迁移 (m)
[C6, kk6] = chain_1d(S_1t, W_ref, D_ref, dy_snap);
C6w = C6 .* w_x(:).';
z_6 = z_t + (-3:0.05:3).';                             % 距离剖面网格 (m)，0.05 m
p_zj = bp_range_profile(z_6, C6w, y_ap(kk6), x_v, x_t, y_t, R_ref, k_c, ...
    dr_t(kk6,:), N_b, B_r, c_0, w_t);
[w_zj, pslr_zj] = psf_metrics(z_6 - z_t, p_zj);
logf(fid_log, '\n=== §6 距离维（联合剖面 vs 1D 距离响应）===\n');
logf(fid_log, '  斜距迁移（处理孔径 %.1f m + 阵列 %.3f m）共 %.4f m = %.2f%% 个距离门（1.0 m）\n', ...
    L_sar, L_v, dRCM_ap, 100*dRCM_ap/rho_z);
logf(fid_log, '  1D 距离响应 -3 dB %.4f m（PSLR %.1f dB）| 联合距离剖面 -3 dB %.4f m（PSLR %.1f dB）\n', ...
    w_z1, pslr_z1, w_zj, pslr_zj);
assert(abs(w_zj - w_z1)/w_z1 < 0.05, '联合距离剖面应与 1D 距离响应一致（可分离）。');
assert(dRCM_ap < 0.02*rho_z, '处理孔径内斜距迁移应远小于一个距离门。');

%% 7. 三点小场景联合成像：定位误差 + 图像熵（核心四项之二）
x_7 = (-22:0.5:22).';                                  % 场景跨航迹网格 (m)，0.5 m
y_7 = (-6:0.08:6).';                                   % 场景方位网格 (m)，0.08 m
[C7, kk7] = chain_1d(S, W_ref, D_ref, dy_snap);        % 三点场景的两叉链（同一 W）
I_7 = bp_joint2d(x_7, y_7, C7.*w_x(:).', y_ap(kk7), x_v, z_t, R_ref, k_c);
ent_7 = img_entropy(I_7);
loc_err = nan(3,2);
for p = 1:3
    xw = abs(x_7 - tgt_s(p,1)) <= 6;  yw = abs(y_7 - tgt_s(p,2)) <= 1.0;
    sub = abs(I_7(xw, yw)); [~, li] = max(sub(:));
    [ix7, iy7] = ind2sub([sum(xw) sum(yw)], li);
    xs = x_7(xw); ys = y_7(yw);
    mxc = abs(sub(:, iy7)); myc = abs(sub(ix7, :)).';
    cx = sum(xs.*mxc)/sum(mxc); cy = sum(ys.*myc)/sum(myc);    % 幅度质心（亚栅格定位）
    loc_err(p,:) = [abs(cx - tgt_s(p,1)), abs(cy - tgt_s(p,2))];
end
[~, iz_pk] = max(abs(p_zj));
logf(fid_log, '\n=== §7 三点小场景（W = %.2f m，Δ = %.3f m，%d×%d 栅格）===\n', ...
    W_ref, D_ref, numel(x_7), numel(y_7));
logf(fid_log, '  定位误差：目标 1（x −5 / y 2.5）[%.3f, %.3f] m；目标 2（x −5 / y −2.5）[%.3f, %.3f] m；\n', ...
    loc_err(1,1), loc_err(1,2), loc_err(2,1), loc_err(2,2));
logf(fid_log, '            目标 3（x 10 / y 2.5）[%.3f, %.3f] m；距离向峰值偏移 %.3f m\n', ...
    loc_err(3,1), loc_err(3,2), abs(z_6(iz_pk) - z_t));
logf(fid_log, '  图像熵：联合三点场景像 %.4f（W=1 单点联合面 %.4f / 可分离预测面 %.4f）；二维偏差 %.3f dB\n', ...
    ent_7, ent_j(2), ent_p(2), dev_db(2));
assert(max(loc_err(:)) < 0.5, '亚栅格定位误差应在 0.5 m 内。');

%% 8. 判定与结论
logf(fid_log, '\n=== §8 判定 ===\n');
logf(fid_log, ['  判定：可分离性【成立】——R_0 = %.0f m、虚拟孔径 %.3f m、处理孔径 %.1f m 下，\n' ...
    '    联合 2D（方位 × 跨航迹）像 = 两个 1D PSF 之积：-25 dB 以上最大偏差 %.2f dB（W=1）；\n' ...
    '    方位宽度差 ≤ %.1f%%，跨航迹宽度差 ≤ %.1f%%，距离维联合剖面与 1D 差 %.1f%%。\n' ...
    '    非可分离交叉相位 max|Phi_ns| = %.1e rad，比 R1（π/8）小 %.0e 倍。\n' ...
    '    三条 1D 指标：方位 %.4f m、跨航迹 %.4f m（v5 7.681 / v4 7.333）、距离 %.4f m。\n'], ...
    R_0, L_v, L_sar, dev_db(2), ...
    100*max(abs(w_az_j - w_az_1dk)./w_az_1dk), 100*max(abs(w_x_j - w_x1)/w_x1), ...
    100*abs(w_zj - w_z1)/w_z1, phi_ns_max, phi_R1/phi_ns_max, w_az_j(2), w_x1, w_z1);
logf(fid_log, ['  与 v5 对齐：方位 ρ_细 = 0.3635 W 只在处理孔径覆盖等效孔径 2*lambda*R/W 时成立：\n' ...
    '    W = 4 m 本票 %.4f m vs v5 %.4f m（差 %.1f%%，✓）；W = 2 / 1 / 0.5 m 本票 %.4f / %.4f / %.4f m\n' ...
    '    vs v5 %.4f / %.4f / %.4f m（等效孔径 16 / 32 / 64 m > 12 m 处理孔径，被孔径限住 —— v5 用整段 529 m 驻留，无此限）。\n' ...
    '    方位 PSLR：W = 4 m 时 %.1f dB（Hann 窗限），W ≤ 1 m 时 %.1f dB（退化为孔径矩形窗）—— 同源。\n' ...
    '    跨航迹 %.4f m（v5 7.681 / v4 7.333）；距离 名义 %.4f m / 1D 实测 %.4f m。\n'], ...
    w_az_j(4), w_v5(4), 100*(w_az_j(4)-w_v5(4))/w_v5(4), w_az_j(3), w_az_j(2), w_az_j(1), ...
    w_v5(3), w_v5(2), w_v5(1), pslr_az_j(4), pslr_az_j(2), w_x_j(2), rho_z, w_z1);
logf(fid_log, ['  不成立处（耦合项）：\n' ...
    '    (1) 非可分离交叉相位（横向曲率变化项，k_c w^2 u a / R^3 律）—— 本几何下可忽略；\n' ...
    '    (2) ADR-0001 静态组合判据把方位窗 D_ap = W 与跨航迹 VPC 基线 D_vpc = %.1f m 绑在同一预算：\n' ...
    '        W_max = sqrt(R*lambda - D_vpc^2) = %.3f m < L_e = %.3f m；取 W = L_e 时 Phi_total = %.3f ×(π/2)。\n' ...
    '        该耦合项只约束「机上」非聚焦粗支路（0.57π 低于 R2 下沿 2π–3π，安全侧）；细支路走 BP，不受静态平面波判据约束。\n'], ...
    D_vpc, W_max, L_e, phi_ratio_Le);
logf(fid_log, ['  残余风险：① 理想点目标、无位姿误差（本票 carve out），未含分布式杂波；\n' ...
    '            ② 距离维用连续核（0.05 m 过采样），未含 ~1 m 距离门采样量化与栅格插值；\n' ...
    '            ③ 两叉只取 W 的窗形身份，未含粗支路再求和与低阶窗口校正。\n']);

%% 9. 绘图
% 图 1：细网格联合 2D 面 vs 可分离预测面（W = 1 m）
A_xf  = ax_psf(x_2f, x_v, w_x, x_t/R_0, R_0, k_c);
P_azf = bp_az1(C1r, y_c1r, y_2f, x_ch, x_t, z_t, R_ref, k_c);
I_pf  = (A_xf./max(abs(A_xf))) * (P_azf./max(abs(P_azf))).';
figure('Name', '联合 2D vs 可分离预测', 'Color', 'w', 'Position', [60,60,1280,400]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; imagesc(y_2f, x_2f, db_norm(I_f), [-40 0]); axis xy; colorbar; colormap(turbo);
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)'); hold on; plot(y_t, x_t, 'w+', 'MarkerSize', 10);
title('联合 2D（精确球面波 BP）');
nexttile; imagesc(y_2f, x_2f, db_norm(I_pf), [-40 0]); axis xy; colorbar;
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)'); hold on; plot(y_t, x_t, 'w+', 'MarkerSize', 10);
title('可分离预测（方位 1D × 跨航迹 1D）');
D_f = db_norm(I_f) - db_norm(I_pf); D_f(db_norm(I_f) <= -25) = 0;   % 深零陷不做差（与判据同口径）
nexttile; imagesc(y_2f, x_2f, D_f, [-3 3]); axis xy; colorbar;
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)');
title(sprintf('差（联合 − 预测），-25 dB 以上最大 %.2f dB', dev_db(2)));
exportgraphics(gcf, fullfile(out_dir, 't15b_联合2D与可分离.png'));

% 图 2：扫 W（联合 vs 1D 预测）+ 二维偏差
figure('Name', '扫 W：联合 vs 1D', 'Color', 'w', 'Position', [60,60,1240,400]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(W_scan, max(W_scan*0.3635, rho_ap_floor), 'k--', 'LineWidth', 1.2); hold on;
plot(W_scan, w_az_j, 'o-', 'LineWidth', 1.6, 'MarkerFaceColor', [0.10,0.35,0.70]);
plot(W_scan, w_az_1dk, 'x:', 'LineWidth', 1.4, 'Color', [0.55,0.55,0.55]);
grid on; xlabel('求和窗长 W (m)'); ylabel('方位 -3 dB 宽度 (m)');
title('方位维：联合 = 1D = max(0.3635W, 孔径底)');
legend('预测', '联合实测', '1D 单通道', 'Location', 'northwest');
nexttile; plot(W_scan, repmat(w_x1, size(W_scan)), 'k--', 'LineWidth', 1.2); hold on;
plot(W_scan, w_x_j, 's-', 'LineWidth', 1.6, 'MarkerFaceColor', [0.10,0.60,0.25]);
ylim([6 9]); grid on; xlabel('求和窗长 W (m)'); ylabel('跨航迹 -3 dB 宽度 (m)');
title('跨航迹维：与 W 无关'); legend('1D 平面波', '联合实测', 'Location', 'northwest');
nexttile; plot(W_scan, dev_db, 'd-', 'LineWidth', 1.6, 'MarkerFaceColor', [0.90,0.25,0.15]);
hold on; yline(1, 'r--', '1 dB'); grid on; xlabel('求和窗长 W (m)'); ylabel('二维偏差 (dB)');
title('可分离性偏差（-25 dB 以上）');
exportgraphics(gcf, fullfile(out_dir, 't15b_扫W.png'));

% 图 3：耦合项
figure('Name', '耦合项', 'Color', 'w', 'Position', [60,60,1240,400]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on;
for iw = 1:nW
    tmp = nan(size(x_sw));
    for ix = 1:numel(x_sw)
        Sx = echo_2d([x_sw(ix), y_t, z_t, 1], y_ap, x_v, D_az, lambda_c, k_c, R_ref);
        [Cx, kkx] = chain_1d(Sx, W_scan(iw), W_scan(iw)/4, dy_snap);
        tmp(ix) = psf_width(x_sw(ix) + x_rel, ...
            bp_x_profile(y_t, x_sw(ix) + x_rel, Cx.*w_x(:).', y_ap(kkx), x_v, z_t, R_ref, k_c));
    end
    plot(x_sw, tmp, 'o-', 'LineWidth', 1.4);
end
plot(x_sw, repmat(w_x1, size(x_sw)), 'k--', 'LineWidth', 1.2);
grid on; xlabel('跨航迹偏移 x_t (m)'); ylabel('跨航迹 -3 dB 宽度 (m)');
title('跨航迹分辨率 vs x_t'); legend([compose('W=%.1f m', W_scan), '1D 平面波'], 'Location', 'southwest');
nexttile;
plot(y_sw, repmat(w_az_1dk(2), size(y_sw)), 'k--', 'LineWidth', 1.2); hold on;
tmpy = nan(size(y_sw));
for iy = 1:numel(y_sw)
    y_apy = y_sw(iy) + ((0:N_s-1).' - (N_s-1)/2)*dy_snap;
    Sy = echo_2d([x_t, y_sw(iy), z_t, 1], y_apy, x_v, D_az, lambda_c, k_c, R_ref);
    [Cy, kky] = chain_1d(Sy, W_ref, D_ref, dy_snap);
    tmpy(iy) = psf_width(y_sw(iy) + y_rel, ...
        bp_az_profile(x_t, y_sw(iy) + y_rel, Cy.*w_x(:).', y_apy(kky), x_v, z_t, R_ref, k_c));
end
plot(y_sw, tmpy, 's-', 'LineWidth', 1.6, 'MarkerFaceColor', [0.10,0.35,0.70]);
grid on; xlabel('目标方位偏移 y_t (m)'); ylabel('方位 -3 dB 宽度 (m)');
title('方位分辨率 vs y_t（W=1）'); legend('1D 单通道', '联合实测', 'Location', 'northwest');
nexttile; hold on;
Wq = 2:0.05:6;
plot(Wq, pi*(Wq.^2 + D_vpc^2)/(2*R_0*lambda_c)/(pi/2), '-', 'LineWidth', 1.8, 'Color', [0.55,0.20,0.65]);
yline(1, 'r--', '静态菲涅尔门限 π/2（ADR-0001）');
xline(W_max, 'k:', sprintf('W_{max} = %.2f m', W_max));
xline(L_e, 'k--', sprintf('L_e = %.2f m', L_e));
grid on; xlabel('方位窗长 W (m)'); ylabel('\Phi_{total} / (π/2)');
title('耦合项 (2)：方位窗 × VPC 基线的静态组合判据');
exportgraphics(gcf, fullfile(out_dir, 't15b_耦合项.png'));

% 图 4：距离维 + 三点场景 + 跨航迹剖面对照
figure('Name', '距离维与三点场景', 'Color', 'w', 'Position', [60,60,1240,430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(d_gf, db_norm(psi1), 'k--', 'LineWidth', 1.4); hold on;
plot(z_6 - z_t, db_norm(p_zj), '-', 'LineWidth', 1.4, 'Color', [0.10,0.60,0.25]);
yline(-3, 'r:', '-3 dB'); grid on; xlim([-3 3]); ylim([-50 2]);
xlabel('距离偏移 (m)'); ylabel('归一化幅度 (dB)');
title('距离维：联合 vs 1D'); legend('1D 距离响应', '联合剖面', 'Location', 'southwest');
nexttile; imagesc(y_7, x_7, db_norm(I_7), [-40 0]); axis xy; colorbar; colormap(turbo);
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)'); title('三点小场景联合 2D 像');
hold on; plot(tgt_s(:,2), tgt_s(:,1), 'w+', 'MarkerSize', 10);
nexttile;
plot(x_gf, db_norm(A_x1), 'k--', 'LineWidth', 1.3); hold on;
plot(x_gf, db_norm(bp_x_profile(y_t, x_gf, C_f, y_cf, x_v, z_t, R_ref, k_c)), ...
    '-', 'LineWidth', 1.3, 'Color', [0.10,0.35,0.70]);
yline(-3, 'r:', '-3 dB'); grid on; xlim([-22 22]); ylim([-50 2]);
xlabel('跨航迹 x (m)'); ylabel('归一化幅度 (dB)');
title('跨航迹维：联合 vs 1D 平面波'); legend('1D 平面波 A_x', '联合剖面', 'Location', 'southwest');
exportgraphics(gcf, fullfile(out_dir, 't15b_距离与场景.png'));

%% 10. 保存
save(fullfile(out_dir, 't15b_结果.mat'), 'W_scan', 'w_az1', 'w_x1', 'w_z1', 'pslr_az1', ...
    'pslr_x1', 'pslr_z1', 'w_az_j', 'w_x_j', 'pslr_az_j', 'pslr_x_j', 'w_az_1dk', 'dev_db', ...
    'ent_j', 'ent_p', 'ent_7', 'phi_ns_max', 'W_max', 'D_vpc', 'L_e', 'rho_z', 'R_0', 'L_v', ...
    'loc_err', 'dRCM_ap', 'w_zj', 'rho_ap_floor');
fclose(fid_log);
fprintf('  结果已保存：%s\n', out_dir);
fprintf('  纯计算耗时 %.1f s\n', toc(t_script));

%% 局部函数
function logf(fid, fmt, varargin)
% LOGF 同时写控制台与 UTF-8 日志文件（本仓规范：报告以日志文件为准）
fprintf(fmt, varargin{:});
fprintf(fid, fmt, varargin{:});
end

function y = sinc_l(x)
% SINC_L 归一化 sinc：sin(pi x)/(pi x)，x = 0 处为 1（逐元素）
y = ones(size(x));
nz = (x ~= 0);
y(nz) = sin(pi*x(nz))./(pi*x(nz));
end

function w = hann_win(n)
% HANN_WIN 对称 Hann 窗，n x 1
w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
end

function db = db_norm(I)
% DB_NORM 归一化 dB（峰值 0 dB），下限 -60 dB
a = abs(I)/max(abs(I(:)));
db = 20*log10(max(a, 1e-12));
db = max(db, -60);
end

function e = img_entropy(I)
% IMG_ENTROPY SAR 图像熵 E = -sum p ln p，p = |I|^2 / sum|I|^2
a = abs(I(:)).^2;
p = a/sum(a);
p = p(p > 0);
e = -sum(p.*log(p));
end

function S = echo_2d(tgt_s, y_p, x_v, D_az, lambda_c, k_c, R_ref)
% ECHO_2D 三维回波在「阵列中心-方位」平面上的距离压缩复幅度
%   S(n,v) = sum_p A_p * env(n,v;p) * exp(-1i*2*k_c*(r(n,v;p) - R_ref))
S = zeros(numel(y_p), numel(x_v));
for p = 1:size(tgt_s, 1)
    xp = tgt_s(p,1); yp = tgt_s(p,2); zp = tgt_s(p,3); Ap = tgt_s(p,4);
    r   = sqrt((x_v(:).' - xp).^2 + (y_p(:) - yp).^2 + zp^2);   % ny x nv
    env = sinc_l(D_az*((y_p(:) - yp)./r)/lambda_c).^2;          % 双程包络
    S = S + Ap*env.*exp(-1i*2*k_c*(r - R_ref));
end
end

function [C, kk] = chain_1d(S, W_k, D_k, dy)
% CHAIN_1D 机上两叉链：逐通道加窗滑动求和（Hann，窗长 W_k）+ 按 Δ 抽取
%   输入 S 为 ny x nv；输出 C 为抽取后的复数数据，kk 为窗口中心索引
n_win = 2*round(W_k/2/dy) + 1;                 % 窗内样点数（奇数）
n_stp = round(D_k/dy);                         % 抽取步长（样点数）
half  = (n_win-1)/2;
w     = hann_win(n_win); w = w/sum(w);
kk    = (half+1):n_stp:(size(S,1)-half);       % 窗口中心索引
yf    = filter(w, 1, S);                       % 逐列（逐通道）滑动求和
C     = yf(kk + half, :);
end

function p = bp_az1(C, y_c, y_g, x_ch, x_p, z_p, R_ref, k_c)
% BP_AZ1 一维方位 BP（跨航迹固定在阵列单通道 x_ch，体素固定在目标 x_p）
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    r = sqrt((x_ch - x_p)^2 + (y_c(:) - y_g(q)).^2 + z_p^2);
    p(q) = sum(C(:).*exp(1i*2*k_c*(r - R_ref)));
end
end

function p = bp_az_profile(x_q, y_g, C, y_c, x_v, z_t, R_ref, k_c)
% BP_AZ_PROFILE 联合像在跨航迹 x_q 处的方位剖面（精确球面波相位，逐 (v,n) 累加）
A = (x_v(:).' - x_q).^2 + z_t^2;                       % 1 x nv
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    Rv  = sqrt((y_c(:) - y_g(q)).^2 + A);              % ny x nv
    ang = 2*k_c*(Rv - R_ref);
    p(q) = sum(sum(C .* (cos(ang) + 1i*sin(ang))));
end
end

function p = bp_x_profile(y_q, x_g, C, y_c, x_v, z_t, R_ref, k_c)
% BP_X_PROFILE 联合像在方位 y_q 处的跨航迹剖面（精确球面波相位）
B = (y_c(:) - y_q).^2;                                 % ny x 1
p = zeros(numel(x_g), 1);
for q = 1:numel(x_g)
    Rv  = sqrt(B + ((x_v(:).' - x_g(q)).^2 + z_t^2));  % ny x nv
    ang = 2*k_c*(Rv - R_ref);
    p(q) = sum(sum(C .* (cos(ang) + 1i*sin(ang))));
end
end

function I = bp_joint2d(x_g, y_g, C, y_c, x_v, z_t, R_ref, k_c)
% BP_JOINT2D 方位 × 跨航迹联合后向投影（精确球面波相位，不做可分离近似）
%   I(ix,iy) = sum_{n,v} C(n,v) * exp(+1i*2*k_c*(r_vox(n,v) - R_ref))
I = zeros(numel(x_g), numel(y_g));
for ix = 1:numel(x_g)
    A = (x_v(:).' - x_g(ix)).^2 + z_t^2;               % 1 x nv
    for iy = 1:numel(y_g)
        Rv  = sqrt((y_c(:) - y_g(iy)).^2 + A);         % ny x nv
        ang = 2*k_c*(Rv - R_ref);
        I(ix,iy) = sum(sum(C .* (cos(ang) + 1i*sin(ang))));
    end
end
end

function p = bp_range_profile(z_g, C, y_c, x_v, x_q, y_q, R_ref, k_c, dr_t, N_b, B_r, c_0, w_t)
% 注：z_g 为距离向绝对坐标（含 z_t 偏移），故不再单传 z_t。
% BP_RANGE_PROFILE 联合像在 (x_q,y_q) 处的距离剖面：
%   p(z) = sum_{n,v} C(n,v) * psi(r_vox - dr_t) * exp(+1i*2*k_c*(r_vox - R_ref))
%   psi 为去斜距离压缩解析响应（口径同 v4）；输出距离栅格过采样（0.05 m）。
p = zeros(numel(z_g), 1);
for q = 1:numel(z_g)
    Rv  = sqrt((x_v(:).' - x_q).^2 + (y_c(:) - y_q).^2 + z_g(q)^2);   % ny x nv
    dv  = Rv - R_ref;
    p(q) = sum(sum(C .* range_psi(dv - dr_t, N_b, B_r, c_0, w_t) .* exp(1i*2*k_c*dv)));
end
end

function A = ax_psf(x_g, x_v, w_x, v_x, R_0, k_c)
% AX_PSF 平面波（Fraunhofer）跨航迹阵列响应（Hann 加权，口径同 v4 / v5）
A = zeros(numel(x_g), 1);
for q = 1:numel(x_g)
    A(q) = sum(w_x(:).*exp(1i*2*k_c*x_v(:)*(x_g(q)/R_0 - v_x)))/sum(w_x);
end
end

function dphi = coupled_phase_2d(x_v, y_c, xp, yp, zp, R_ref, k_c)
% COUPLED_PHASE_2D 方位 × 跨航迹的非可分离（交叉）相位
%   Phi(v,n) = 2*k_c*(r - R_ref)；加法可分离模型 Phi_ap = Phi(v,n0)+Phi(v0,n)-Phi(v0,n0)
%   参考点 (v0,n0) 取最接近目标的虚拟通道与方位样点；dphi = max|Phi - Phi_ap| (rad)
r   = sqrt((x_v(:).' - xp).^2 + (y_c(:) - yp).^2 + zp^2);   % ny x nv
Phi = 2*k_c*(r - R_ref);
[~, iv0] = min(abs(x_v - xp));
[~, in0] = min(abs(y_c - yp));
Phi_ap = Phi(:, iv0) + Phi(in0, :) - Phi(in0, iv0);
dphi = max(abs(Phi(:) - Phi_ap(:)));
end

function psi = range_psi(delta, N_b, B_r, c_0, w_t)
% RANGE_PSI 去斜距离压缩解析响应（Hann 加权 Dirichlet 核的闭式，口径同 v4）
beta = 2*pi*B_r/((N_b-1)*c_0);
phi  = 2*pi/(N_b-1);
a    = 2*beta*delta;
psi  = (0.5*sdir(a, N_b) - 0.25*sdir(a+phi, N_b) - 0.25*sdir(a-phi, N_b))/sum(w_t);
end

function s = sdir(a, N_b)
% SDIR 有限几何级数 sum_{n=0}^{N-1} exp(1i*a*n) 的闭式（Hann 分解用）
s = exp(1i*a*(N_b-1)/2).*(N_b*sinc_l(a*N_b/(2*pi))./sinc_l(a/(2*pi)));
s(a == 0) = N_b;
end

function [w3, pslr, islr] = psf_metrics(y, p)
% PSF_METRICS -3 dB 宽度、峰值旁瓣比与积分旁瓣比
% 主瓣边界：从两侧 -3 dB 点再向外走到第一个局部极小（口径沿用 design_antialias_azimuth.m）
a = abs(p(:))/max(abs(p(:))); pslr = NaN; islr = NaN;
[~, i0] = max(a); dy = abs(y(2)-y(1));
il = find(20*log10(max(a(1:i0), 1e-12)) <= -3, 1, 'last');
ir = find(20*log10(max(a(i0:end), 1e-12)) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; return;
end
w3 = abs(interp1(20*log10(a(ir-1:ir)), y(ir-1:ir), -3) ...
       - interp1(20*log10(a(il:il+1)), y(il:il+1), -3));
jl = il; while jl > 1 && a(jl-1) <= a(jl), jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr), jr = jr + 1; end
if jl >= i0 || jr <= i0
    nm = max(1, round(0.6*w3/dy)); jl = max(1, i0-nm); jr = min(numel(a), i0+nm);
end
ml = false(size(a)); ml(jl:jr) = true;
if all(ml)
    pslr = -300; islr = -300; return;
end
pslr = 20*log10(max(a(~ml))/a(i0));
islr = 10*log10(sum(a(~ml).^2)/sum(a(ml).^2));
end

function w3 = psf_width(y, p)
% PSF_WIDTH 剖面 -3 dB 全宽（dB 域线性插值）
a = abs(p(:))/max(abs(p(:)));
Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
end
