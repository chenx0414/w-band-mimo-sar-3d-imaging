%% 第 3 版仿真：AMCS 坐标约定 + 真实方位波束长驻留 → 12 m 子孔径提取（附方位角度域支路）
%
% 本版相对第 2 版（imaging_simulation_matlab_v2.m）的实质变化：
%   ① 坐标轴约定改为文献 AMCS（x 跨航迹/MIMO、y 方位向/SAR、z 距离向/斜距），
%      物理模型、信号模型与数值结果与第 2 版一致；
%   ② 新增“方位角度域支路”（斜视角 RCMC + FFT 方位匹配滤波），与 BP 数值对照，
%      并验证方位包络在 θ 域为纯乘性加权（见第 4 节）。
%
% 文献依据：L. Li, Z. Ding, Y. Wang, et al.,
%   "Linear-Array-MIMO SAR Tomography: An Autofocus Approach for Time-Variant
%    and 3-D Space-Variant Motion Errors," IEEE TGRS, 2022, §II-A.
%
% 文献 §II-A 的坐标系（与图 3、图 4 对应）：
%   ABCS  O_b-X_b Y_b Z_b：X_b = 线阵方向，Z_b = 波束中心方向，Y_b 按右手定则；
%   ARCS  O_r-X_r Y_r Z_r：X_r = 理想阵方向，Y_r = 理想运动方向，Z_r 按右手定则；
%   AMCS  O-X Y Z        ：与 ARCS 同向，原点取中心时刻的阵列中心；
%                          理想轨迹 P_c_i(t_s) = [0, V*t_s, 0]^T，即平台沿 Y 轴运动。
%   文献式(11) 准极坐标（QPCG）：r = sqrt(x^2+y^2+z^2)，cos(theta_s) = y/r（SAR 斜视角），
%                                 cos(theta_m) = x/r（MIMO 斜视角）。
%
% 本仿真采用的坐标约定（与文献 AMCS 一致，且与本项目 Python 版一致）：
%   x —— 跨航迹 / MIMO 阵列方向   （文献 AMCS 的 X 轴，阵列维；QPCG 的 cos(theta_m)）
%   y —— 方位向 / SAR / 沿航迹     （文献 AMCS 的 Y 轴，运动维；QPCG 的 cos(theta_s)）
%   z —— 距离向 / 斜距（波束中心）  （文献 AMCS 的 Z 轴，斜距维；QPCG 的 r）
%   三轴构成右手系 z = x × y；下视几何下 z 由阵列中心指向场景（向下为正），
%   因此 z = R_ref + dR ≈ H_p - h（h 为地面以上高度），距离门 dR_gate 与第 2 版一致。
%
% 第 2 版 → 第 3 版 轴名对应：
%   方位向 / SAR / 沿航迹：x ——→ y   （平台位置 x_ill → y_ill，目标 x_t → y_t）
%   MIMO 阵列 / 跨航迹   ：y ——→ x   （阵元 y_rx/y_tx → x_rx/x_tx，目标 y_t → x_t）
%   距离向 / 斜距        ：h ——→ z   （z_gate = R_ref + dR_gate，目标 z_t = H_p - h_t）
%
% 第 2 版原有机理（保留）：
%   第 1 版把方位合成孔径直接设为 L_sar = 12 m、769 个等间隔快照，回波在整个 12 m 内
%   幅度恒定，方位压缩用一次 FFT（平面波线性相位）。
%   现实中天线有方位向波束宽度 theta_az，波束沿航迹打出照射区
%   L_illum = 2*H_p*tan(theta_az/2)（下视几何），原始方向数据长度是 L_illum（本例约 529 m，
%   是 12 m 的 44 倍），因此需要"从长驻留数据中取出我们想要的 12 m"。
%   本版保留第 2 版的三点现实考量：
%     ① 真实方位波束：均匀口径 sinc 场方向图，双程回波幅度包络为 sinc^2
%        （双程功率 sinc^4）；theta_az 由方位快照率的多普勒奈奎斯特导出
%        theta_az = lambda_c*f_snap/(2*v_a)，此时多普勒带宽 B_D = f_snap。
%     ② 真实球面波斜距 R(y_p) = sqrt((y_p-y_t)^2 + x_t^2 + z_t^2)：长驻留下目标斜距
%        迁移达数米（本例 ~7 m），平面波近似失效，方位处理由 FFT 改为 BP（后向投影）。
%     ③ 子孔径提取（中心 12 m + Hann 窗，另加全长参考）。
%
% 运行：cd('<项目根目录>/src'); imaging_simulation_matlab_v3;
clear; clc; close all;
rng(20260828, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);

%% 1. 参数、真实方位波束与长驻留网格
c_0      = 299792458;                          % 真空光速 (m/s)
f_c      = 93.6e9;                             % 载波中心频率 (Hz)
B_r      = 150e6;                              % LFM 调频带宽 (Hz)，决定距离向分辨率 c_0/(2*B_r)
H_p      = 5000;                               % 平台高度 (m)
T_p      = 5e-6;                               % 发射脉宽 (s)
K_r      = B_r/T_p;                            % 调频斜率 (Hz/s)
f_s      = 200e6;                              % 去斜拍频采样率 (Hz)
N_b      = round(f_s*T_p) + 1;                 % 拍频采样点数 (N_b-1 = f_s*T_p)
R_ref    = H_p;                                % 去斜参考斜距 (m)，取阵列中心正下方（AMCS 中 z=R_ref 处）
v_a      = 41.6666667;                         % 平台沿方位向 y 的速度 (m/s) (150 km/h)
f_prf    = 66e3;                               % 硬件脉冲重复频率 (Hz)
PRI      = 1/f_prf;                            % 脉冲重复周期 (s)
N_slot   = 24;                                 % TDMA 时隙数 = 发射通道数
T_snap   = N_slot*PRI;                         % 一个完整快照时长 (s)
f_snap   = 1/T_snap;                           % 方位快照率 (Hz) = PRF/N_slot
L_sar    = 12.0;                               % y 轴（沿航迹）合成孔径 = 目标处理孔径 (m)
N_s      = 769;                                % 12 m 内方位采样点数 = L_sar/15.625mm + 1
dy_snap  = L_sar/(N_s-1);                      % 沿航迹（y）采样间隔 (m) = 15.625 mm
SNR_dB   = 30;                                 % 归一化回波信噪比 (dB)
lambda_c = c_0/f_c;                            % 中心波长 (m)
k_c      = 2*pi/lambda_c;                      % 中心波数 (rad/m)
rho_z    = c_0/(2*B_r);                        % 距离向（z）理论分辨率 (m)

% 阵元位置：接收 24 个等间隔，发射 24 个按方案表 6-4 直接写入，均沿跨航迹 x（MIMO 阵列方向）
d_rx = 0.060;                                  % 接收阵元间距，沿跨航迹 x (m)
x_rx = (0:23).'*d_rx;                          % 接收阵元跨航迹位置 (m)，24x1
x_tx = [-0.115 -0.100 -0.085 -0.070 ...
        -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060 ...
         1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435 ...
         1.455  1.470  1.485  1.500].';        % 发射阵元跨航迹位置 (m)，24x1
[X_tx, X_rx] = meshgrid(x_tx, x_rx);           % 24x24（行=时隙/发射序号，列=接收序号）
x_pc = (x_tx + x_rx.')/2;                      % 等效相位中心跨航迹位置 (m)，24x24
x_v  = x_pc(:);                                % 展开为 576x1 虚拟通道跨航迹位置 (m)
L_v  = max(x_v) - min(x_v);                    % 虚拟孔径长度 (m)

w_t    = hann_local(N_b);                      % 拍频维 Hann 窗，N_b x1
dR_win = c_0*f_s/(2*K_r);                      % 去斜无模糊斜距窗 (m)
dR_bin = dR_win/N_b;                           % 距离门间隔 (m)
f_eq   = (0:N_b-1).'*(B_r/(N_b-1));            % 去斜等价频偏 (Hz)
k_eq   = 2*pi*f_eq/c_0;                        % 去斜等价波束偏移 (rad/m)

% ---- 真实方位波束（沿 y / 沿航迹方向） ----
theta_az = lambda_c*f_snap/(2*v_a);            % 方位向（y）3 dB 场波束宽度 (rad)，由快照率奈奎斯特导出
B_D      = 2*v_a*theta_az/lambda_c;            % 全波束多普勒带宽 (Hz)
L_illum  = 2*H_p*tan(theta_az/2);              % 沿航迹照射区长度 (m)
D_az     = 0.886*lambda_c/theta_az;            % 等效均匀口径方位尺寸 (m)
N_illum  = 2*floor(L_illum/dy_snap/2) + 1;     % 全驻留方位采样点数（奇数，中心=目标零多普勒）

% 单目标：[x 跨航迹, y 方位向, z 距离向, 散射幅度]
tgt = [-5.0, 2.5, H_p - 3.0, 1.0];
x_t = tgt(1); y_t = tgt(2); z_t = tgt(3); A_t = tgt(4);
R_t0 = sqrt(x_t^2 + z_t^2);                    % 目标在阵列中心正侧方（零多普勒）时的斜距 (m)
y_ill = y_t + ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;   % 全驻留平台方位位置，中心对准目标零多普勒

% 三维成像网格
y_3 = linspace(-6, 6, 121);                    % 方位向 y (m)
x_3 = linspace(-22, 22, 133);                  % 跨航迹 x (m)
G   = 48;                                      % 保留的距离门数
dR_gate = -8.4 + (0:G-1)*dR_bin;               % 距离门相对参考斜距 (m)
z_gate  = R_ref + dR_gate;                     % 距离门对应的距离向 z 坐标 (m)，z 向下为正、随距离门递增

% ---- 自洽性断言 ----
assert(numel(x_rx) == 24 && numel(x_tx) == 24, '收发阵元必须各为 24 个。');
assert(numel(unique(round(x_pc(:), 9))) == numel(x_pc), '等效相位中心出现重合，等效阵列不成立。');
assert(abs(B_D - f_snap)/f_snap < 1e-9, '方位波束宽度导出的多普勒带宽应等于快照率。');
assert(L_illum > 20*L_sar, '照射区长度应远大于 12 m 处理孔径。');
assert(N_illum >= N_s, '全驻留采样点不足以覆盖处理孔径。');

fprintf('=== 第 3 版：AMCS 坐标约定（x 跨航迹/MIMO，y 方位向/SAR，z 距离向） + 真实方位波束长驻留 → 12 m 子孔径提取 ===\n');
fprintf('坐标约定：x 跨航迹（MIMO 阵列，文献 AMCS X 轴）、y 方位向（SAR/沿航迹，AMCS Y 轴）、z 距离向（斜距，AMCS Z 轴）\n');
fprintf('方位 3 dB 波束宽度 theta_az = %.4f deg（由快照率奈奎斯特导出）\n', rad2deg(theta_az));
fprintf('全波束多普勒带宽 B_D = %.1f Hz，方位快照率 f_snap = %.1f Hz（比值 %.4f）\n', B_D, f_snap, B_D/f_snap);
fprintf('沿航迹照射区 L_illum = %.2f m = %.1f 倍处理孔径；等效口径 D_az = %.4f m\n', ...
    L_illum, L_illum/L_sar, D_az);
fprintf('全驻留方位采样 %d 点（间隔 %.4f mm），处理孔径 %d 点\n', N_illum, dy_snap*1e3, N_s);
fprintf('目标：[x=%.2f（跨航迹）, y=%.2f（方位）, z=%.2f（距离）] m，散射幅度 %.2f\n', x_t, y_t, z_t, A_t);
fprintf('目标地面高度 h = H_p - z = %.3f m，零多普勒斜距 R_t0 = %.3f m\n', H_p - z_t, R_t0);

%% 2. 真实回波建模：双程 sinc^2 方向图 + 球面波相位（并验证解析距离响应）
% 单程场方向图 g(theta) = sinc(D_az*sin(theta)/lambda_c)，双程回波幅度包络 env = g^2（双程功率 g^4）。
% 目标相对阵列中心的方位角 theta(y_p) = atan2(y_p-y_t, R_t0)（x_t 对角度影响在小孔径下可忽略）。
% 球面波斜距 R(y_p) = sqrt((y_p-y_t)^2 + x_t^2 + z_t^2)，相对参考斜距 dR_t = R - R_ref。
env_ill = beam_env2(y_ill, y_t, x_t, z_t, D_az, lambda_c);   % N_illum x1 双程幅度包络
dR_t    = sqrt((y_ill-y_t).^2 + x_t^2 + z_t^2) - R_ref;      % N_illum x1 目标相对斜距（含迁移）

% 距离压缩的解析响应 psi(delta)：加窗 Dirichlet 核（与第 1 版 range_resp 等价，闭式实现更快）
%   psi(delta) = sum_n w_t(n)*exp(+1i*2*k_eq_n*delta)/sum(w_t)
% 验证：与第 1 版直接求和对若干 delta 完全一致
d_test = [-3.1, -0.7, 0, 0.45, 2.9, 6.2];
psi_ref = range_resp(d_test, k_eq, w_t);                          % 直接求和（第 1 版实现）
psi_cls = range_psi(d_test, N_b, B_r, c_0, w_t);                  % 闭式实现
err_psi = max(abs(psi_ref - psi_cls))/max(abs(psi_ref));
assert(err_psi < 1e-10, '闭式距离响应与直接求和不一致。');
fprintf('\n[回波建模] 闭式距离响应与直接求和最大相对偏差 %.2e（一致性验证通过）\n', err_psi);

% 目标在"阵列中心-方位"两维上的距离压缩回波：S(m,g)
%   S(m,g) = A_t * env(y_p,m) * psi(dR_gate(g) - dR_t(m)) * exp(-1i*2*k_c*dR_t(m))
% 跨航迹（x）维与方位、距离维可分离（1.5 m 阵列对 5 km 斜距近似线性），单独用 A_x(x) 处理。
S_data = zeros(N_illum, G);
for g = 1:G
    S_data(:,g) = range_psi(dR_gate(g) - dR_t, N_b, B_r, c_0, w_t);
end
S_data = A_t * (S_data .* (env_ill .* exp(-1i*2*k_c*dR_t)));
S_data = add_noise(S_data, SNR_dB);            % 加噪一次，三种提取方案共用同一份带噪数据

% 图 1：真实方位波束与照射几何
figure('Name', '真实方位波束与照射几何', 'Color', 'w', 'Position', [60 60 1250 700]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on;                             % (1,1) 方位 y-距离 z 平面几何（z 向下为正，图上反向显示）
patch(y_t + [-0.62 0.62 0.62 -0.62]*L_illum/2, H_p + [0 0 1 1]*200, ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.6, 'EdgeColor', 'none', 'HandleVisibility', 'off');
plot([y_t y_t], [0 H_p], 'k--', 'LineWidth', 1.0, 'HandleVisibility', 'off');
plot([y_ill(1) y_ill(end)], [0 0], '-', 'Color', [0.10 0.35 0.70], 'LineWidth', 2);
plot(y_t, 0, '^', 'MarkerSize', 10, 'MarkerFaceColor', [0.20 0.35 0.50], ...
    'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
plot(y_t, z_t, 'p', 'MarkerSize', 15, 'MarkerFaceColor', [0.90 0.25 0.15], ...
    'MarkerEdgeColor', 'k');
plot([y_t y_t], [z_t H_p], ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
for s = [-1 1]
    plot([y_t y_t + s*L_illum/2], [0 H_p], '-', 'Color', [0.60 0.20 0.65], ...
        'LineWidth', 0.9, 'HandleVisibility', 'off');
end
xlim(y_t + [-0.62 0.62]*L_illum); ylim([-250, H_p+250]); set(gca, 'YDir', 'reverse');
xlabel('方位向 y (m)'); ylabel('距离向 z (m)（向下为正）');
title(sprintf('方位-距离几何：照射区 %.0f m（处理孔径 %.0f m）', L_illum, L_sar));
text(y_t - 0.55*L_illum, 0.30*H_p, sprintf('\\theta_{az} = %.2f°', rad2deg(theta_az)));
grid on; box on;
nexttile;                                      % (1,2) 双程方向图（沿方位 y）
th_plt = linspace(-3*rad2deg(theta_az), 3*rad2deg(theta_az), 2001);
g2_plt = sinc_local(D_az*sin(deg2rad(th_plt))/lambda_c).^2;
plot(th_plt, 20*log10(g2_plt + 1e-12), 'b-', 'LineWidth', 1.3); hold on;
yline(-6, 'r--', '双程 -6 dB（单程 -3 dB）', 'LineWidth', 1.0);
xline(rad2deg(theta_az/2), 'k:', '\pm\theta_{az}/2', 'LineWidth', 1.0);
xline(-rad2deg(theta_az/2), 'k:', '', 'LineWidth', 1.0);
grid on; xlabel('相对波束中心角度 (deg)'); ylabel('双程幅度/功率 (dB)');
title('双程 sinc^2 方向图（单程场方向图 sinc）');
ylim([-40 2]);
nexttile; hold on;                             % (2,1) 驻留内的双程包络（沿方位 y）
plot(y_ill, 20*log10(env_ill + 1e-12), 'b-', 'LineWidth', 1.2);
yl = ylim;
patch(y_t + [-L_sar/2 L_sar/2 L_sar/2 -L_sar/2], ...
    [yl(1) yl(1) yl(2) yl(2)], [1 0.85 0.6], 'FaceAlpha', 0.35, 'EdgeColor', 'none', ...
    'HandleVisibility', 'off');
xline(y_t, 'r--', '零多普勒', 'LineWidth', 1.0);
grid on; xlabel('平台方位位置 y_p (m)'); ylabel('双程幅度 (dB)');
title(sprintf('驻留包络：中心 12 m 窗口（占 %.1f%%）', 100*L_sar/L_illum));
text(y_t + L_sar/2 + 0.03*L_illum, yl(1)+0.25*(yl(2)-yl(1)), '12 m', 'Color', [0.6 0.4 0]);
nexttile;                                       % (2,2) 斜距迁移（沿方位 y）
plot(y_ill, dR_t - min(dR_t), 'm-', 'LineWidth', 1.2); hold on;
xline(y_t, 'r--', '零多普勒', 'LineWidth', 1.0);
grid on; xlabel('平台方位位置 y_p (m)'); ylabel('相对斜距变化 (m)');
title(sprintf('目标斜距迁移：全长 %.2f m（%.0f 个距离门）', ...
    max(dR_t)-min(dR_t), (max(dR_t)-min(dR_t))/dR_bin));

%% 3. 长驻留 → 12 m 子孔径提取：中心窗口 + 全长参考，并用方位 BP 成像
% 提取窗 w_extract（N_illum x1）：
%   方案：w1 在中心 L_sar 段为 Hann 窗，其余为 0（先中心截断、再加 Hann）；
%   参考：w_full 全为 1（仅受波束包络加权）。
ci = (N_illum+1)/2;                            % 目标零多普勒对应的中心索引
half = floor(N_s/2);                           % 384（N_s=769 为奇数，中心两侧各 384 点）
idx1 = (ci-half):(ci+half);                    % 中心 L_sar 内 769 个采样索引
assert(numel(idx1) == N_s, '中心截取点数应为 769。');
w1 = zeros(N_illum, 1); w1(idx1) = hann_local(N_s);
w_full = ones(N_illum, 1);
fprintf('\n[子孔径提取]\n');
fprintf('  方案 1：中心 12 m + Hann 窗，取 %d 点，方位跨度 %.3f m\n', numel(idx1), ...
    y_ill(idx1(end))-y_ill(idx1(1)));
fprintf('  参考  ：全长 %d 点，方位跨度 %.3f m\n', N_illum, y_ill(end)-y_ill(1));

% 方位 BP（后向投影）：对每个方位栅格 y、每个距离门 g，沿驻留相干累加
%   I_BP(y,g) = sum_m w_extract(m) * S(m, g(y,g,m)) * exp(+1i*2*k_c*(R_vox(y,z_g,m)-R_ref))
% 其中 R_vox = sqrt((y_p-y)^2 + x_t^2 + z_g^2)，z_g 为距离门的距离向坐标，g(y,g,m) 取最近距离门。
% 目标斜距迁移由逐点的精确相位自动补偿（无需 RCMC），这正是长驻留必须用 BP 的原因。
I_full = bp_image(y_3(:), (1:N_illum).', w_full, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
I_a1   = bp_image(y_3(:), idx1.',       w1,     S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
I_a1r  = bp_image(y_3(:), idx1.', double(w1 > 0), S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
fprintf('  BP 完成：全长参考 / 方案 1(Hann) / 方案 1(矩形)\n');

%% 4. 方位角度域支路：斜视角 RCMC + 方位匹配滤波（FFT），与 BP 数值对照
% 思路：把方位位置投影成斜视角 theta，则球面波斜距成为 sec 曲线
%   tan(theta_m) = (y_ill(m)-y_c)/R_0,   R(theta) = R_0/cos(theta)  =>  dR_mig(theta) = R_0*(sec(theta)-1)。
% (1) RCMC：对每个输出距离门 g（距离向坐标 z_g，零多普勒斜距 R_0g = sqrt(x_t^2+z_g^2)），
%     按 dR_mig(m) 把驻留数据沿距离门重采样，使同一目标在整段驻留内对齐到同一距离门；
% (2) 方位匹配滤波：对齐后目标的方位相位只依赖 (y_ill(m)-y)，匹配滤波退化为卷积，
%     用 FFT 实现（不做逐像素相位累加，故不属于 BP）。与 BP 共用同一份 S_data 与同一组窗。
% 另验证：方位包络在 θ 域是纯乘性加权（只依赖斜视角，且只以乘法因子进入回波）。
y_c    = y_ill(ci);                            % 驻留中心方位位置 (m)
th_ill = atan2(y_ill - y_c, R_t0);             % 各方位采样相对阵列中心的斜视角 (rad)
[~, igt] = min(abs(z_gate - z_t));             % 目标所在距离门（后续各节共用）
assert(max(abs(R_t0./cos(th_ill) - sqrt((y_ill-y_c).^2 + R_t0^2))) < 1e-9, 'sec 斜距恒等式不成立。');
env_th = sinc_local(D_az*sin(th_ill)/lambda_c).^2;   % 由斜视角解析给出的双程包络
assert(max(abs(env_ill - env_th)) < 1e-12, '方位包络不是斜视角的单值函数。');

% 包络纯乘性：把 env 从无噪回波 S0 中除掉后，应只剩实距离响应 A_t*psi(dR_gate-dR_t)
S0 = zeros(N_illum, G);                        % 无噪理想回波（N_illum x G）
for g = 1:G
    S0(:,g) = A_t*range_psi(dR_gate(g) - dR_t, N_b, B_r, c_0, w_t);
end
S0 = S0 .* (env_ill .* exp(-1i*2*k_c*dR_t));
dR_gg   = dR_gate(:).' - dR_t;                 % N_illum x G 距离失配量 (m)
S0_dec  = S0 ./ (env_ill .* exp(-1i*2*k_c*dR_t));   % 抽掉包络与相位
psi_chk = A_t*range_psi(dR_gg, N_b, B_r, c_0, w_t);
assert(max(abs(S0_dec(:) - psi_chk(:)))/max(abs(psi_chk(:))) < 1e-10, '包络不是纯乘性因子。');
fprintf('\n[角度域包络验证] env 只依赖斜视角（与 sinc^2 解析重合），且为纯乘性因子\n');

% 角度域支路成像（同一份 S_data，同一组窗）
I_amdf_full = admf_image(w_full,       S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, dy_snap, y_c);
I_amdf_a1   = admf_image(w1,           S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, dy_snap, y_c);
I_amdf_a1r  = admf_image(double(w1>0), S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, dy_snap, y_c);

% 与 BP 对照：在驻留网格（= 角度域支路输出网格）上逐点比较，避免插值混叠
sel_cmp = (ci-half):(ci+half);                 % 目标两侧各 384 点的驻留样点（共 769 点）
y_cmp   = y_ill(sel_cmp);                      % 对照网格 (m)，与驻留网格一致
Ib_full = bp_image(y_cmp, (1:N_illum).', w_full,        S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
Ib_a1   = bp_image(y_cmp, idx1.',        w1,            S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
Ib_a1r  = bp_image(y_cmp, idx1.',        double(w1 > 0), S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G);
rel_am = zeros(1, 3); cor_am = zeros(1, 3);    % 角度域支路相对 BP 的误差与相关系数
[rel_am(1), cor_am(1)] = cmp_complex(I_amdf_full(sel_cmp,:), Ib_full);
[rel_am(2), cor_am(2)] = cmp_complex(I_amdf_a1(sel_cmp,:),   Ib_a1);
[rel_am(3), cor_am(3)] = cmp_complex(I_amdf_a1r(sel_cmp,:),  Ib_a1r);
fprintf('[角度域 RCMC+匹配滤波 vs BP] 对照网格 %.4f mm、%d 点、目标距离门 %d\n', ...
    dy_snap*1e3, numel(sel_cmp), igt);
fprintf('  全长参考    ：相对误差 %.2e，复相关系数 %.6f\n', rel_am(1), cor_am(1));
fprintf('  方案 1(Hann)：相对误差 %.2e，复相关系数 %.6f\n', rel_am(2), cor_am(2));
fprintf('  方案 1(矩形)：相对误差 %.2e，复相关系数 %.6f\n', rel_am(3), cor_am(3));
assert(all(rel_am(2:3) < 1e-6) && rel_am(1) < 0.10 && min(cor_am) > 0.95, '角度域支路与 BP 偏差过大。');
fprintf('  说明：12 m 孔径内迁移 < 4 mm（< 0.01 个距离门），两法逐点一致；\n');
fprintf('        全长 529 m 迁移达数米，本支路用距离不变 RCMC（RD 型），与 BP 差 %.1f%%，差异集中在旁瓣；\n', ...
    rel_am(1)*100);
fprintf('        精确一致需 Stolt 插值（ω-k/RMA），但 12 m 处理孔径无需。\n');

% 图 4：方位包络在 θ 域的纯乘性
figure('Name', '方位包络的 θ 域纯乘性', 'Color', 'w', 'Position', [60 60 960 400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(sin(th_ill), env_th, 'r-', 'LineWidth', 1.2); hold on;
plot(sin(th_ill), env_ill, 'b--', 'LineWidth', 1.0);
grid on; xlabel('sin(\theta_s)（斜视角正弦）'); ylabel('双程包络（线性）');
title('包络只依赖斜视角：与 sinc^2(D_{az}sin\theta/\lambda_c) 重合');
legend('解析 sinc^2', 'env\_ill', 'Location', 'south');
nexttile;
dd = linspace(-1.2, 1.2, 401).';
plot(dd, abs(A_t*range_psi(dd, N_b, B_r, c_0, w_t)), 'r-', 'LineWidth', 1.2); hold on;
plot(dR_gg(:), abs(S0_dec(:)), 'b.', 'MarkerSize', 4);
grid on; xlim([-1.2 1.2]); xlabel('距离失配 \Delta = dR_{gate}-dR_t (m)'); ylabel('|S_0 / env|（线性）');
title('抽掉包络后全部 (m,g) 塌缩到同一条距离响应 → 纯乘性');
legend('A_t|\psi(\Delta)|', '所有 (m,g) 样点', 'Location', 'northeast');

% 图 5：角度域支路与 BP 的对照（左：目标距离门方位剖面；右：全长逐点幅度）
db_ib_a1 = db_norm(Ib_a1(:, igt), -60);
db_am_a1 = db_norm(I_amdf_a1(sel_cmp, igt), -60);
figure('Name', '角度域支路与 BP 方位剖面对照', 'Color', 'w', 'Position', [60 60 1000 420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(y_cmp-y_t, max(db_ib_a1, -60), 'b-', 'LineWidth', 1.3); hold on;
plot(y_cmp-y_t, max(db_am_a1, -60), 'r--', 'LineWidth', 1.1);
yline(-3, 'k:', '-3 dB'); grid on; ylim([-60 2]);
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('方案 1（12 m + Hann）：相对误差 %.1e', rel_am(2)));
legend('BP', '角度域 RCMC+MF', 'Location', 'best');
nexttile;
ab_bp = 20*log10(abs(Ib_full(:))/max(abs(Ib_full(:))) + 1e-9);
ab_am = 20*log10(abs(I_amdf_full(sel_cmp,:))/max(abs(Ib_full(:))) + 1e-9); ab_am = ab_am(:);
plot(ab_bp, ab_am, 'b.', 'MarkerSize', 4); hold on;
plot([-60 0], [-60 0], 'r--', 'LineWidth', 1.0);
grid on; xlim([-60 0]); ylim([-60 0]); axis square;
xlabel('BP 幅度 (dB)'); ylabel('角度域 RCMC+MF 幅度 (dB)');
title(sprintf('全长参考：逐点幅度对比（相关系数 %.4f）', cor_am(1)));
legend('全部 (方位,距离) 样点', 'y = x', 'Location', 'northwest');

%% 5. 跨航迹压缩与三维合成
% 跨航迹（MIMO 虚拟阵）与方位、距离可分离，故用 A_x(x) 与 I_BP(y,g) 的外积得三维像。
v_x = x_t/R_t0;                                % 目标跨航迹（x）方向余弦
w_x = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));   % 跨航迹按位置 Hann 窗
A_x = zeros(numel(x_3), 1);
for ix = 1:numel(x_3)
    A_x(ix) = (w_x.' * exp(1i*2*k_c*x_v*(x_3(ix)/R_ref - v_x)))/sum(w_x);
end
x_3 = x_3(:);

% 跨航迹 -3 dB 宽度（用于剖面标题与摘要）
ax_c = abs(A_x)/max(abs(A_x));
ix3 = find(ax_c >= 10^(-3/20));
w3_x = x_3(ix3(end)) - x_3(ix3(1));

% 三维像（复数），维度顺序 (x 跨航迹, y 方位, z 距离)
cube_full = build_cube(I_full, A_x);
cube_a1   = build_cube(I_a1,   A_x);
[~, iz_t] = min(abs(z_gate - z_t));

% 目标定位验证（方案 1）
db_a1 = db_norm(cube_a1, -60);
mx = abs(x_3-x_t) <= 2*(x_3(2)-x_3(1));
my = abs(y_3-y_t) <= 2*(y_3(2)-y_3(1));
mz = abs(z_gate-z_t) <= 2*dR_bin;
assert(max(max(max(db_a1(mx,my,mz)))) > -3, '方案 1 未在目标处聚焦。');
[~, li] = max(reshape(db_a1(mx,my,mz), [], 1));
[ix, iy, iz] = ind2sub([sum(mx) sum(my) sum(mz)], li);
xs = x_3(mx); ys = y_3(my); zs = z_gate(mz);
err_a1 = [abs(xs(ix)-x_t), abs(ys(iy)-y_t), abs(zs(iz)-z_t)];
assert(all(err_a1 <= 2*max([x_3(2)-x_3(1), y_3(2)-y_3(1), dR_bin])), '方案 1 三维定位误差过大。');
fprintf('\n[三维合成] 方案 1 定位误差：x %.3f m，y %.3f m，z %.3f m（目标 %.1f/%.1f/%.1f）\n', ...
    err_a1(1), err_a1(2), err_a1(3), x_t, y_t, z_t);

%% 6. 方位点扩展函数：分辨率与旁瓣对比
% 在目标所在距离门处，沿方位 y 做精细 BP 剖面（不同尺度）
ig = igt;
yg_full = y_t + linspace(-0.30, 0.30, 601).';  % 全长参考主瓣 ~2 cm，细网格
yg_a1   = y_t + linspace(-2.0, 2.0, 801).';    % 方案 1 主瓣 ~1 m

p_full = bp_profile(yg_full, (1:N_illum).', w_full, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, ig);
p_a1   = bp_profile(yg_a1,   idx1.',       w1,     S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, ig);
p_a1r  = bp_profile(yg_a1,   idx1.',       double(w1 > 0), S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, ig);

db_full = db_norm(p_full, -60); db_a1 = db_norm(p_a1, -60);
db_a1r  = db_norm(p_a1r,  -60);

[w3_full, pslr_full, islr_full] = psf_metrics(db_full, yg_full);
[w3_a1,   pslr_a1,   islr_a1]   = psf_metrics(db_a1,   yg_a1);
[w3_a1r,  pslr_a1r,  islr_a1r]  = psf_metrics(db_a1r,  yg_a1);
rho_y_nom  = lambda_c*H_p/(2*L_sar);           % 12 m 孔径名义方位分辨率 (m)
rho_y_full = lambda_c*H_p/(2*L_illum);         % 全长孔径名义方位分辨率 (m)
fprintf('\n[方位 PSF 对比]\n');
fprintf('  名义分辨率：12 m 孔径 %.4f m；全长 %.4f m\n', rho_y_nom, rho_y_full);
fprintf('  全长参考  ：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB\n', w3_full, pslr_full, islr_full);
fprintf('  方案 1(Hann)：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB（Hann 展宽 %.2f）\n', ...
    w3_a1, pslr_a1, islr_a1, w3_a1/rho_y_nom);
fprintf('  方案 1(矩形)：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB\n', w3_a1r, pslr_a1r, islr_a1r);

% 断言：关键结论
assert(w3_full < 0.10, '全长孔径方位主瓣应远小于 0.1 m。');
assert(w3_a1 > 0.75 && w3_a1 < 1.20, '方案 1 的 -3 dB 方位宽度应在 0.75~1.20 m 内。');
assert(pslr_a1 < -25, '方案 1 加 Hann 后 PSLR 应低于 -25 dB。');
assert(pslr_a1r > -20, '方案 1 矩形窗 PSLR 应明显高于 Hann。');

% 图 2：方位 PSF 对比
figure('Name', '方位点扩展函数对比', 'Color', 'w', 'Position', [60 60 1000 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(yg_full-y_t, max(db_full, -60), 'Color', [0.55 0.55 0.55], 'LineWidth', 1.4); hold on;
plot(yg_a1-y_t, max(db_a1, -60), 'b-', 'LineWidth', 1.3);
yline(-3, 'r--', '-3 dB', 'LineWidth', 1.0); grid on;
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)'); ylim([-60 2]);
title(sprintf('全长 vs 方案 1（细看主瓣）：全长 %.3f m / 方案 1 %.2f m', w3_full, w3_a1));
legend('全长参考', '方案 1（12 m + Hann）', 'Location', 'best');
nexttile;
plot(yg_a1-y_t, max(db_a1r, -60), 'Color', [0.85 0.55 0.10], 'LineWidth', 1.3); hold on;
plot(yg_a1-y_t, max(db_a1, -60), 'b-', 'LineWidth', 1.3);
yline(-3, 'r--', '-3 dB', 'LineWidth', 1.0); grid on;
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)'); ylim([-60 2]);
title(sprintf('方案 1 加窗对比：Hann PSLR %.0f dB / 矩形 %.0f dB', pslr_a1, pslr_a1r));
legend('矩形窗', 'Hann 窗', 'Location', 'best');

% 图 3：三维点云（方案 1，设计孔径）
plot_pointcloud(cube_a1, x_3, y_3, z_gate, tgt, '方案 1：中心 12 m + Hann 窗', ...
    sprintf('三维点云（方案 1；-10 dB 以上）'));

% 图 4：方案 1 的三方向剖面（x 跨航迹 / y 方位 / z 距离）
[~, ix_t] = min(abs(x_3-x_t));
[~, iy_t] = min(abs(y_3-y_t));
px = 20*log10(abs(squeeze(cube_a1(:,iy_t,iz_t)))/max(abs(cube_a1(:))));
py = 20*log10(abs(squeeze(cube_a1(ix_t,:,iz_t)))/max(abs(cube_a1(:))));
pz = 20*log10(abs(squeeze(cube_a1(ix_t,iy_t,:)))/max(abs(cube_a1(:))));
figure('Name', '方案 1 三方向剖面', 'Color', 'w', 'Position', [60 80 1450 420]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(x_3, max(px,-40), 'm-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('跨航迹 x (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('跨航迹维（-3 dB %.2f m）', w3_x));
nexttile; plot(y_3, max(py,-40), 'b-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('方位向 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('方位维（-3 dB %.2f m）', w3_a1));
nexttile; plot(z_gate, max(pz,-40), 'Color', [0.10 0.60 0.25], 'LineWidth', 1.3); hold on;
yline(-3, 'r--', '-3 dB'); grid on; xlabel('距离向 z (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('距离维（理论 %.3f m）', rho_z));

% 图 5：方案 1 的宽方位 x-y 像（跨航迹 x 与方位 y）
yg_wide = y_t + linspace(-30, 30, 1201).';
p_a1w = bp_profile(yg_wide, idx1.', w1, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, ig);
I_xy_a1 = abs(A_x) * abs(p_a1w).';
I_xy_a1 = 20*log10(I_xy_a1/max(I_xy_a1(:)) + 1e-9);
figure('Name', '方案 1 的宽方位 x-y 像', 'Color', 'w', 'Position', [60 60 620 480]);
imagesc(yg_wide, x_3, I_xy_a1, [-40 0]); axis xy; colorbar;
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)');
title('方案 1：中心 12 m + Hann（单峰）'); colormap(turbo);

%% 7. 保存数值结果与参数摘要
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir); script_dir = pwd; end
out_dir = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v3');
if ~exist(out_dir, 'dir'); mkdir(out_dir); end

save(fullfile(out_dir, '第三版_长驻留子孔径提取结果.mat'), ...
    'cube_full', 'cube_a1', 'I_amdf_full', 'I_amdf_a1', 'I_amdf_a1r', 'rel_am', 'cor_am', ...
    'x_3', 'y_3', 'z_gate', 'tgt', ...
    'p_full', 'p_a1', 'p_a1r', 'yg_full', 'yg_a1', ...
    'w3_full', 'w3_a1', 'w3_a1r', 'pslr_full', 'pslr_a1', 'pslr_a1r', ...
    'islr_full', 'islr_a1', 'islr_a1r', 'w3_x', ...
    'theta_az', 'L_illum', 'L_sar', 'N_illum', 'N_s', 'env_ill', 'dR_t', 'y_ill', '-v7.3');

fid = fopen(fullfile(out_dir, '第三版_参数与结论摘要.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, 'W 波段下视稀疏 MIMO-SAR 三维成像仿真（第 3 版：AMCS 坐标约定 + 真实方位波束长驻留 -> 12 m 子孔径提取）\n');
fprintf(fid, '坐标约定（与文献 LA-MIMO SAR TGRS 2022 §II-A 的 AMCS 一致）：\n');
fprintf(fid, '  x 跨航迹（MIMO 阵列方向，文献 AMCS X 轴，阵列维，QPCG 的 cos(theta_m)=x/r）\n');
fprintf(fid, '  y 方位向（SAR / 沿航迹，文献 AMCS Y 轴，运动维，QPCG 的 cos(theta_s)=y/r）\n');
fprintf(fid, '  z 距离向（斜距 / 波束中心，文献 AMCS Z 轴，斜距维，QPCG 的 r=sqrt(x^2+y^2+z^2)）\n');
fprintf(fid, '  右手系 z = x × y；下视几何下 z 由阵列中心指向场景（向下为正）：z = R_ref + dR ≈ H_p - h\n');
fprintf(fid, '  第 2 版轴名对应：方位 x->y，MIMO 阵列 y->x，距离/高度 h->z\n');
fprintf(fid, '本版保留第 2 版新增：方位向真实波束宽度、双程 sinc^2 方向图包络、球面波斜距与方位 BP、子孔径提取\n');
fprintf(fid, '方位 3 dB 波束宽度 theta_az = %.4f deg（由快照率奈奎斯特导出）\n', rad2deg(theta_az));
fprintf(fid, '全波束多普勒带宽 B_D = %.1f Hz，方位快照率 f_snap = %.1f Hz\n', B_D, f_snap);
fprintf(fid, '沿航迹照射区 L_illum = %.2f m = %.1f 倍处理孔径 L_sar = %.1f m\n', L_illum, L_illum/L_sar, L_sar);
fprintf(fid, '全驻留方位采样 %d 点（间隔 %.4f mm）；处理孔径 %d 点\n', N_illum, dy_snap*1e3, N_s);
fprintf(fid, '目标真值：[x=%.2f（跨航迹）, y=%.2f（方位）, z=%.2f（距离）] m，地面高度 h = %.2f m，散射幅度 %.2f\n', ...
    x_t, y_t, z_t, H_p - z_t, A_t);
fprintf(fid, '方案 1 定位误差：[x=%.3f, y=%.3f, z=%.3f] m\n', err_a1);
fprintf(fid, '名义方位分辨率：12 m 孔径 %.4f m，全长 %.4f m\n', rho_y_nom, rho_y_full);
fprintf(fid, '实测方位 -3 dB 宽度：全长 %.4f m，方案 1(Hann) %.4f m，方案 1(矩形) %.4f m\n', ...
    w3_full, w3_a1, w3_a1r);
fprintf(fid, '实测跨航迹 -3 dB 宽度：%.3f m\n', w3_x);
fprintf(fid, '方位 PSLR：全长 %.1f dB，方案 1(Hann) %.1f dB，方案 1(矩形) %.1f dB\n', ...
    pslr_full, pslr_a1, pslr_a1r);
fprintf(fid, '方位 ISLR：全长 %.1f dB，方案 1(Hann) %.1f dB，方案 1(矩形) %.1f dB\n', ...
    islr_full, islr_a1, islr_a1r);
fprintf(fid, '方位角度域支路（斜视角 RCMC + FFT 匹配滤波）与 BP 的对照（驻留网格、目标距离门）：\n');
fprintf(fid, '  相对误差 / 复相关系数：全长 %.2e / %.6f，方案1(Hann) %.2e / %.6f，方案1(矩形) %.2e / %.6f\n', ...
    rel_am(1), cor_am(1), rel_am(2), cor_am(2), rel_am(3), cor_am(3));
fprintf(fid, '  方位包络在 θ 域为纯乘性加权：env 只依赖斜视角，抽掉后全部 (m,g) 塌缩到同一条距离响应\n');
fprintf(fid, '结论：从 %.0f m 长驻留中取出 12 m 处理孔径后，方位分辨率 %.2f m、PSLR %.0f dB，满足指标；\n', L_illum, w3_a1, pslr_a1);
fprintf(fid, '      若用全长驻留，方位主瓣可细到 %.3f m，但旁瓣/信噪比与数据量代价大。\n', w3_full);
fclose(fid);

fprintf('\n仿真完成，结果写入：%s\n', out_dir);

%% 局部函数
function w = hann_local(n)
%HANN_LOCAL 生成对称 Hann 窗，避免依赖 Signal Processing Toolbox。
    if n <= 1
        w = ones(n, 1);
    else
        w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
    end
end

function y = add_noise(x, snr_dB)
%ADD_NOISE 按复数据平均功率加入圆对称复高斯白噪声。
    p_n = mean(abs(x(:)).^2)/10^(snr_dB/10);
    y = x + sqrt(p_n/2)*(randn(size(x)) + 1i*randn(size(x)));
end

function g2 = beam_env2(y_p, y_t, x_t, z_t, D_az, lambda_c)
%BEAM_ENV2 双程回波幅度包络（单程场方向图 sinc 的平方）。
%   theta = atan2(y_p-y_t, R0)，R0 为目标到阵列中心的零多普勒斜距 sqrt(x_t^2+z_t^2)。
    R0 = sqrt(z_t^2 + x_t^2);
    th = atan2(y_p - y_t, R0);
    g2 = sinc_local(D_az*sin(th)/lambda_c).^2;
end

function y = sinc_local(x)
%SINC_LOCAL 归一化 sinc：sin(pi*x)/(pi*x)，x=0 时为 1（避免依赖 Signal Processing Toolbox）。
    y = ones(size(x));
    nz = (x ~= 0);
    y(nz) = sin(pi*x(nz))./(pi*x(nz));
end

function psi = range_psi(delta, N_b, B_r, c_0, w_t)
%RANGE_PSI 去斜距离压缩解析响应的闭式实现（Hann 加权 Dirichlet 核）。
    beta = 2*pi*B_r/((N_b-1)*c_0);
    phi  = 2*pi/(N_b-1);
    a = 2*beta*delta;
    psi = (0.5*Sdir(a, N_b) - 0.25*Sdir(a+phi, N_b) - 0.25*Sdir(a-phi, N_b))/sum(w_t);
end

function s = Sdir(a, N_b)
%SDIR 有限几何级数 sum_{n=0}^{N-1} exp(1i*a*n) 的闭式（Hann 分解用）。
    s = exp(1i*a*(N_b-1)/2) .* (N_b*sinc_local(a*N_b/(2*pi))./sinc_local(a/(2*pi)));
    s(a == 0) = N_b;
end

function psi = range_resp(delta, k_eq, w_t)
%RANGE_RESP 第 1 版的距离压缩解析响应（直接求和，用于自检）。
    psi = reshape(w_t.'*exp(1i*2*k_eq*delta(:).')/sum(w_t), size(delta));
end

function Im = bp_image(y_grid, idx, w_ext, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G)
%BP_IMAGE 方位 BP：对每个方位栅格 y（方位向）与距离门，沿驻留相干累加。
%   Im(y,g) = sum_m w_ext(m)*S(m,g(y,g,m))*exp(1i*2*k_c*(R_vox-R_ref))
%   距离门 g 的距离向坐标为 z_g = R_ref + dR_gate(g)，dx 方向取目标跨航迹 x_t（可分离）。
    y_grid = y_grid(:); idx = idx(:);
    Nm = numel(idx); ym = y_ill(idx).'; Sm = S_data(idx, :); we = w_ext(idx);   % ym 取行向量，y_grid 为列向量
    Im = zeros(numel(y_grid), G);
    for ig = 1:G
        zz = R_ref + dR_gate(ig);
        dR_vox = sqrt((y_grid - ym).^2 + x_t^2 + zz^2) - R_ref;   % Ny x Nm
        gi = round((dR_vox - dR_gate(1))/dR_bin) + 1;
        valid = (gi >= 1) & (gi <= G);
        gic = min(max(gi, 1), G);
        lin = (1:Nm) + (gic - 1)*Nm;                                       % Ny x Nm
        c = we.' .* Sm(lin) .* exp(1i*2*k_c*dR_vox);
        c(~valid) = 0;
        Im(:, ig) = sum(c, 2);
    end
end

function p = bp_profile(y_grid, idx, w_ext, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, ig)
%BP_PROFILE 只对一个距离门做方位 BP 剖面（分块以控制内存）。
    y_grid = y_grid(:); Ny = numel(y_grid); idx = idx(:);
    Nm = numel(idx); ym = y_ill(idx).'; Sm = S_data(idx, :); we = w_ext(idx);   % ym 取行向量，y_grid 为列向量
    zz = R_ref + dR_gate(ig); p = zeros(Ny, 1); CH = 64;
    for s = 1:CH:Ny
        e = min(s+CH-1, Ny);
        dR_vox = sqrt((y_grid(s:e) - ym).^2 + x_t^2 + zz^2) - R_ref;
        gi = round((dR_vox - dR_gate(1))/dR_bin) + 1;
        valid = (gi >= 1) & (gi <= G);
        gic = min(max(gi, 1), G);
        lin = (1:Nm) + (gic - 1)*Nm;
        c = we.' .* Sm(lin) .* exp(1i*2*k_c*dR_vox);
        c(~valid) = 0;
        p(s:e) = sum(c, 2);
    end
end

function I_am = admf_image(w_ext, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G, dy_snap, y_c)
%ADMF_IMAGE 方位角度域支路：斜视角 RCMC + FFT 方位匹配滤波。
%   I_am(:,g) 对应输出方位 = 驻留网格 y_ill 与距离门 g。
%   (1) RCMC：val(m) = S_data(m, 最近门(dR_gate(g)+dR_mig(m)))，dR_mig = R_0g*(sec(theta_m)-1)；
%   (2) 匹配滤波：I(j,g) = sum_m w(m)*val(m)*exp(+1i*2*k_c*(sqrt(((m-j)*dy_snap)^2+R_0g^2)-R_ref))，
%       核只依赖 (m-j)，故为卷积，用 FFT 实现（线性卷积长度 3N-2）。
    N = numel(y_ill); w_ext = w_ext(:);
    aa = (-(N-1):(N-1)).';                     % 匹配滤波核的方位偏移采样（单位 dy_snap）
    L  = 2^nextpow2(3*N - 2);                  % 线性卷积长度，避免循环折叠
    I_am = complex(zeros(N, G));
    for g = 1:G
        R_0g    = sqrt(x_t^2 + (R_ref + dR_gate(g))^2);        % 该距离门的零多普勒斜距 (m)
        theta_m = atan2(y_ill - y_c, R_0g);                    % N x1 斜视角 (rad)
        dR_mig  = R_0g*(1./cos(theta_m) - 1);                  % N x1 相对零多普勒的斜距增量 (m)
        gi      = round((dR_gate(g) + dR_mig - dR_gate(1))/dR_bin) + 1;    % RCMC 最近距离门
        valid   = gi >= 1 & gi <= G;
        gic     = min(max(gi, 1), G);
        lin     = (1:N).' + (gic - 1)*N;
        val     = zeros(N, 1); val(valid) = S_data(lin(valid));
        hk      = exp(1i*2*k_c*(sqrt((aa*dy_snap).^2 + R_0g^2) - R_ref));  % (2N-1) x1 匹配核
        wc      = ifft(fft(val .* w_ext, L) .* fft(hk, L));
        I_am(:, g) = wc(N:2*N-1);                              % 取线性卷积的第 N..2N-1 段
    end
end

function cube = build_cube(I_bp, A_x)
%BUILD_CUBE 由方位-距离 BP 像 I_bp(y,g) 与跨航迹响应 A_x(x) 的外积得三维像。
%   维度顺序 (x 跨航迹, y 方位, z 距离)：cube(ix,iy,ig) = A_x(ix)*I_bp(iy,ig)。
%   z_gate 随距离门递增，故无需翻转高度轴。
    [Ny, G] = size(I_bp);
    cube = zeros(numel(A_x), Ny, G);
    for ig = 1:G
        cube(:, :, ig) = A_x * I_bp(:, ig).';
    end
end

function [w3, pslr, islr] = psf_metrics(db, x)
%PSF_METRICS 从 dB 剖面提取 -3 dB 宽、PSLR、ISLR（主瓣取峰值两侧最近局部极小之间）。
    db = db(:); x = x(:); a = 10.^(db/20);
    [~, ipk] = max(db);
    lm = ipk; while lm > 1 && db(lm-1) < db(lm); lm = lm-1; end
    rm = ipk; while rm < numel(db) && db(rm+1) < db(rm); rm = rm+1; end
    ml = false(size(db)); ml(lm:rm) = true;
    idx3 = find(db >= max(db)-3);
    if isempty(idx3); w3 = 0; else; w3 = x(idx3(end)) - x(idx3(1)); end
    pslr = max(db(~ml));
    islr = 10*log10(sum(a(~ml).^2)/sum(a(ml).^2));
end

function [rel, cc] = cmp_complex(a, b)
%CMP_COMPLEX 两幅复图像的相对最大误差与复相关系数（a 为待检，b 为参考）。
    rel = max(abs(a(:)-b(:)))/max(abs(b(:)));
    cc  = abs(b(:)'*a(:))/(norm(a(:))*norm(b(:)));
end

function y = db_norm(x, floor_dB)
%DBNORM 按峰值归一化的幅度 dB，并限制显示动态范围。
    a = abs(x); peak = max(a(:));
    if peak <= eps; peak = 1; end
    y = max(20*log10(max(a/peak, 1e-12)), floor_dB);
end

function plot_pointcloud(cube, x_3, y_3, z_gate, tgt, name, ttl)
%PLOT_POINTCLOUD 绘制高于 -10 dB 的三维点云（x 跨航迹 / y 方位 / z 距离）。
    db = db_norm(cube, -50); lvl = -10; mask = db >= lvl;
    [X3, Y3, Z3] = ndgrid(x_3, y_3, z_gate(:));
    xp = X3(mask); yp = Y3(mask); zp = Z3(mask); ap = db(mask);
    sz = 8 + 16*(ap-lvl)/(-lvl);
    figure('Name', name, 'Color', 'w', 'Position', [60 60 1180 780]);
    hold on;
    h_cl = scatter3(xp, yp, zp, sz, zp, 'filled', 'MarkerFaceAlpha', 0.6, ...
        'DisplayName', sprintf('重建点云（%d dB 以上）', lvl));
    plot3(tgt(1)*[1 1], tgt(2)*[1 1], [tgt(3) max(z_gate)], '--', 'Color', [0.35 0.35 0.35], ...
        'LineWidth', 1, 'HandleVisibility', 'off');
    h_tgt = plot3(tgt(1), tgt(2), tgt(3), 'p', 'MarkerSize', 18, 'MarkerFaceColor', 'w', ...
        'MarkerEdgeColor', 'k', 'LineWidth', 1.2, 'DisplayName', '真实目标');
    xlabel('跨航迹 x (m)'); ylabel('方位向 y (m)'); zlabel('距离向 z (m)');
    title(ttl); colormap turbo; view(-38, 24); grid on; box on;
    colorbar; legend([h_cl h_tgt], 'Location', 'northeastoutside');
end
