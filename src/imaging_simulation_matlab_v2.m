%% 第 2 版仿真：真实方位波束长驻留 → 12 m 子孔径提取（方位 BP）
% 与第 1 版（imaging_simulation_matlab.m）的区别：
%   第 1 版把方位合成孔径"按分辨率要求"直接设为 L_sar = 12 m、769 个等间隔快照，
%   回波在整个 12 m 内幅度恒定，方位压缩用一次 FFT（平面波线性相位）。
%
%   现实中天线有方位向波束宽度 theta_az，波束沿航迹在地面打出一段照射区
%   L_illum = 2*H_p*tan(theta_az/2)（下视几何），目标从"进入波束 → 离开波束"
%   一直有回波，原始方向数据长度是 L_illum（本例约 529 m，是 12 m 的 44 倍）。
%   因此需要"从长驻留数据中取出我们想要的 12 m"。
%
%   本版引入的现实考量：
%     ① 真实方位波束：均匀口径的 sinc 场方向图，双程回波幅度包络为 sinc^2
%        （即双程功率 sinc^4）；theta_az 由方位快照率的多普勒奈奎斯特导出
%        theta_az = lambda_c*f_snap/(2*v_a)，此时多普勒带宽 B_D = 2*v_a*theta_az/lambda_c = f_snap。
%     ② 真实球面波斜距 R(x_p) = sqrt((x_p-x_t)^2 + y_t^2 + (H_p-h_t)^2)：
%        长驻留下目标斜距迁移达数米（本例 ~7 m），平面波近似失效，必须做迁移补偿；
%        因此方位处理由 FFT 改为 BP（后向投影，逐点精确相位累加）。
%     ③ 子孔径提取（两种算法 + 全长参考）：
%        算法 1：以目标零多普勒（正侧视）为中心，取 12 m（769 点），加 Hann 窗；
%        算法 2：把整段 L_illum 等间隔抽成 769 点（不截断、不加窗）；
%        参考   ：全长驻留全用（仅受波束包络加权）。
%
% 坐标约定与第 1 版一致：x 方位向（沿航迹）、y 距离向（跨航迹 MIMO）、h 高度向。
% 距离压缩与跨航迹压缩与第 1 版一致；方位维由 FFT 改为 BP。
%
% 运行：cd('<项目根目录>/src'); imaging_simulation_matlab_v2;
clear; clc; close all;
rng(20260828, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);

%% 1. 参数、真实方位波束与长驻留网格
c_0      = 299792458;                          % 真空光速 (m/s)
f_c      = 93.6e9;                             % 载波中心频率 (Hz)
B_h      = 800e6;                              % LFM 调频带宽 (Hz)，决定高度分辨率 c_0/(2*B_h)
H_p      = 5000;                               % 平台高度 (m)
T_p      = 5e-6;                               % 发射脉宽 (s)
K_r      = B_h/T_p;                            % 调频斜率 (Hz/s)
f_s      = 200e6;                              % 去斜拍频采样率 (Hz)
N_b      = round(f_s*T_p) + 1;                 % 拍频采样点数 (N_b-1 = f_s*T_p)
R_ref    = H_p;                                % 去斜参考斜距 (m)，取平台正下方
v_a      = 41.6666667;                         % 平台沿方位向速度 (m/s) (150 km/h)
f_prf    = 66e3;                               % 硬件脉冲重复频率 (Hz)
PRI      = 1/f_prf;                            % 脉冲重复周期 (s)
N_slot   = 24;                                 % TDMA 时隙数 = 发射通道数
T_snap   = N_slot*PRI;                         % 一个完整快照时长 (s)
f_snap   = 1/T_snap;                           % 方位快照率 (Hz) = PRF/N_slot
L_sar    = 12.0;                               % 第 1 版设定的方位合成孔径 = 目标处理孔径 (m)
N_s      = 769;                                % 12 m 内方位采样点数 = L_sar/15.625mm + 1
dx_snap  = L_sar/(N_s-1);                      % 沿航迹采样间隔 (m) = 15.625 mm
SNR_dB   = 30;                                 % 归一化回波信噪比 (dB)
lambda_c = c_0/f_c;                            % 中心波长 (m)
k_c      = 2*pi/lambda_c;                      % 中心波数 (rad/m)
rho_h    = c_0/(2*B_h);                        % 高度向理论分辨率 (m)

% 阵元距离向位置：接收 24 个等间隔，发射 24 个按方案表 6-4 直接写入
d_rx = 0.060;                                  % 接收阵元间距，沿距离向 (m)
y_rx = (0:23).'*d_rx;                          % 接收阵元距离向位置 (m)，24x1
y_tx = [-0.115 -0.100 -0.085 -0.070 ...
        -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060 ...
         1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435 ...
         1.455  1.470  1.485  1.500].';        % 发射阵元距离向位置 (m)，24x1
[Y_tx, Y_rx] = meshgrid(y_tx, y_rx);           % 24x24（行=时隙/发射序号，列=接收序号）
y_pc = (y_tx + y_rx.')/2;                      % 等效相位中心 (m)，24x24
y_v  = y_pc(:);                                % 展开为 576x1 虚拟通道位置 (m)
L_v  = max(y_v) - min(y_v);                    % 虚拟孔径长度 (m)

w_t    = hann_local(N_b);                      % 拍频维 Hann 窗，N_b x1
dR_win = c_0*f_s/(2*K_r);                      % 去斜无模糊斜距窗 (m)
dR_bin = dR_win/N_b;                           % 距离门间隔 (m)
f_eq   = (0:N_b-1).'*(B_h/(N_b-1));            % 去斜等价频偏 (Hz)
k_eq   = 2*pi*f_eq/c_0;                        % 去斜等价波束偏移 (rad/m)

% ---- 真实方位波束（本版新增） ----
theta_az = lambda_c*f_snap/(2*v_a);            % 方位向 3 dB 场波束宽度 (rad)，由快照率奈奎斯特导出
B_D      = 2*v_a*theta_az/lambda_c;            % 全波束多普勒带宽 (Hz)
L_illum  = 2*H_p*tan(theta_az/2);              % 沿航迹照射区长度 (m)
D_az     = 0.886*lambda_c/theta_az;            % 等效均匀口径方位尺寸 (m)
N_illum  = 2*floor(L_illum/dx_snap/2) + 1;     % 全驻留方位采样点数（奇数，中心=目标零多普勒）

% 单目标（本版按你的要求只用 1 个散射点）
tgt = [2.5, -5.0, 3.0, 1.0];                   % [方位向 x, 距离向 y, 高度 h, 散射幅度]
x_t = tgt(1); y_t = tgt(2); h_t = tgt(3); A_t = tgt(4);
R_t0 = sqrt(y_t^2 + (H_p-h_t)^2);              % 目标在阵列中心正下方时的斜距（不含 x 偏移）
x_ill = x_t + ((0:N_illum-1).' - (N_illum-1)/2)*dx_snap;   % 全驻留平台位置，中心对准目标零多普勒

% 三维成像网格与距离门
x_3 = linspace(-6, 6, 121);                    % 方位向 (m)
y_3 = linspace(-22, 22, 133);                  % 距离向 (m)
G   = 48;                                      % 保留的距离门数
dR_gate = -8.4 + (0:G-1)*dR_bin;               % 距离门相对参考斜距 (m)
h_gate  = -dR_gate;                            % 距离门对应的名义高度 (m)

% ---- 自洽性断言 ----
assert(numel(y_rx) == 24 && numel(y_tx) == 24, '收发阵元必须各为 24 个。');
assert(numel(unique(round(y_pc(:), 9))) == numel(y_pc), '等效相位中心出现重合，等效阵列不成立。');
assert(abs(B_D - f_snap)/f_snap < 1e-9, '方位波束宽度导出的多普勒带宽应等于快照率。');
assert(L_illum > 20*L_sar, '照射区长度应远大于 12 m 处理孔径。');
assert(N_illum >= N_s, '全驻留采样点不足以覆盖处理孔径。');

fprintf('=== 第 2 版：真实方位波束长驻留 → 12 m 子孔径提取 ===\n');
fprintf('方位 3 dB 波束宽度 theta_az = %.4f deg（由快照率奈奎斯特导出）\n', rad2deg(theta_az));
fprintf('全波束多普勒带宽 B_D = %.1f Hz，方位快照率 f_snap = %.1f Hz（比值 %.4f）\n', B_D, f_snap, B_D/f_snap);
fprintf('沿航迹照射区 L_illum = %.2f m = %.1f 倍处理孔径；等效口径 D_az = %.4f m\n', ...
    L_illum, L_illum/L_sar, D_az);
fprintf('全驻留方位采样 %d 点（间隔 %.4f mm），处理孔径 %d 点\n', N_illum, dx_snap*1e3, N_s);
fprintf('目标：[x=%.2f, y=%.2f, h=%.2f]，斜距 R_t0 = %.3f m。\n', x_t, y_t, h_t, R_t0);

%% 2. 真实回波建模：双程 sinc^2 方向图 + 球面波相位（并验证解析距离响应）
% 单程场方向图 g(theta) = sinc(D_az*sin(theta)/lambda_c)，双程回波幅度包络 env = g^2（双程功率 g^4）。
% 目标相对平台阵列中心的方位角 theta(x_p) = atan2(x_p-x_t, R_t0)（y_t 对角度影响在小孔径下可忽略）。
% 球面波斜距 R_t(x_p) = sqrt((x_p-x_t)^2 + y_t^2 + (H_p-h_t)^2)，相对参考斜距 dR_t = R_t - R_ref。
env_ill = beam_env2(x_ill, x_t, y_t, h_t, H_p, D_az, lambda_c);   % N_illum x1 双程幅度包络
dR_t    = sqrt((x_ill-x_t).^2 + y_t^2 + (H_p-h_t)^2) - R_ref;     % N_illum x1 目标相对斜距（含迁移）

% 距离压缩的解析响应 psi(delta)：加窗 Dirichlet 核（与第 1 版 range_resp 等价，闭式实现更快）
%   psi(delta) = sum_n w_t(n)*exp(+1i*2*k_eq_n*delta)/sum(w_t)
% 验证：与第 1 版直接求和对若干 delta 完全一致
d_test = [-3.1, -0.7, 0, 0.45, 2.9, 6.2];
psi_ref = range_resp(d_test, k_eq, w_t);                          % 直接求和（第 1 版实现）
psi_cls = range_psi(d_test, N_b, B_h, c_0, w_t);                  % 闭式实现
err_psi = max(abs(psi_ref - psi_cls))/max(abs(psi_ref));
assert(err_psi < 1e-10, '闭式距离响应与直接求和不一致。');
fprintf('\n[回波建模] 闭式距离响应与直接求和最大相对偏差 %.2e（一致性验证通过）\n', err_psi);

% 目标在"阵列中心-方位"两维上的距离压缩回波：S(m,g)
%   S(m,g) = A_t * env(x_p,m) * psi(dR_gate(g) - dR_t(m)) * exp(-1i*2*k_c*dR_t(m))
% 跨航迹（y）维与方位、距离维可分离（1.5 m 阵列对 5 km 斜距近似线性），单独用 A_y(y) 处理。
S_data = zeros(N_illum, G);
for g = 1:G
    S_data(:,g) = range_psi(dR_gate(g) - dR_t, N_b, B_h, c_0, w_t);
end
S_data = A_t * (S_data .* (env_ill .* exp(-1i*2*k_c*dR_t)));
S_data = add_noise(S_data, SNR_dB);            % 加噪一次，三种提取方案共用同一份带噪数据

% 图 1：真实方位波束与照射几何
figure('Name', '真实方位波束与照射几何', 'Color', 'w', 'Position', [60 60 1250 700]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on;                             % (1,1) 沿航迹-高度平面几何
patch(x_t + [-0.62 0.62 0.62 -0.62]*L_illum/2, [0 0 -1 -1]*200, ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.6, 'EdgeColor', 'none', 'HandleVisibility', 'off');
plot([x_t x_t], [H_p 0], 'k--', 'LineWidth', 1.0, 'HandleVisibility', 'off');
plot([x_ill(1) x_ill(end)], [H_p H_p], '-', 'Color', [0.10 0.35 0.70], 'LineWidth', 2);
plot(x_t, H_p, '^', 'MarkerSize', 10, 'MarkerFaceColor', [0.20 0.35 0.50], ...
    'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
plot(x_t, h_t, 'p', 'MarkerSize', 15, 'MarkerFaceColor', [0.90 0.25 0.15], ...
    'MarkerEdgeColor', 'k');
plot([x_t x_t], [0 h_t], ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
for s = [-1 1]
    plot([x_t x_t + s*L_illum/2], [H_p 0], '-', 'Color', [0.60 0.20 0.65], ...
        'LineWidth', 0.9, 'HandleVisibility', 'off');
end
xlim(x_t + [-0.62 0.62]*L_illum); ylim([-220, H_p+250]);
xlabel('方位向 x (m)'); ylabel('高度 (m)');
title(sprintf('沿航迹几何：照射区 %.0f m（处理孔径 %.0f m）', L_illum, L_sar));
text(x_t - 0.55*L_illum, 0.30*H_p, sprintf('\\theta_{az} = %.2f°', rad2deg(theta_az)));
grid on; box on;
nexttile;                                      % (1,2) 双程方向图
th_plt = linspace(-3*rad2deg(theta_az), 3*rad2deg(theta_az), 2001);
g2_plt = sinc_local(D_az*sin(deg2rad(th_plt))/lambda_c).^2;
plot(th_plt, 20*log10(g2_plt + 1e-12), 'b-', 'LineWidth', 1.3); hold on;
yline(-6, 'r--', '双程 -6 dB（单程 -3 dB）', 'LineWidth', 1.0);
xline(rad2deg(theta_az/2), 'k:', '\pm\theta_{az}/2', 'LineWidth', 1.0);
xline(-rad2deg(theta_az/2), 'k:', '', 'LineWidth', 1.0);
grid on; xlabel('相对波束中心角度 (deg)'); ylabel('双程幅度/功率 (dB)');
title('双程 sinc^2 方向图（单程场方向图 sinc）');
ylim([-40 2]);
nexttile; hold on;                             % (2,1) 驻留内的双程包络
plot(x_ill, 20*log10(env_ill + 1e-12), 'b-', 'LineWidth', 1.2);
yl = ylim;
patch(x_t + [-L_sar/2 L_sar/2 L_sar/2 -L_sar/2], ...
    [yl(1) yl(1) yl(2) yl(2)], [1 0.85 0.6], 'FaceAlpha', 0.35, 'EdgeColor', 'none', ...
    'HandleVisibility', 'off');
xline(x_t, 'r--', '零多普勒', 'LineWidth', 1.0);
grid on; xlabel('平台方位位置 x_p (m)'); ylabel('双程幅度 (dB)');
title(sprintf('驻留包络：中心 12 m 窗口（占 %.1f%%）', 100*L_sar/L_illum));
text(x_t + L_sar/2 + 0.03*L_illum, yl(1)+0.25*(yl(2)-yl(1)), '12 m', 'Color', [0.6 0.4 0]);
nexttile;                                       % (2,2) 斜距迁移
plot(x_ill, dR_t - min(dR_t), 'm-', 'LineWidth', 1.2); hold on;
xline(x_t, 'r--', '零多普勒', 'LineWidth', 1.0);
grid on; xlabel('平台方位位置 x_p (m)'); ylabel('相对斜距变化 (m)');
title(sprintf('目标斜距迁移：全长 %.2f m（%.0f 个距离门）', ...
    max(dR_t)-min(dR_t), (max(dR_t)-min(dR_t))/dR_bin));

%% 3. 长驻留 → 12 m 子孔径提取：两种算法 + 全长参考，并用方位 BP 成像
% 提取窗 w_extract（N_illum x1）：
%   方案 1：w1 在中心 L_sar 段为 Hann 窗，其余为 0（先中心截断、再加 Hann）；
%   方案 2：w2 在等间隔抽取的 769 个位置为 1，其余为 0（矩形，不做截断/加窗）；
%   参考：w_full 全为 1（仅受波束包络加权）。
ci = (N_illum+1)/2;                            % 目标零多普勒对应的中心索引
half = floor(N_s/2);                           % 384（N_s=769 为奇数，中心两侧各 384 点）
idx1 = (ci-half):(ci+half);                    % 中心 L_sar 内 769 个采样索引
assert(numel(idx1) == N_s, '中心截取点数应为 769。');
w1 = zeros(N_illum, 1); w1(idx1) = hann_local(N_s);
idx2 = unique(round(linspace(1, N_illum, N_s))).';    % 全长等间隔抽取到 769 点
w2 = zeros(N_illum, 1); w2(idx2) = 1;
w_full = ones(N_illum, 1);
fprintf('\n[子孔径提取]\n');
fprintf('  方案 1：中心 12 m + Hann 窗，取 %d 点，方位跨度 %.3f m\n', numel(idx1), ...
    x_ill(idx1(end))-x_ill(idx1(1)));
fprintf('  方案 2：全长等间隔抽取 %d 点，方位跨度 %.3f m，平均间隔 %.4f m\n', numel(idx2), ...
    x_ill(idx2(end))-x_ill(idx2(1)), mean(diff(x_ill(idx2))));
fprintf('  参考  ：全长 %d 点，方位跨度 %.3f m\n', N_illum, x_ill(end)-x_ill(1));

% 方位 BP（后向投影）：对每个方位栅格 x、每个距离门 g，沿驻留相干累加
%   I_BP(x,g) = sum_m w_extract(m) * S(m, g(x,g,m)) * exp(+1i*2*k_c*(R_vox(x,h_g,m)-R_ref))
% 其中 R_vox = sqrt((x_p-x)^2 + y_t^2 + (H_p-h_g)^2)，g(x,g,m) 取最近距离门。
% 目标斜距迁移由逐点的精确相位自动补偿（无需 RCMC），这正是长驻留必须用 BP 的原因。
x_3 = x_3(:);
I_full = bp_image(x_3, (1:N_illum).', w_full, S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G);
I_a1   = bp_image(x_3, idx1.',       w1,     S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G);
I_a1r  = bp_image(x_3, idx1.', double(w1 > 0), S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G);
I_a2   = bp_image(x_3, idx2,         w2,     S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G);
fprintf('  BP 完成：全长参考 / 方案 1(Hann) / 方案 1(矩形) / 方案 2(抽取)\n');

%% 4. 跨航迹压缩与三维合成
% 跨航迹（MIMO 虚拟阵）与方位、距离可分离，故用 A_y(y) 与 I_BP(x,g) 的外积得三维像。
v_t = y_t/sqrt((H_p-h_t)^2 + y_t^2);           % 目标跨航迹方向余弦
w_y = 0.5 - 0.5*cos(2*pi*(y_v-min(y_v))/(max(y_v)-min(y_v)));   % 跨航迹按位置 Hann 窗
A_y = zeros(numel(y_3), 1);
for iy = 1:numel(y_3)
    A_y(iy) = (w_y.' * exp(1i*2*k_c*y_v*(y_3(iy)/R_ref - v_t)))/sum(w_y);
end
y_3 = y_3(:);

% 跨航迹 -3 dB 宽度（用于剖面标题与摘要）
ay_c = abs(A_y)/max(abs(A_y));
iy3 = find(ay_c >= 10^(-3/20));
w3_y = y_3(iy3(end)) - y_3(iy3(1));

% 目标距离门：igt 用于 bp_profile（原始 dR_gate 顺序），ih_t 用于翻转后的高度轴
[~, igt] = min(abs(-dR_gate - h_t));

% 三维像（复数），并把高度轴翻转为递增
cube_full = build_cube(I_full, A_y);
cube_a1   = build_cube(I_a1,   A_y);
cube_a2   = build_cube(I_a2,   A_y);
h_gate = flip(h_gate);                         % 高度轴递增
[~, ih_t] = min(abs(h_gate - h_t));            % 递增高度轴下的目标索引（三维像用）

% 目标定位验证（方案 1）
db_a1 = db_norm(cube_a1, -60);
mx = abs(x_3-x_t) <= 2*(x_3(2)-x_3(1));
my = abs(y_3-y_t) <= 2*(y_3(2)-y_3(1));
mh = abs(h_gate-h_t) <= 2*dR_bin;
assert(max(max(max(db_a1(mx,my,mh)))) > -3, '方案 1 未在目标处聚焦。');
[~, li] = max(reshape(db_a1(mx,my,mh), [], 1));
[ix, iy, ih] = ind2sub([sum(mx) sum(my) sum(mh)], li);
xs = x_3(mx); ys = y_3(my); hs = h_gate(mh);
err_a1 = [abs(xs(ix)-x_t), abs(ys(iy)-y_t), abs(hs(ih)-h_t)];
assert(all(err_a1 <= 2*max([x_3(2)-x_3(1), y_3(2)-y_3(1), dR_bin])), '方案 1 三维定位误差过大。');
fprintf('\n[三维合成] 方案 1 定位误差：x %.3f m，y %.3f m，h %.4f m（目标 %.1f/%.1f/%.1f）\n', ...
    err_a1(1), err_a1(2), err_a1(3), x_t, y_t, h_t);

%% 5. 方位点扩展函数：分辨率、旁瓣与栅瓣对比
% 在目标所在距离门处，沿方位做精细 BP 剖面（不同尺度）
ig = igt;
xg_full = x_t + linspace(-0.30, 0.30, 601).';  % 全长参考主瓣 ~2 cm，细网格
xg_a1   = x_t + linspace(-2.0, 2.0, 801).';    % 方案 1 主瓣 ~1 m
xg_a2   = x_t + linspace(-30, 30, 1201).';     % 方案 2 栅瓣 ~±11.6 m，宽网格

p_full = bp_profile(xg_full, (1:N_illum).', w_full, S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig);
p_a1   = bp_profile(xg_a1,   idx1.',       w1,     S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig);
p_a1r  = bp_profile(xg_a1,   idx1.',       double(w1 > 0), S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig);
p_a2   = bp_profile(xg_a2,   idx2,         w2,     S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig);

db_full = db_norm(p_full, -60); db_a1 = db_norm(p_a1, -60);
db_a1r  = db_norm(p_a1r,  -60); db_a2 = db_norm(p_a2, -60);

[w3_full, pslr_full, islr_full] = psf_metrics(db_full, xg_full);
[w3_a1,   pslr_a1,   islr_a1]   = psf_metrics(db_a1,   xg_a1);
[w3_a1r,  pslr_a1r,  islr_a1r]  = psf_metrics(db_a1r,  xg_a1);
[w3_a2,   pslr_a2,   islr_a2]   = psf_metrics(db_a2,   xg_a2);
rho_x_nom = lambda_c*H_p/(2*L_sar);            % 12 m 孔径名义方位分辨率 (m)
rho_x_full = lambda_c*H_p/(2*L_illum);         % 全长孔径名义方位分辨率 (m)

% 方案 2 的栅瓣位置理论值：均匀抽取间隔 d 对应栅瓣在 x = ± lambda_c*H_p/(2*d)*k
gl_spacing = lambda_c*H_p/(2*mean(diff(x_ill(idx2))));
fprintf('\n[方位 PSF 对比]\n');
fprintf('  名义分辨率：12 m 孔径 %.4f m；全长 %.4f m\n', rho_x_nom, rho_x_full);
fprintf('  全长参考  ：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB\n', w3_full, pslr_full, islr_full);
fprintf('  方案 1(Hann)：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB（Hann 展宽 %.2f）\n', ...
    w3_a1, pslr_a1, islr_a1, w3_a1/rho_x_nom);
fprintf('  方案 1(矩形)：-3 dB 宽 %.4f m，PSLR %.1f dB，ISLR %.1f dB\n', w3_a1r, pslr_a1r, islr_a1r);
fprintf('  方案 2(抽取)：-3 dB 主瓣 %.4f m，PSLR %.1f dB，ISLR %.1f dB；栅瓣间距理论值 %.2f m\n', ...
    w3_a2, pslr_a2, islr_a2, gl_spacing);

% 断言：关键结论
assert(w3_full < 0.10, '全长孔径方位主瓣应远小于 0.1 m。');
assert(w3_a1 > 0.75 && w3_a1 < 1.20, '方案 1 的 -3 dB 方位宽度应在 0.75~1.20 m 内。');
assert(pslr_a1 < -25, '方案 1 加 Hann 后 PSLR 应低于 -25 dB。');
assert(pslr_a1r > -20, '方案 1 矩形窗 PSLR 应明显高于 Hann。');
assert(gl_spacing > 10 && gl_spacing < 13, '栅瓣间距理论值应在 10~13 m 内。');

% 图 2：方位 PSF 对比
figure('Name', '方位点扩展函数对比', 'Color', 'w', 'Position', [60 60 1450 430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(xg_full-x_t, max(db_full, -60), 'Color', [0.55 0.55 0.55], 'LineWidth', 1.4); hold on;
plot(xg_a1-x_t, max(db_a1, -60), 'b-', 'LineWidth', 1.3);
yline(-3, 'r--', '-3 dB', 'LineWidth', 1.0); grid on;
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)'); ylim([-60 2]);
title(sprintf('全长 vs 方案 1（细看主瓣）：全长 %.3f m / 方案 1 %.2f m', w3_full, w3_a1));
legend('全长参考', '方案 1（12 m + Hann）', 'Location', 'best');
nexttile;
plot(xg_a1-x_t, max(db_a1r, -60), 'Color', [0.85 0.55 0.10], 'LineWidth', 1.3); hold on;
plot(xg_a1-x_t, max(db_a1, -60), 'b-', 'LineWidth', 1.3);
yline(-3, 'r--', '-3 dB', 'LineWidth', 1.0); grid on;
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)'); ylim([-60 2]);
title(sprintf('方案 1 加窗对比：Hann PSLR %.0f dB / 矩形 %.0f dB', pslr_a1, pslr_a1r));
legend('矩形窗', 'Hann 窗', 'Location', 'best');
nexttile;
plot(xg_a2-x_t, max(db_a2, -60), 'm-', 'LineWidth', 1.2); hold on;
yline(-3, 'r--', '-3 dB', 'LineWidth', 1.0); grid on;
for k = 1:floor(30/gl_spacing)
    xline(k*gl_spacing, 'k:', 'LineWidth', 0.7, 'HandleVisibility', 'off');
    xline(-k*gl_spacing, 'k:', 'LineWidth', 0.7, 'HandleVisibility', 'off');
end
xlabel('方位偏移 (m)'); ylabel('归一化幅度 (dB)'); ylim([-60 2]);
title(sprintf('方案 2（全长抽取 769 点）：栅瓣间距 %.2f m', gl_spacing));

% 图 3：三维点云（方案 1，设计孔径）
plot_pointcloud(cube_a1, x_3, y_3, h_gate, tgt, '方案 1：中心 12 m + Hann 窗', ...
    sprintf('三维点云（方案 1；-10 dB 以上）'));

% 图 4：方案 1 的三方向剖面
[~, ix_t] = min(abs(x_3-x_t));
[~, iy_t] = min(abs(y_3-y_t));
px = 20*log10(abs(squeeze(cube_a1(:,iy_t,ih_t)))/max(abs(cube_a1(:))));
py = 20*log10(abs(squeeze(cube_a1(ix_t,:,ih_t)))/max(abs(cube_a1(:))));
ph = 20*log10(abs(squeeze(cube_a1(ix_t,iy_t,:)))/max(abs(cube_a1(:))));
figure('Name', '方案 1 三方向剖面', 'Color', 'w', 'Position', [60 80 1450 420]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(x_3, max(px,-40), 'b-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('方位向 x (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('方位维（-3 dB %.2f m）', w3_a1));
nexttile; plot(y_3, max(py,-40), 'm-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('距离向 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('跨航迹维（-3 dB %.2f m）', w3_y));
nexttile; plot(h_gate, max(ph,-40), 'Color', [0.10 0.60 0.25], 'LineWidth', 1.3); hold on;
yline(-3, 'r--', '-3 dB'); grid on; xlabel('高度 h (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('高度维（理论 %.3f m）', rho_h));

% 图 5：方案 1 vs 方案 2 的 x-y 像（宽方位范围，显示方案 2 的栅瓣/虚假目标）
% 三维体在 x 方向只取 [-6,6] m，栅瓣（2.5±11.6 m）落在网格外，故这里用宽方位剖面合成 x-y 像。
xg_wide = x_t + linspace(-30, 30, 1201).';
p_a1w = bp_profile(xg_wide, idx1.', w1, S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig);
I_xy_a1 = abs(p_a1w) * abs(A_y).';
I_xy_a2 = abs(p_a2)  * abs(A_y).';
I_xy_a1 = 20*log10(I_xy_a1/max(I_xy_a1(:)) + 1e-9);
I_xy_a2 = 20*log10(I_xy_a2/max(I_xy_a2(:)) + 1e-9);
figure('Name', '子孔径提取方式对比（x-y 像）', 'Color', 'w', 'Position', [60 60 1150 480]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; imagesc(xg_wide, y_3, I_xy_a1.', [-40 0]); axis xy; colorbar;
xlabel('方位向 x (m)'); ylabel('距离向 y (m)'); title('方案 1：中心 12 m + Hann（单峰）');
nexttile; imagesc(xg_wide, y_3, I_xy_a2.', [-40 0]); axis xy; colorbar;
xlabel('方位向 x (m)'); ylabel('距离向 y (m)');
title(sprintf('方案 2：全长抽取（栅瓣 %.1f m 间距）', gl_spacing));
colormap(turbo);

%% 6. 保存数值结果与参数摘要
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir); script_dir = pwd; end
out_dir = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v2');
if ~exist(out_dir, 'dir'); mkdir(out_dir); end

save(fullfile(out_dir, '第二版_长驻留子孔径提取结果.mat'), ...
    'cube_full', 'cube_a1', 'cube_a2', 'x_3', 'y_3', 'h_gate', 'tgt', ...
    'p_full', 'p_a1', 'p_a1r', 'p_a2', 'xg_full', 'xg_a1', 'xg_a2', ...
    'w3_full', 'w3_a1', 'w3_a1r', 'w3_a2', 'pslr_full', 'pslr_a1', 'pslr_a1r', 'pslr_a2', ...
    'islr_full', 'islr_a1', 'islr_a1r', 'islr_a2', 'gl_spacing', 'w3_y', ...
    'theta_az', 'L_illum', 'L_sar', 'N_illum', 'N_s', 'env_ill', 'dR_t', 'x_ill', '-v7.3');

fid = fopen(fullfile(out_dir, '第二版_参数与结论摘要.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, 'W 波段下视稀疏 MIMO-SAR 三维成像仿真（第 2 版：真实方位波束长驻留 -> 12 m 子孔径提取）\n');
fprintf(fid, '坐标约定：x 方位向（沿航迹，SAR 孔径）、y 距离向（跨航迹，MIMO 阵元方向）、h 高度向\n');
fprintf(fid, '本版新增：方位向真实波束宽度、双程 sinc^2 方向图包络、球面波斜距与方位 BP、子孔径提取\n');
fprintf(fid, '方位 3 dB 波束宽度 theta_az = %.4f deg（由快照率奈奎斯特导出）\n', rad2deg(theta_az));
fprintf(fid, '全波束多普勒带宽 B_D = %.1f Hz，方位快照率 f_snap = %.1f Hz\n', B_D, f_snap);
fprintf(fid, '沿航迹照射区 L_illum = %.2f m = %.1f 倍处理孔径 L_sar = %.1f m\n', L_illum, L_illum/L_sar, L_sar);
fprintf(fid, '全驻留方位采样 %d 点（间隔 %.4f mm）；处理孔径 %d 点\n', N_illum, dx_snap*1e3, N_s);
fprintf(fid, '目标真值：[x=%.2f, y=%.2f, h=%.2f] m，散射幅度 %.2f\n', x_t, y_t, h_t, A_t);
fprintf(fid, '方案 1 定位误差：[x=%.3f, y=%.3f, h=%.4f] m\n', err_a1);
fprintf(fid, '名义方位分辨率：12 m 孔径 %.4f m，全长 %.4f m\n', rho_x_nom, rho_x_full);
fprintf(fid, '实测方位 -3 dB 宽度：全长 %.4f m，方案 1(Hann) %.4f m，方案 1(矩形) %.4f m，方案 2(抽取) %.4f m\n', ...
    w3_full, w3_a1, w3_a1r, w3_a2);
fprintf(fid, '实测跨航迹 -3 dB 宽度：%.3f m\n', w3_y);
fprintf(fid, '方位 PSLR：全长 %.1f dB，方案 1(Hann) %.1f dB，方案 1(矩形) %.1f dB，方案 2(抽取) %.1f dB\n', ...
    pslr_full, pslr_a1, pslr_a1r, pslr_a2);
fprintf(fid, '方位 ISLR：全长 %.1f dB，方案 1(Hann) %.1f dB，方案 1(矩形) %.1f dB，方案 2(抽取) %.1f dB\n', ...
    islr_full, islr_a1, islr_a1r, islr_a2);
fprintf(fid, '方案 2 栅瓣间距理论值 = lambda_c*H_p/(2*d) = %.3f m（d = %.4f m）\n', gl_spacing, mean(diff(x_ill(idx2))));
fprintf(fid, '结论：从 %.0f m 长驻留中取出 12 m 处理孔径后，方位分辨率 %.2f m、PSLR %.0f dB，满足指标；\n', L_illum, w3_a1, pslr_a1);
fprintf(fid, '      若用全长驻留，方位主瓣可细到 %.3f m，但旁瓣/信噪比与数据量代价大；\n', w3_full);
fprintf(fid, '      若用全长等间隔抽取 769 点，会因欠采样产生 %.2f m 间隔的栅瓣（虚假目标）。\n', gl_spacing);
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

function g2 = beam_env2(x_p, x_t, y_t, h_t, H_p, D_az, lambda_c)
%BEAM_ENV2 双程回波幅度包络（单程场方向图 sinc 的平方）。
%   theta = atan2(x_p-x_t, R0)，R0 为目标到阵列中心的斜距（y_t 对角度影响可略）。
    R0 = sqrt((H_p-h_t)^2 + y_t^2);
    th = atan2(x_p - x_t, R0);
    g2 = sinc_local(D_az*sin(th)/lambda_c).^2;
end

function y = sinc_local(x)
%SINC_LOCAL 归一化 sinc：sin(pi*x)/(pi*x)，x=0 时为 1（避免依赖 Signal Processing Toolbox）。
    y = ones(size(x));
    nz = (x ~= 0);
    y(nz) = sin(pi*x(nz))./(pi*x(nz));
end

function psi = range_psi(delta, N_b, B_h, c_0, w_t)
%RANGE_PSI 去斜距离压缩解析响应的闭式实现（Hann 加权 Dirichlet 核）。
    beta = 2*pi*B_h/((N_b-1)*c_0);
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

function Im = bp_image(x_grid, idx, w_ext, S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G)
%BP_IMAGE 方位 BP：对每个方位栅格与距离门，沿驻留相干累加。
%   Im(x,g) = sum_m w_ext(m)*S(m,g(x,g,m))*exp(1i*2*k_c*(R_vox-R_ref))
    x_grid = x_grid(:); idx = idx(:);
    Nm = numel(idx); xm = x_ill(idx); Sm = S_data(idx, :); we = w_ext(idx);
    Im = zeros(numel(x_grid), G);
    for ig = 1:G
        hh = -dR_gate(ig);
        dR_vox = sqrt((x_grid.' - xm).^2 + y_t^2 + (H_p - hh)^2) - R_ref;   % Nx x Nm
        gi = round((dR_vox - dR_gate(1))/dR_bin) + 1;
        valid = (gi >= 1) & (gi <= G);
        gic = min(max(gi, 1), G);
        lin = (1:Nm) + (gic - 1)*Nm;                                       % Nx x Nm
        c = we.' .* Sm(lin) .* exp(1i*2*k_c*dR_vox);
        c(~valid) = 0;
        Im(:, ig) = sum(c, 2);
    end
end

function p = bp_profile(x_grid, idx, w_ext, S_data, x_ill, dR_gate, dR_bin, H_p, R_ref, y_t, k_c, G, ig)
%BP_PROFILE 只对一个距离门做方位 BP 剖面（分块以控制内存）。
    x_grid = x_grid(:); Nx = numel(x_grid); idx = idx(:);
    Nm = numel(idx); xm = x_ill(idx); Sm = S_data(idx, :); we = w_ext(idx);
    hh = -dR_gate(ig); p = zeros(Nx, 1); CH = 64;
    for s = 1:CH:Nx
        e = min(s+CH-1, Nx);
        dR_vox = sqrt((x_grid(s:e).' - xm).^2 + y_t^2 + (H_p - hh)^2) - R_ref;
        gi = round((dR_vox - dR_gate(1))/dR_bin) + 1;
        valid = (gi >= 1) & (gi <= G);
        gic = min(max(gi, 1), G);
        lin = (1:Nm) + (gic - 1)*Nm;
        c = we.' .* Sm(lin) .* exp(1i*2*k_c*dR_vox);
        c(~valid) = 0;
        p(s:e) = sum(c, 2);
    end
end

function cube = build_cube(I_bp, A_y)
%BUILD_CUBE 由方位-距离 BP 像 I_bp(x,g) 与跨航迹响应 A_y(y) 的外积得三维像，高度轴翻转为递增。
    [Nx, G] = size(I_bp);
    cube = zeros(Nx, numel(A_y), G);
    for ig = 1:G
        cube(:, :, ig) = I_bp(:, ig) * A_y.';
    end
    cube = flip(cube, 3);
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

function y = db_norm(x, floor_dB)
%DBNORM 按峰值归一化的幅度 dB，并限制显示动态范围。
    a = abs(x); peak = max(a(:));
    if peak <= eps; peak = 1; end
    y = max(20*log10(max(a/peak, 1e-12)), floor_dB);
end

function plot_pointcloud(cube, x_3, y_3, h_gate, tgt, name, ttl)
%PLOT_POINTCLOUD 绘制高于 -10 dB 的三维点云。
    db = db_norm(cube, -50); lvl = -10; mask = db >= lvl;
    [X3, Y3, H3] = ndgrid(x_3, y_3, h_gate(:));
    xp = X3(mask); yp = Y3(mask); hp = H3(mask); ap = db(mask);
    sz = 8 + 16*(ap-lvl)/(-lvl);
    figure('Name', name, 'Color', 'w', 'Position', [60 60 1180 780]);
    hold on;
    h_cl = scatter3(xp, yp, hp, sz, hp, 'filled', 'MarkerFaceAlpha', 0.6, ...
        'DisplayName', sprintf('重建点云（%d dB 以上）', lvl));
    plot3(tgt(1)*[1 1], tgt(2)*[1 1], [0 tgt(3)], '--', 'Color', [0.35 0.35 0.35], ...
        'LineWidth', 1, 'HandleVisibility', 'off');
    h_tgt = plot3(tgt(1), tgt(2), tgt(3), 'p', 'MarkerSize', 18, 'MarkerFaceColor', 'w', ...
        'MarkerEdgeColor', 'k', 'LineWidth', 1.2, 'DisplayName', '真实目标');
    xlabel('方位向 x (m)'); ylabel('距离向 y (m)'); zlabel('高度 h (m)');
    title(ttl); colormap turbo; view(-38, 24); grid on; box on;
    colorbar; legend([h_cl h_tgt], 'Location', 'northeastoutside');
end
