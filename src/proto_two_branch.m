%% 两叉架构原型：少求和（Hann 窗）+ 分叉（再求和得粗图 / 二次合成孔径得细图）
% 【一次性原型 · 非生产代码】在我们项目参数上验证主任的方案，并产出设计表。
% 方位维是本次的新链路；距离维与跨航迹维沿用 v4 已验证的可分离模型。
% 回答：给定 (求和窗 W, 取样步长 Δ)，相位保不保、粗图多粗、细图多细、压缩多少、混不混叠。
% 坐标（AMCS）：x 跨航迹/阵列、y 方位向/沿航迹、z 距离向/斜距（向下为正）。
% 运行：cd('<项目根>/src'); proto_two_branch;
clear; clc; close all;
rng(20261010, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');

%% 1. 参数与三维系统模型
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
B_r      = 150e6;                          % LFM 调频带宽 (Hz)，决定距离向分辨率
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿方位向 y 的速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
T_snap   = N_slot/f_prf;                   % 快照时长 (s)
f_snap   = 1/T_snap;                       % 方位快照率 (Hz)
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p - 3.0, 1.0];    % 目标 [x 跨航迹, y 方位向, z 距离向, 幅度]
x_t      = tgt(1); y_t = tgt(2); z_t = tgt(3);
R_0      = sqrt(x_t^2 + z_t^2);            % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留采样点数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 (m)
SNR_dB   = 30;                             % 归一化回波信噪比 (dB)

% 收发阵列（跨航迹 x，沿用 v4）
d_rx = 0.060;                              % 接收阵元间距 (m)
x_rx = (0:23).'*d_rx;                      % 接收阵元跨航迹位置 (m)
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015 0.030 0.045 0.060 1.325 1.340 1.355 1.370 ...
         1.390 1.405 1.420 1.435 1.455 1.470 1.485 1.500].';
x_v  = (x_tx + x_rx.')/2; x_v = x_v(:);    % 576 个虚拟相位中心跨航迹位置 (m)

% 待扫的 (W, Δ)：前四组 W = 2Δ（满足抗混叠），后两组故意违反
W_scan = [0.5  1    2    4    0.5  0.5];
D_scan = [0.25 0.5  1    2    0.5  1.0];
y_ref  = (-0.30:0.001:0.30).';             % 聚焦参考细网格 (m)
y_g    = (-20:0.02:20).';                  % 粗图 / 细图测量网格 (m)
y_p    = (-8:0.02:8).';                    % 绘图网格 (m)

assert(mod(N_illum,2) == 1, '驻留点数应为奇数。');
fprintf('=== 两叉架构原型（少求和 + 分叉）===\n');
fprintf('lambda_c = %.4f mm，R_0 = %.3f m，L_e = %.3f m，原始间隔 %.4f mm\n', ...
    lambda_c*1e3, R_0, L_e, dy_snap*1e3);
fprintf('全驻留 %.2f m（%d 快照）；距离维与跨航迹维沿用 v4 已验证模型\n', L_illum, N_illum);

% 绘图：AMCS 三维系统模型（目标横向偏移放大显示；非等比示意）
K_zoom = 60;                               % 目标横向偏移放大倍数
p_tgt  = [x_t*K_zoom, y_t*K_zoom, z_t];    % 目标位置 [x,y,z] (m)，横向放大显示
L_ico  = 0.020 * H_p;                      % 飞机图标长度尺度 (m)
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;   % 机头由 +x 旋到 +y（航向）
figure('Name', 'AMCS 三维系统模型（两叉架构）', 'Color', 'w', 'Position', [80,80,1180,780]);
hold on;
patch([p_tgt(1)-45, p_tgt(1)+45, p_tgt(1)+45, p_tgt(1)-45], ...
      [-L_illum/2, -L_illum/2, L_illum/2, L_illum/2], H_p*[1,1,1,1], ...
      [0.85,0.91,0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
h_path = plot3(zeros(2,1), [-L_illum/2; L_illum/2], [0; 0], '-', ...
    'Color', [0.10,0.35,0.70], 'LineWidth', 1.8);
quiver3(0, L_illum/5, 0, 0, L_illum/9, 0, 0, 'Color', [0.10,0.35,0.70], ...
    'LineWidth', 2, 'MaxHeadSize', 0.8, 'HandleVisibility', 'off');
h_jet = patch('Vertices', V_jet, 'Faces', F_jet, 'FaceColor', [0.20,0.35,0.50], ...
    'EdgeColor', [0.10,0.15,0.20]);
h_tgt = plot3(p_tgt(1), p_tgt(2), p_tgt(3), 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.90,0.25,0.15], 'MarkerEdgeColor', 'k');
h_los = plot3([0, p_tgt(1)], [0, p_tgt(2)], [0, p_tgt(3)], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.6);
h_aux = plot3([0,0,0], [0,0,-L_illum/6], [0,H_p,H_p], '--', ...
    'Color', [0.35,0.35,0.35], 'LineWidth', 1.2);
h_wn  = plot3([0 0], y_t + [-0.25, 0.25], [0 0], '-', 'Color', [0.60,0.20,0.65], 'LineWidth', 4.0);
plot3(0, 0, 0, '^', 'MarkerSize', 10, 'MarkerFaceColor', [0.20,0.35,0.50], ...
    'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
text(0, -L_illum/2+40, 500, '飞机（图标放大）');
text(0, L_illum/4, 700, '航向 v_a');
text(p_tgt(1)+10, p_tgt(2), p_tgt(3), '目标（横向偏移放大 60 倍）');
text(0, L_illum/8, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
text(p_tgt(1)/2, p_tgt(2)/2, H_p/2-400, sprintf('R_0 = %.2f km', R_0/1e3));
xlabel('x：跨航迹 / MIMO 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向 / 斜距（向下为正）(m)');
title('AMCS 三维系统模型：机上少求和（W=0.5 m）→ 分叉 → 粗图 + 细图');
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_wn], ...
    {'飞机', '航线', '目标', '斜距视线', '高度/地距辅助线', '求和窗口 W（示意）'}, ...
    'Location', 'northeastoutside');
axis equal; view(35, 44); set(gca, 'ZDir', 'reverse'); grid on; box on;

%% 2. 方位一维回波（解析：双程 sinc^2 包络 + 球面波相位；含噪）
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;   % 平台相对目标的方位位置 (m)
s_az  = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c); % 无噪方位回波
sig_n = 10^(-SNR_dB/20);                             % 每样点噪声标准差
s_az  = s_az + sig_n*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);
assert(all(isfinite(s_az)), '方位回波应有限。');
p_ref = bp_az(s_az, y_ill, y_ref, R_0, k_c);         % 无窗全驻留聚焦参考
w_ref = width_3dB(y_ref, p_ref);                     % 参考分辨率 (m)
assert(w_ref < 0.05, '无窗全驻留应达到聚焦分辨率。');
fprintf('\n[参考] 无窗全驻留聚焦 -3 dB = %.4f m（理论 R*lambda/(2*L_illum) = %.4f m）\n', ...
    w_ref, R_0*lambda_c/(2*L_illum));

%% 3-5. 扫 (W, Δ)：机上少求和 → 分叉（粗支路再求和 / 细支路二次合成孔径）
nW = numel(W_scan);
phi_edge = zeros(nW,1);      % ① 窗口边缘双程相位 (rad)
w_coarse = NaN(nW,1);        % ② 粗图 -3 dB 宽度 (m)
w_fine   = NaN(nW,1);        % ③ 细图 -3 dB 宽度 (m)
c_prof   = cell(nW,1);       % 粗图剖面（绘图用）
f_prof   = cell(nW,1);       % 细图剖面（绘图用）
for k = 1:nW
    W_k = W_scan(k); D_k = D_scan(k);
    n_win = 2*round(W_k/2/dy_snap) + 1;              % 求和窗内采样点数（奇数）
    n_stp = round(D_k/dy_snap);                      % 抽取步长（采样点数）
    w_win = window_fn("hann", n_win);                % 求和窗（Hann，归一化到单位直流增益）
    half  = (n_win-1)/2;

    % 机上：加窗滑动求和 C(k) = conv(s, w)(k+half+1)，再按 Δ 抽取
    cfull = conv(s_az, w_win/sum(w_win));            % 加窗滑动求和（全速率）
    kk    = (half+1):n_stp:(N_illum-half);           % 窗口中心索引（按 Δ 抽取）
    C     = cfull(kk + half);                        % 存下的数据（复数）
    y_c   = y_ill(kk);
    phi_edge(k) = pi*W_k^2/(2*R_0*lambda_c);         % ① 边缘双程相位 (rad)

    % ---- 粗支路：对存下的数据再求和，使总有效窗 ≈ L_e（受非聚焦判据约束）----
    L_eff = max(0, L_e - W_k);                       % 再求和长度：补足到 L_e（m）
    n_c = max(1, 2*round(L_eff/2/D_k) + 1);          % 再求和窗内粗样点数（奇数）
    hc  = (n_c-1)/2;
    csc = [0; cumsum(C)];
    kc  = (hc+1):(numel(C)-hc);
    C_co = csc(kc+hc+1) - csc(kc-hc);                % 粗图数据（再求和）
    y_co = y_c(kc);
    w_coarse(k) = width_3dB(y_co, C_co);
    c_prof{k} = interp1(y_co, 20*log10(abs(C_co)/max(abs(C_co)) + 1e-12), y_p, 'linear', -60);

    % ---- 细支路：对存下的数据做二次合成孔径（逐点补偿球面波曲率）----
    p_fi = bp_az(C, y_c, y_g, R_0, k_c);
    w_fine(k) = width_3dB(y_g, p_fi);
    f_prof{k} = 20*log10(abs(p_fi)/max(abs(p_fi)) + 1e-12);

    fprintf(['\n[W=%.2f m, Δ=%.2f m, Hann] ① 边缘相位 pi/%-4.0f | ② 粗图 %7.3f m | ' ...
             '③ 细图 %7.4f m | ④ 压缩 %4.0fx'], W_k, D_k, pi/phi_edge(k), ...
        w_coarse(k), w_fine(k), D_k/dy_snap);
    if D_k >= W_k
        fprintf('  <- 违反抗混叠 (W < 2Δ)');
    end
    fprintf('\n');
end

%% 6. 窗型对照：同一 (W, Δ) 下 矩形 vs Hann
k0 = 1;                                              % 取 (0.5, 0.25) 做对照
n_win0 = 2*round(W_scan(k0)/2/dy_snap) + 1;
n_stp0 = round(D_scan(k0)/dy_snap);
half0  = (n_win0-1)/2;
cfull_r = conv(s_az, window_fn("rect", n_win0)/n_win0);
kk0 = (half0+1):n_stp0:(N_illum-half0);
Cr  = cfull_r(kk0 + half0); y_cr = y_ill(kk0);
w_fine_rect = width_3dB(y_g, bp_az(Cr, y_cr, y_g, R_0, k_c));
fprintf('\n[窗型对照 W=%.2f m, Δ=%.2f m] 矩形窗细图 %.4f m  vs  Hann 窗细图 %.4f m（差 %.1f 倍）\n', ...
    W_scan(k0), D_scan(k0), w_fine_rect, w_fine(k0), w_fine_rect/w_fine(k0));

%% 7. 三维合成检查：跨航迹维不受方位链影响（距离维沿用 v4）
w_x  = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));   % 跨航迹 Hann 窗
x_3  = linspace(-22, 22, 133).';                     % 跨航迹输出网格 (m)
v_x  = x_t/R_0;                                      % 目标跨航迹方向余弦
A_x  = zeros(numel(x_3),1);
for ix = 1:numel(x_3)
    A_x(ix) = (w_x.' * exp(1i*2*k_c*x_v*(x_3(ix)/R_0 - v_x)))/sum(w_x);
end
w3_x = width_3dB(x_3, A_x);                          % 跨航迹 -3 dB 宽度 (m)
fprintf('\n[三维合成检查] 跨航迹 -3 dB = %.3f m（v4 实测 7.333 m）；距离维沿用 v4（实测 0.267 m）\n', w3_x);
fprintf('  方位链只改方位维；跨航迹与距离维沿用 v4，故三维定位误差由方位维主导。\n');

% 绘图：不同窗口下的粗图 / 细图剖面对照
figure('Name', '两叉架构：粗图与细图', 'Color', 'w', 'Position', [80,80,1020,420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cmap = lines(nW);
nexttile;
for k = 1:nW
    plot(y_p, c_prof{k}, '-', 'Color', cmap(k,:), 'LineWidth', 1.3); hold on;
end
yline(-3, 'k:', '-3 dB'); grid on; ylim([-45 2]);
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title('② 粗图（再求和到 L_e）');
legend(compose('W=%.2f m', W_scan), 'Location', 'southwest', 'FontSize', 8);
nexttile;
for k = 1:nW
    plot(y_g, f_prof{k}, '-', 'Color', cmap(k,:), 'LineWidth', 1.3); hold on;
end
yline(-3, 'k:', '-3 dB'); grid on; ylim([-45 2]);
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title('③ 细图（二次合成孔径）');
legend(arrayfun(@(a,b) sprintf('W=%.2f/\x0394=%.2f', a, b), W_scan, D_scan, 'UniformOutput', false), ...
    'Location', 'southwest', 'FontSize', 8);

% 绘图：① 相位门限 与 ③ 细图 vs Δ
figure('Name', '相位门限与细图', 'Color', 'w', 'Position', [80,80,980,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
bar(1:nW, phi_edge/pi, 0.6, 'FaceColor', [0.85,0.55,0.10]); hold on;
yline(0.5, 'r--', '门限 \pi/2', 'LineWidth', 1.3); grid on;
set(gca, 'XTick', 1:nW, 'XTickLabel', compose('%.2f/%.2f', [W_scan; D_scan]));
xlabel('W / Δ (m)'); ylabel('边缘双程相位 / \pi');
title('① 相位是否保住（W ≤ L_e）');
nexttile;
plot(D_scan, w_fine, 'o-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.10,0.35,0.70]); hold on;
plot(D_scan, D_scan, 'k--', 'LineWidth', 1.0); grid on;
xlabel('取样步长 \Delta (m)'); ylabel('细图 -3 dB 宽度 (m)');
title('③ 细图 ≈ Δ（Nyquist 下限）'); legend('实测', '\rho = \Delta', 'Location', 'northwest');

%% 8. 设计表与结论
fprintf('\n=== 设计表（lambda=%.4f mm，R=%.0f m，L_e=%.3f m，原始间隔 %.4f mm）===\n', ...
    lambda_c*1e3, R_0, L_e, dy_snap*1e3);
fprintf('%-8s %-8s %-11s %-11s %-11s %-9s\n','W(m)','Δ(m)','① 相位','② 粗图(m)','③ 细图(m)','④ 压缩');
for k = 1:nW
    fprintf('%-8.2f %-8.2f pi/%-8.0f %-11.3f %-11.4f %-9.0fx\n', ...
        W_scan(k), D_scan(k), pi/phi_edge(k), w_coarse(k), w_fine(k), D_scan(k)/dy_snap);
end
fprintf('参考：无窗全驻留聚焦 %.4f m；粗图理论上限 ½L_e = %.3f m\n', w_ref, L_e/2);

% 设计律：细图 = 窗的 -3 dB 宽度；压缩 = Δ/dy，且 Δ ≲ W/2（抗混叠）
fprintf('\n=== 设计律（Hann 窗）===\n');
fprintf('  细图 rho_f ≈ %.2f W；抗混叠 Δ ≲ W/2；故 压缩 ≲ W/(2*%.4f m)\n', 0.363, dy_snap);
fprintf('  => 压缩 ≈ %.0f x rho_f(m)\n', 1/(0.363*2*dy_snap));
Rho_t = [0.25 0.5 1.0];
W_t = Rho_t/0.363; D_t = W_t/2;
fprintf('  %-10s %-10s %-10s %-10s %-10s\n','目标细图(m)','W(m)','Δ(m)','压缩','相位');
for i = 1:numel(Rho_t)
    fprintf('  %-10.2f %-10.2f %-10.2f %-10.0fx pi/%-7.0f\n', Rho_t(i), W_t(i), D_t(i), ...
        D_t(i)/dy_snap, pi/(pi*W_t(i)^2/(2*R_0*lambda_c)));
end
fprintf('  注：粗图恒为 ~%.1f m（靠再求和补到 L_e），与 W 无关。\n', L_e/2);
fprintf('  代价：细图越好，压缩比越低（两者直接互换）。\n');

% 导出曲线数据，供 show-me 页面复用
csv_path = fullfile(fileparts(mfilename('fullpath')), '..', 'output', 'show-me', 'data', 'two_branch.csv');
if isfolder(fileparts(csv_path))
    fid = fopen(csv_path, 'w');
    fprintf(fid, 'W,D,phi_over_pi,coarse,fine,comp\n');
    for k = 1:nW
        fprintf(fid, '%.4f,%.4f,%.6f,%.4f,%.6f,%.1f\n', ...
            W_scan(k), D_scan(k), phi_edge(k)/pi, w_coarse(k), w_fine(k), D_scan(k)/dy_snap);
    end
    fclose(fid);
    fprintf('  已导出曲线数据：%s\n', csv_path);
end

%% 局部函数
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标方位一维回波：双程 sinc^2 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以目标零多普勒为基准
end

function w = window_fn(name, n)
% WINDOW_FN 求和窗：hann（对称 Hann）或 rect（矩形）。
if name == "hann"
    w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
else
    w = ones(n,1);
end
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
% BP_AZ 对数据 s_c(y_c) 做方位后向投影（逐点补偿球面波曲率），输出 y_g 上的剖面。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function w3 = width_3dB(y, p)
% WIDTH_3DB 剖面 p(y) 的 -3 dB 全宽（dB 域线性插值）。未闭合时返回 NaN。
a = abs(p(:))/max(abs(p)); a = max(a, 1e-12); Adb = 20*log10(a);
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
end
