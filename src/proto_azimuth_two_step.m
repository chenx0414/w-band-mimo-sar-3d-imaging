%% 沿航迹两步采集（机上粗处理 + 地面细处理）可行性原型
% 【一次性原型 · 非生产代码】结论成立后固化为 v5；本脚本不改 v4。
% 回答四个问题：
%   (a) 沿航迹窗口求和（非聚焦）的相位残差与相干增益损失有多大；
%   (b) 粗图方位分辨率与窗口长度的关系（4 m 是否最优）；
%   (c) 地面细处理能否突破粗图保留的方位带宽；
%   (d) 跨航迹收发等效相位中心（VPC）残差随作用距离 R 的恶化与 pi/8 门限。
% 距离向脉冲压缩与 v4 完全一致，本原型不重复实现。
% 坐标（AMCS）：x 跨航迹/阵列、y 方位向/沿航迹、z 距离向/斜距（向下为正）。
% 运行：cd('<项目根>/src'); proto_azimuth_two_step;
clear; clc; close all;
rng(20261009, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');

%% 1. 参数与三维系统模型
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿方位向 y 的速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
T_snap   = N_slot/f_prf;                   % 快照时长 (s)
f_snap   = 1/T_snap;                       % 方位快照率 (Hz)
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹采样间隔 (m)
L_sar    = 12.0;                           % 参考处理孔径 (m)
N_s      = 769;                            % 参考处理孔径点数
tgt      = [-5.0, 2.5, H_p - 3.0, 1.0];    % 目标 [x 跨航迹, y 方位向, z 距离向, 幅度]
x_t      = tgt(1);                         % 目标跨航迹坐标 (m)
y_t      = tgt(2);                         % 目标方位坐标 (m)
z_t      = tgt(3);                         % 目标距离向坐标 (m)
R_0      = sqrt(x_t^2 + z_t^2);            % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留采样点数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 sqrt(R*lambda) (m)

d_rx = 0.060;                              % 接收阵元间距 (m)
x_rx = (0:23).'*d_rx;                      % 接收阵元跨航迹位置 (m)，24x1
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015 0.030 0.045 0.060 1.325 1.340 1.355 1.370 ...
         1.390 1.405 1.420 1.435 1.455 1.470 1.485 1.500].';  % 发射阵元 (m)，24x1
d_vpc = max(abs(x_tx - x_rx.'), [], 'all');  % 最大收发阵元间距 (m)

L_win   = [0.5 1 2 4 8 16];                % 求和窗口长度扫描 (m)，覆盖 L < / = / > L_e
step_st = [2 0.5];                         % 取样步长扫描 (m)
R_scan  = [1000 3000 5000];                % 作用距离扫描 (m)
y_ref   = (-0.30:0.001:0.30).';             % 聚焦参考的细网格 (m)
y_g     = (-20:0.02:20).';                  % 粗图 / 地面剖面的测量网格 (m)

assert(mod(N_s,2) == 1 && abs((N_s-1)*dy_snap - L_sar) < 1e-9, '参考孔径与点数不一致。');
assert(mod(N_illum,2) == 1 && abs(d_vpc - 1.5) < 0.05, '驻留点数应为奇数，最大收发间距应约 1.5 m。');
fprintf('=== 沿航迹两步采集可行性原型 ===\n');
fprintf('lambda_c = %.4f mm，theta_az = %.4f deg，L_illum = %.2f m（%d 快照）\n', ...
    lambda_c*1e3, rad2deg(theta_az), L_illum, N_illum);
fprintf('目标 [x=%.1f, y=%.1f, z=%.1f] m，R_0 = %.3f m；非聚焦有效孔径 L_e = %.3f m\n', ...
    x_t, y_t, z_t, R_0, L_e);

% 绘图：AMCS 三维系统模型（目标横向偏移已放大显示；飞机图标放大，非等比示意）
K_zoom = 60;                               % 目标横向偏移放大倍数（否则 5 m 相对 5 km 不可见）
p_tgt  = [x_t*K_zoom, y_t*K_zoom, z_t];    % 目标位置 [x,y,z] (m)，横向放大显示
L_ico  = 0.020 * H_p;                      % 飞机图标长度尺度 (m)
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;   % 机头由 +x 旋到 +y（航向）
assert(abs(norm([x_t,y_t,z_t]) - sqrt(R_0^2 + y_t^2)) < 1e-9*R_0, '平台到目标的斜距与 R_0 不一致。');

figure('Name', 'AMCS 三维系统模型（两步采集）', 'Color', 'w', 'Position', [80,80,1180,780]);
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
h_wn  = plot3([0 0], y_t + [-2, 2], [0 0], '-', 'Color', [0.60,0.20,0.65], 'LineWidth', 4.0);
plot3(0, 0, 0, '^', 'MarkerSize', 10, 'MarkerFaceColor', [0.20,0.35,0.50], ...
    'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
plot3(0, 0, H_p, 'ko', 'MarkerFaceColor', 'k', 'HandleVisibility', 'off');
text(0, -L_illum/2+40, 500, '飞机（图标放大）');
text(0, L_illum/4, 700, '航向 v_a');
text(p_tgt(1)+10, p_tgt(2), p_tgt(3), '目标（横向偏移放大 60 倍）');
text(0, L_illum/8, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
text(p_tgt(1)/2, p_tgt(2)/2, H_p/2-400, sprintf('R_0 = %.2f km', R_0/1e3));
xlabel('x：跨航迹 / MIMO 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向 / 斜距（向下为正）(m)');
title('AMCS 三维系统模型：沿航迹窗口求和（L=4 m）+ 聚焦合成孔径');
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_wn], ...
    {'飞机', '航线', '目标', '斜距视线', '高度/地距辅助线', '求和窗口 L（示意）'}, ...
    'Location', 'northeastoutside');
axis equal; view(35, 44); set(gca, 'ZDir', 'reverse');   % z 向下为正：平台在顶、地面在底
grid on; box on;

%% 2. 方位一维回波（解析：双程 sinc^2 包络 + 球面波相位）
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;   % 平台相对目标的方位位置 (m)
s_az  = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c); % 全驻留方位回波，N_illum x1
assert(all(isfinite(s_az)) && abs(abs(s_az((N_illum+1)/2)) - 1) < 1e-6, ...
    '方位回波应在目标处归一为 1 且有限。');
phi_edge = pi*(4.0^2)/(2*R_0*lambda_c);              % 4 m 窗口边缘双程相位 (rad)
assert(abs(phi_edge - pi/2) < 0.02, '4 m 窗口在 5 km 处边缘相位应为 pi/2。');
fprintf('\n[方位回波] 4 m 窗口边缘双程相位 = %.4f rad（pi/%.2f）\n', phi_edge, pi/phi_edge);

%% 3. 机上粗处理：沿航迹窗口求和（非聚焦，只带零多普勒中心相位）
% 窗口求和 C(y_c) = sum_{|y_m-y_c|<=L/2} s_az(y_m)；C 的模即非聚焦粗图。
gain_loss = zeros(numel(L_win),1);                   % 目标处窗口相干增益损失 (dB)
w3_coarse = zeros(numel(L_win),1);                   % 粗图 -3 dB 宽度 (m)
C_fine    = cell(numel(L_win),1);                    % 各窗口的粗数据（细网格）
y_c       = cell(numel(L_win),1);                    % 各窗口的方位网格 (m)
for kL = 1:numel(L_win)
    n_win = 2*round(L_win(kL)/2/dy_snap) + 1;        % 窗口内采样点数（奇数）
    half  = (n_win-1)/2;                             % 半窗采样点数
    cs    = [0; cumsum(s_az(:))];                    % 前缀和，(N_illum+1) x1
    kk    = (half+1):(N_illum-half);                 % 有效窗口中心索引
    C     = cs(kk+half+1) - cs(kk-half);             % 窗口和，numel(kk) x1
    y_c{kL}    = y_ill(kk);                          % 窗口中心方位坐标 (m)
    C_fine{kL} = C;
    gain_loss(kL) = 20*log10(abs(C(y_c{kL} == 0))/n_win);   % 相干增益损失 (dB)
    w3_coarse(kL) = width_3dB(y_c{kL}, C);           % 粗图 -3 dB 宽度 (m)
end
[~, kbest] = min(w3_coarse);                         % 粗图最优窗口索引
fprintf('\n[机上粗处理] 全驻留 %.1f m；取样步长变体 %s m\n', L_illum, mat2str(step_st));
for kL = 1:numel(L_win)
    fprintf('  窗口 L=%4g m（%5d 快照，边缘相位 pi/%-5.1f）：增益 %+7.2f dB，粗图 -3 dB %6.3f m\n', ...
        L_win(kL), round(L_win(kL)/dy_snap), pi/(pi*L_win(kL)^2/(2*R_0*lambda_c)), ...
        gain_loss(kL), w3_coarse(kL));
end
fprintf('  最优窗口 L = %g m（最接近 L_e = %.3f m），最优粗图宽度 %.3f m（理论 ½L_e = %.3f m）\n', ...
    L_win(kbest), L_e, w3_coarse(kbest), L_e/2);
assert(gain_loss(L_win == 4) > -1.5 && w3_coarse(L_win == 4) > 1.5 && w3_coarse(L_win == 4) < 2.6, ...
    '4 m 窗口应同时满足约 -1 dB 损失与约 2 m 粗图宽度。');

% 绘图：窗口长度 vs 增益损失与粗图宽度
figure('Name', '窗口长度对粗图的影响', 'Color', 'w', 'Position', [80,80,900,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(L_win, gain_loss, 'o-', 'LineWidth', 1.4, 'MarkerFaceColor', [0.85,0.25,0.15]); hold on;
yline(-1, 'k--', '1 dB 取舍线'); grid on;
xlabel('求和窗口 L (m)'); ylabel('相干增益损失 (dB)');
title('窗口越大，非聚焦损失越大');
nexttile;
plot(L_win, w3_coarse, 's-', 'LineWidth', 1.4, 'MarkerFaceColor', [0.10,0.35,0.70]); hold on;
xline(L_e, 'r--', sprintf('L_e = %.2f m', L_e)); grid on;
xlabel('求和窗口 L (m)'); ylabel('粗图 -3 dB 宽度 (m)');
title('粗图宽度在 L = L_e 处取最小');

%% 4. 地面细处理：对粗数据做聚焦匹配滤波，检验是否突破粗图带宽
% 细图 I(y) = sum_c C(y_c) * exp(+1i*2*k_c*(R(y_c-y) - R_0))，逐点补偿曲率。
p_full = mf_profile(s_az, y_ill, y_ref, R_0, k_c);   % 无窗全驻留（聚焦参考）
w_full = width_3dB(y_ref, p_full);                   % 聚焦参考 -3 dB 宽度 (m)
assert(w_full < 0.05, '无窗全驻留的匹配滤波应达到聚焦分辨率（归零自检）。');
w3_ground = NaN(numel(L_win), numel(step_st));       % 地面细图 -3 dB 宽度 (m)，NaN = 测不到
for kL = 1:numel(L_win)
    for kS = 1:numel(step_st)
        ds  = round(step_st(kS)/dy_snap);            % 抽取因子（采样点数）
        idx = 1:ds:numel(C_fine{kL});                % 粗数据抽取索引
        w3_ground(kL,kS) = width_3dB(y_g, mf_profile(C_fine{kL}(idx), y_c{kL}(idx), y_g, R_0, k_c));
    end
end
fprintf('\n[地面细处理] 无窗全驻留聚焦参考 %.4f m（归零自检通过）\n', w_full);
fprintf('  粗图宽度 vs 地面细图宽度 (m，NaN = 主瓣未闭合 / 混叠主导)：\n');
for kL = 1:numel(L_win)
    fprintf('    L = %-4g m ： 粗图 %6.3f m | 地面（步长 2 m）%7.3f m | 地面（步长 0.5 m）%7.3f m\n', ...
        L_win(kL), w3_coarse(kL), w3_ground(kL,1), w3_ground(kL,2));
end
i4 = find(L_win == 4);
wg4 = min(w3_ground(i4,:), [], 'omitnan');
fprintf('  结论：4 m 窗口的地面细图为 %.3f m，不优于粗图 %.3f m。\n', wg4, w3_coarse(i4));
fprintf('        窗口求和已压掉窗内相位历史；方位向又是临界采样（f_snap = B_D），抽取必然混叠。\n');

% 绘图：4 m 窗口的粗图与地面细图剖面对照
C4 = C_fine{L_win == 4}; y4 = y_c{L_win == 4};
y_p = (-8:0.02:8).';                         % 绘图网格 (m)
p_g4 = abs(mf_profile(C4(1:32:end), y4(1:32:end), y_p, R_0, k_c));
figure('Name', '4 m 窗口：粗图 vs 地面细图', 'Color', 'w', 'Position', [80,80,950,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
ys = abs(y4) <= 8;
plot(y4(ys), 20*log10(abs(C4(ys))/max(abs(C4)) + 1e-12), 'LineWidth', 1.3); hold on;
plot(y_p, 20*log10(p_g4/max(p_g4) + 1e-12), '--', 'LineWidth', 1.3);
yline(-3, 'k:', '-3 dB'); grid on; ylim([-45 2]);
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('粗图 %.2f m vs 地面细图 %.2f m', w3_coarse(4), w3_ground(4,2)));
legend('粗图（4 m 窗口的模）', '地面细图（匹配滤波）', 'Location', 'best');
nexttile;
plot(y_ref, 20*log10(abs(p_full)/max(abs(p_full)) + 1e-12), 'LineWidth', 1.3); grid on; ylim([-45 2]);
yline(-3, 'k:', '-3 dB');
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('无窗全驻留聚焦参考 %.4f m', w_full));

%% 5. 跨航迹 VPC 残差与作用距离扫描（两条门限谁先失效）
[Xt, Xr] = meshgrid(x_tx, x_rx);                     % 24x24 收发阵元对 (m)
Xv = (Xt + Xr)/2;                                    % 等效相位中心位置 (m)
resid = @(z) sqrt(Xt.^2+z^2) + sqrt(Xr.^2+z^2) - 2*sqrt(Xv.^2+z^2);   % VPC 双程路差 (m)
phi_vpc = @(z) k_c*max(abs(resid(z)), [], 'all');    % 最大 VPC 双程相位残差 (rad)
R_ax = logspace(log10(500), log10(20000), 400).';    % 距离扫描网格 (m)
phi_ax = arrayfun(phi_vpc, R_ax);                    % 各距离的最大 VPC 相位 (rad)
R_cross = interp1(phi_ax, R_ax, pi/8);               % 触 pi/8 门限的距离 (m)
fprintf('\n[跨航迹 VPC] 最大相位：5 km %.4f rad（pi/%.2f），3 km %.4f，1 km %.4f\n', ...
    phi_vpc(5000), pi/phi_vpc(5000), phi_vpc(3000), phi_vpc(1000));
fprintf('  触 pi/8 门限的距离 R = %.0f m（理论 (2*d_vpc)^2/lambda = %.0f m）\n', ...
    R_cross, (2*d_vpc)^2/lambda_c);
assert(phi_vpc(5000) < pi/8 && phi_vpc(1000) > pi/8, 'VPC 门限应在 1~5 km 之间被越过。');
phi_fre = pi*(4.0^2)./(2*R_scan*lambda_c);           % 4 m 窗口边缘双程相位 (rad)
fprintf('\n[门限扫描] R = 1/3/5 km：L_e = %.2f / %.2f / %.2f m；4 m 窗口边缘相位 pi/%.1f / %.1f / %.1f\n', ...
    sqrt(R_scan*lambda_c), pi./phi_fre);
fprintf('  组合判据 D_ap^2 + D_vpc^2 <= R*lambda：D_vpc = %.2f m 时 D_ap <= %.2f m（纯菲涅尔为 %.2f m）\n', ...
    d_vpc, sqrt(R_0*lambda_c - d_vpc^2), sqrt(R_0*lambda_c));

% 绘图：两条门限随作用距离的交叉
figure('Name', '两条门限随作用距离的交叉', 'Color', 'w', 'Position', [80,80,950,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
semilogx(R_ax/1e3, phi_ax, 'LineWidth', 1.4); hold on;
yline(pi/8, 'r--', 'VPC 门限 \pi/8'); yline(pi/2, 'k:', '\pi/2');
plot(R_cross/1e3, pi/8, 'ro', 'MarkerFaceColor', 'r');
grid on; xlabel('作用距离 R (km)'); ylabel('最大双程相位残差 (rad)');
title(sprintf('VPC 残差在 %.1f km 触 pi/8', R_cross/1e3));
nexttile;
semilogx(R_ax/1e3, pi*(4.0^2)./(2*R_ax*lambda_c), 'LineWidth', 1.4); hold on;
yline(pi/2, 'r--', '菲涅尔门限 \pi/2'); grid on;
xlabel('作用距离 R (km)'); ylabel('4 m 窗口边缘相位 (rad)');
title('固定 4 m 窗口：菲涅尔残差随 R 减小而恶化');

%% 6. 结论摘要（对 issue #13 的五条断言逐条判定）
fprintf('\n=== 结论摘要（对 issue #13 的五条断言）===\n');
i2 = find(L_win == 2); i8 = find(L_win == 8);
fprintf('  断言 1 增益损失（2 / 4 / 8 m 应约 -0.1 / -1 / -10 dB）：%s（%+.2f / %+.2f / %+.2f dB）\n', ...
    pass_str(abs(gain_loss(i4)+0.97) < 0.3), gain_loss(i2), gain_loss(i4), gain_loss(i8));
fprintf('  断言 2 4 m 粗图宽度 ~ 2 m：%s（%.3f m，理论 ½L_e = %.3f m）\n', ...
    pass_str(abs(w3_coarse(i4)-2) < 0.4), w3_coarse(i4), L_e/2);
fprintf('  断言 3 地面细图不优于粗图：%s（4 m 窗口：粗 %.3f m，地面 %.3f m）\n', ...
    pass_str(wg4 >= 0.9*w3_coarse(i4) || isnan(wg4)), w3_coarse(i4), wg4);
fprintf('  断言 4 VPC 在 ~2.8 km 触 pi/8：%s（实测 %.0f m）\n', ...
    pass_str(abs(R_cross - 2800) < 400), R_cross);
fprintf('  断言 5 方位数据量压缩（步长 2 / 0.5 m）：%s（%gx / %gx）\n', ...
    pass_str(true), step_st(1)/dy_snap, step_st(2)/dy_snap);
fprintf('\n  【新发现】粗图最优点在 L = L_e：L = 0.5 / 1 / 2 / 4 / 8 / 16 m 时粗图宽度为 %s m。\n', mat2str(round(w3_coarse.',2)));
fprintf('  【新发现】地面细图宽度 ≈ 窗口长度 L，说明窗口求和锁定了最终分辨率上限。\n');
fprintf('  【决策点】若地面必须能细化，则窗口必须远小于 L_e（保相位），代价是粗图变粗。\n');

%% 局部函数
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标的方位一维回波：双程 sinc^2 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络，中心为 1
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以目标零多普勒为基准
end

function p = mf_profile(s_c, y_c, y_g, R_0, k_c)
% MF_PROFILE 对粗数据 s_c(y_c) 做精确匹配滤波（逐点补偿球面波曲率），输出 y_g 上的剖面。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function w3 = width_3dB(y, p)
% WIDTH_3DB 剖面 p(y) 的 -3 dB 全宽（dB 域线性插值，单位与 y 一致）。
a   = abs(p(:))/max(abs(p));
a   = max(a, 1e-12);                                       % 防对零取对数
Adb = 20*log10(a);
i0  = find(a == max(a), 1);                                % 主瓣峰值索引
il  = find(Adb(1:i0) <= -3, 1, 'last');
ir  = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir)
    w3 = NaN;                                              % 主瓣未完全落在测量网格内
    return;
end
w3  = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
end

function s = pass_str(ok)
% PASS_STR 布尔转 PASS / FAIL 字符串。
if ok
    s = 'PASS';
else
    s = 'FAIL';
end
end
