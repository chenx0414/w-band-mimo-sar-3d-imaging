%% 1. 参数、三维观测几何与时序
% 体制：下视稀疏 MIMO-SAR 三维成像；三维"分维处理、再合成"。
% 波形：LFM（线性调频）+ 去斜（stretch）。B_h 为调频带宽，T_p 为脉宽，K_r = B_h/T_p 为调频斜率。
% 去斜采样：f_s = 200 MS/s，拍频点数 N_b = f_s*T_p + 1 = 1001；
%           无模糊斜距窗 W = c0*f_s/(2*K_r) = 187.4 m（>= 22° 波束照射环带 93.6 m）。
% 时序：PRF = 66 kHz（PRI = 15.152 µs = 发射 5 µs + 接收 ~10.15 µs）。
%       TDMA：24 个发射通道按 24 个时隙轮流发射，接收端 24 路并行 →
%       一个时隙拿到 1 发 x 24 收 = 24 个通道，24 个时隙拼出 576 个等效相位中心。
%       因此一个完整快照 = 24*PRI = 363.64 µs，方位采样率 = PRF/24 = 2750 Hz。
%       快照期间平台前进 15.15 mm，故 576 个回波实际分布在"24 个沿航迹位置 x 24 个跨航迹通道"
%       （快照内沿航迹跨度 14.52 mm；共位近似带来的横向角偏差 <= 0.10 m，约 1.9% 分辨单元）。
% 方位向：取采样间隔 15.625 mm、合成孔径 12 m -> N_s = 12/0.015625 + 1 = 769 个快照。
% 数据立方体：576（虚拟通道）x 769（方位快照）x 1001（拍频采样）。
% 三维分维处理：① 距离压缩（沿拍频轴）② 跨航迹压缩（沿 576 通道）③ 方位压缩（RD，沿 769 快照）。
clear; clc; close all;
rng(20260828, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);

c_0      = 299792458;                          % 真空光速 (m/s)
f_c      = 93.6e9;                             % 载波中心频率 (Hz)
B_h      = 800e6;                              % LFM 调频带宽 (Hz)，决定高度分辨率 c_0/(2*B_h)
H_p      = 5000;                               % 平台高度 (m)
theta_el = 22;                                 % 俯仰波束宽度 (deg)，决定下视照射环带
T_p      = 5e-6;                               % 发射脉宽 (s)
K_r      = B_h/T_p;                            % 调频斜率 (Hz/s)
% 照射环带：下视 theta_el 俯仰波束照到地面形成的环带，其斜距跨度为
dR_swath = sqrt(H_p^2 + (H_p*tand(theta_el/2))^2) - H_p;      % 环带斜距跨度 (m)
% 去斜后目标与参考的斜距差 DeltaR 产生差频 f_b = K_r*2*DeltaR/c_0，
% 因此环带边缘的最大拍频与所需采样率（奈奎斯特）为
f_b_max  = K_r*2*dR_swath/c_0;                 % 环带最大拍频 (Hz)
f_s_min  = 2*f_b_max;                          % 去斜采样率下限 (Hz)，f_s >= f_s_min
f_s      = 200e6;                              % 取硬件设计值 200 MS/s（满足 f_s >= f_s_min，见下方断言）
N_b      = round(f_s*T_p) + 1;                 % 拍频采样点数 (N_b-1 = f_s*T_p)
R_ref    = H_p;                                % 去斜参考斜距 (m)，取平台正下方
v_a      = 41.6666667;                         % 平台沿方位向速度 (m/s) (150 km/h)
f_prf    = 66e3;                               % 硬件脉冲重复频率 (Hz)
PRI      = 1/f_prf;                            % 脉冲重复周期 (s)
N_slot   = 24;                                 % TDMA 时隙数 = 发射通道数
T_snap   = N_slot*PRI;                         % 一个完整快照时长 (s)
f_snap   = 1/T_snap;                           % 方位快照率 (Hz) = PRF/N_slot
dx_slot  = v_a*PRI;                            % 快照内相邻时隙的沿航迹间隔 (m)
L_sar    = 12.0;                               % 方位向合成孔径长度 (m)
N_s      = 769;                                % 方位快照数 = L_sar/15.625mm + 1
SNR_dB   = 30;                                 % 归一化回波信噪比 (dB)
lambda_c = c_0/f_c;                            % 中心波长 (m)
k_c      = 2*pi/lambda_c;                      % 中心波数 (rad/m)
rho_h    = c_0/(2*B_h);                        % 高度向理论分辨率 (m)
rho_doc  = 6.6672;                             % 方案给出的 0° 波束距离向分辨率 (m)
d_rx     = 0.060;                              % 接收阵元间距，沿距离向 (m)
    
% 阵元距离向位置：接收 24 个等间隔，发射 24 个按方案表 6-4 直接写入
y_rx = (0:23).'*d_rx;                          % 接收阵元距离向位置 (m)，24x1
y_tx = [-0.115 -0.100 -0.085 -0.070 ...
        -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060 ...
         1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435 ...
         1.455  1.470  1.485  1.500].';        % 发射阵元距离向位置 (m)，24x1

% 双基地等效相位中心：第 k 个时隙用第 k 个发射阵元，24 路接收并行
[Y_tx, Y_rx] = meshgrid(y_tx, y_rx);           % 24x24（行=时隙/发射序号，列=接收序号）
y_pc = (y_tx + y_rx.')/2;                     % 等效相位中心 (m)，24x24：第 k 行 = 第 k 个时隙（发射阵元），第 j 列 = 接收阵元
y_v  = y_pc(:);                                % 展开为 576x1 虚拟通道位置 (m)，c = k + (j-1)*24
L_v  = max(y_v) - min(y_v);                    % 虚拟孔径长度 (m)

f_eq   = (0:N_b-1).'*(B_h/(N_b-1));            % 去斜等价频偏 f_eq=K_r*t，覆盖 [0,B_h] (Hz)
k_eq   = 2*pi*f_eq/c_0;                        % 去斜等价波数偏移 (rad/m)
dR_win = c_0*f_s/(2*K_r);                      % 去斜无模糊斜距窗 (m)：由 f_s 换算得到（W = c0*f_s/(2*K_r)）
dR_bin = dR_win/N_b;                           % 距离门间隔 (m)（= FFT bin）
x_a    = linspace(-L_sar/2, L_sar/2, N_s).';   % 方位快照质心位置 (m)，N_s x1
delta_slot = ((0:N_slot-1).' - (N_slot-1)/2)*dx_slot;   % 快照内各时隙相对质心的沿航迹偏移 (m)
w_t    = hann_local(N_b);                      % 拍频维 Hann 窗，N_b x1
w_x    = hann_local(N_s);                      % 方位维 Hann 窗，N_s x1
w_y    = 0.5 - 0.5*cos(2*pi*(y_v-min(y_v))/(max(y_v)-min(y_v)));   % 跨航迹按位置加 Hann 窗，576x1

% 目标参数，列为 [方位向 x, 距离向 y, 高度 h, 散射幅度]
tgt_3 = [-3.5 -15.0 1.0 1.00; ...
          2.5  -5.0 3.0 0.85; ...
         -1.5   7.0 5.0 0.90; ...
          3.5  17.0 7.0 0.75];                 % 三维目标
R_t3 = sqrt((H_p-tgt_3(:,3)).^2 + tgt_3(:,1).^2 + tgt_3(:,2).^2);   % 各目标斜距 (m)，4x1
u_t3 = tgt_3(:,1)./R_t3;                       % 各目标方位向方向余弦
v_t3 = tgt_3(:,2)./R_t3;                       % 各目标距离向方向余弦
dR_t3 = R_t3 - R_ref;                          % 各目标相对参考斜距 (m)，4x1

% 三维成像网格
x_3 = linspace(-6, 6, 121);                    % 方位向 (m)
y_3 = linspace(-22, 22, 133);                  % 距离向 (m)
G   = 48;                                      % 保留的距离门数
dR_gate = -8.4 + (0:G-1)*dR_bin;               % 距离门相对参考斜距 (m)，覆盖 -8.4 ~ +0.4 m
h_gate  = -dR_gate;                            % 距离门对应的名义高度 (m)（场景中心近似）

% 验证：阵元数、虚拟阵元互异性、时序自洽、距离窗覆盖
assert(numel(y_rx) == 24 && numel(y_tx) == 24, '收发阵元必须各为 24 个。');
assert(numel(unique(round(y_pc(:), 9))) == numel(y_pc), '等效相位中心出现重合，等效阵列不成立。');
assert(abs(f_snap - f_prf/N_slot) < eps, '方位快照率与 TDMA 时隙数不自洽。');
assert(f_s >= f_s_min, '去斜采样率不满足照射环带的奈奎斯特条件。');
assert(dR_win > 2*dR_swath, '无模糊斜距窗必须覆盖照射环带（含裕量）。');
assert(max(0-dR_t3) < -min(dR_gate) && max(0-dR_t3) > 0, '目标超出保留的距离门范围。');
fprintf('虚拟通道 %d 个，虚拟孔径 %.4f m；理论分辨率：高度 %.4f m / 方位向 %.3f m / 距离向 %.3f m。\n', ...
    numel(y_v), L_v, rho_h, lambda_c*H_p/(2*L_sar), lambda_c*H_p/(2*L_v));
fprintf('方案给出的 0° 波束距离向分辨率 %.4f m（本模型不计单元方向图）。\n', rho_doc);
fprintf(['波形：LFM+去斜，带宽 %.0f MHz、脉宽 %.1f us、调频斜率 %.3g Hz/s、拍频采样 %.0f MS/s（%d 点）；' ...
    '无模糊窗 %.1f m，距离门 %.4f m。\n'], B_h/1e6, T_p*1e6, K_r, f_s/1e6, N_b, dR_win, dR_bin);
fprintf(['照射环带：俯仰波束 %.0f° -> 斜距跨度 %.1f m -> 最大拍频 %.2f MHz -> 奈奎斯特下限 %.2f MS/s；' ...
    '取 f_s = %.0f MS/s（余量 %.1f%%），无模糊窗 %.1f m = 环带的 %.2f 倍。\n'], ...
    theta_el, dR_swath, f_b_max/1e6, f_s_min/1e6, f_s/1e6, (f_s/f_s_min-1)*100, dR_win, dR_win/dR_swath);
fprintf(['时序：PRF %.0f kHz（PRI %.3f us）-> TDMA %d 时隙 -> 快照率 %.0f Hz（快照时长 %.2f us，' ...
    '平台前进 %.2f mm，快照内时隙跨度 %.2f mm）。\n'], f_prf/1e3, PRI*1e6, N_slot, f_snap, T_snap*1e6, ...
    v_a*T_snap*1e3, (delta_slot(end)-delta_slot(1))*1e3);
fprintf('数据立方体：576 通道 x %d 方位快照 x %d 拍频采样；保留 %d 个距离门。\n', N_s, N_b, G);

% 绘图：三维观测几何（地面放大 10 倍、高度压缩 4 倍，示意且非等比例）
p_tgt   = tgt_3(4, 1:3);                       % 几何参考目标 [x,y,h] (m)
rho_g   = hypot(p_tgt(1), p_tgt(2));           % 目标地距 (m)
R_geo   = sqrt(rho_g^2 + (H_p-p_tgt(3))^2);    % 目标斜距 (m)
theta   = atan2(rho_g, H_p-p_tgt(3));          % 视角，相对铅垂线 (rad)
s_xy    = 10;                                  % 地面显示放大系数（示意）
s_z     = 0.25;                                % 高度显示压缩系数（示意）
L_ply   = 30;                                  % 航线地面尺度半长 (m)
L_ico   = 0.10*H_p*s_z;                        % 飞机图标长度（放大显示，m）
V_jet   = [1 0 0; -.7 .12 0; -.7 -.12 0; ...
           -.15 0 0; -.45 .8 0; -.45 -.8 0; ...
           -.6 0 0; -.9 .38 0; -.9 -.38 0; ...
           -.55 0 0; -.9 0 .4; -.9 0 0];       % 飞机局部顶点，机头朝 +x 即航向
F_jet   = [1 2 3; 4 5 6; 7 8 9; 10 11 12];     % 机身、主翼、尾翼与垂尾三角面索引
p_plt_d = [0 0 H_p*s_z];                       % 平台显示坐标 (m)
p_tgt_d = p_tgt .* [s_xy s_xy s_z];            % 目标显示坐标 (m)
V_plt   = V_jet * L_ico + p_plt_d;             % 飞机顶点显示坐标 (m)
u_g     = [p_tgt(1) p_tgt(2) 0]/rho_g;         % 地距方向单位矢量
t_look  = linspace(0, theta, 30);              % 视角采样 (rad)
r_arc   = 0.35*H_p*s_z;                        % 视角圆弧显示半径 (m)

figure('Name', '三维观测几何', 'Color', 'w', 'Position', [100 80 1150 780]);
hold on;
patch([-1 1 1 -1]*L_ply*s_xy, [-1 -1 1 1]*L_ply*s_xy, [0 0 0 0], ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none', ...
    'HandleVisibility', 'off');                    % 地面平面
h_path = plot3([-1 1]*L_ply*s_xy, [0 0], [H_p H_p]*s_z, '-', ...
    'Color', [0.10 0.35 0.70], 'LineWidth', 1.8);  % 航线图形句柄
quiver3(L_ply*s_xy/2, 0, H_p*s_z, L_ply*s_xy/4, 0, 0, 0, ...
    'Color', [0.10 0.35 0.70], 'LineWidth', 2, 'MaxHeadSize', 0.8, ...
    'HandleVisibility', 'off');                    % 航向箭头
h_jet = patch('Vertices', V_plt, 'Faces', F_jet, ...
    'FaceColor', [0.20 0.35 0.50], 'EdgeColor', [0.10 0.15 0.20]);
h_tgt = plot3(p_tgt_d(1), p_tgt_d(2), p_tgt_d(3), 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.90 0.25 0.15], 'MarkerEdgeColor', 'k');
h_los = plot3([p_plt_d(1) p_tgt_d(1)], [p_plt_d(2) p_tgt_d(2)], ...
    [p_plt_d(3) p_tgt_d(3)], '-', 'Color', [0.85 0.25 0.15], 'LineWidth', 1.8);
h_aux = plot3([0 0 p_tgt_d(1)], [0 0 p_tgt_d(2)], [H_p*s_z 0 0], '--', ...
    'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3(0, 0, 0, 'ko', 'MarkerFaceColor', 'k', 'HandleVisibility', 'off');
plot3(r_arc*sin(t_look)*u_g(1), r_arc*sin(t_look)*u_g(2), ...
    H_p*s_z - r_arc*cos(t_look), 'Color', [0.60 0.20 0.65], ...
    'LineWidth', 1.4, 'HandleVisibility', 'off');  % 视角圆弧
text(-0.12*L_ply*s_xy, -0.30*L_ply*s_xy, p_plt_d(3)+0.04*H_p*s_z, '飞机（图标放大）');
text(0.58*L_ply*s_xy, 0.26*L_ply*s_xy, p_plt_d(3)+0.02*H_p*s_z, '航向 / v_a');
text(p_tgt_d(1)+0.10*L_ply*s_xy, p_tgt_d(2)+0.06*L_ply*s_xy, 0.10*H_p*s_z, '目标（高度 0~8 m）');
text(-0.36*L_ply*s_xy, -0.34*L_ply*s_xy, 0.06*H_p*s_z, '平台地面投影点');
text(-0.28*L_ply*s_xy, -0.08*L_ply*s_xy, 0.36*H_p*s_z, sprintf('H_p = %.1f km', H_p/1e3));
text(p_tgt_d(1)/2, p_tgt_d(2)/2+0.08*L_ply*s_xy, -0.06*H_p*s_z, sprintf('\\rho_g = %.1f m', rho_g));
text(p_plt_d(1)/2+0.10*L_ply*s_xy, p_plt_d(2)/2, H_p*s_z/2, sprintf('R = %.1f m', R_geo));
text(r_arc*1.05*u_g(1), r_arc*1.08*u_g(2), H_p*s_z-r_arc-0.06*H_p*s_z, '\theta（相对铅垂线）');
xlabel('x：方位向 (m)'); ylabel('y：距离向 (m)'); zlabel('h：高度 (m)');
title('下视线阵 SAR 三维观测几何（x 方位向、y 距离向）');
legend([h_jet h_path h_tgt h_los h_aux], ...
    {'飞机', '航线', '目标', '斜距视线', '几何辅助线'}, 'Location', 'northeastoutside');
axis equal; grid on; box on; view(125, 22);

% 绘图：MIMO 阵列布阵、等效相位中心与 TDMA 时序
d_disp = 0.025;                                % 收发阵元的显示纵向偏移 (m)，仅用于区分
d_gap  = diff(sort(y_v));                      % 相邻等效相位中心间隔 (m)
figure('Name', 'MIMO 阵列布阵与 TDMA 时序', 'Color', 'w', 'Position', [80 80 1300 470]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on;
plot([min(y_pc(:)) max(y_pc(:))], [0 0], '-', 'Color', [0.80 0.80 0.80], ...
    'HandleVisibility', 'off');
h_tx = plot(y_tx, d_disp*ones(size(y_tx)), '*', 'Color', [0.90 0.45 0.10], ...
    'MarkerSize', 8, 'LineWidth', 1.2, 'DisplayName', '发射阵元');
h_rx = plot(y_rx, -d_disp*ones(size(y_rx)), 'o', 'Color', [0.12 0.40 0.80], ...
    'MarkerSize', 7, 'LineWidth', 1.2, 'DisplayName', '接收阵元');
h_pc = plot(y_v, zeros(numel(y_v), 1), '.', 'Color', [0.85 0.65 0.10], ...
    'MarkerSize', 9, 'DisplayName', '等效相位中心');
xlabel('距离向位置 y (m)'); ylabel('显示偏移 (m，示意)');
title(sprintf('24 发 x 24 收，%d 个等效相位中心，虚拟孔径 %.4f m', numel(y_v), L_v));
legend([h_tx h_rx h_pc], 'Location', 'northwest'); ylim([-0.05 0.05]);
grid on; box on;
nexttile;
plot(1:numel(d_gap), d_gap*1e3, '.', 'Color', [0.12 0.40 0.80], 'MarkerSize', 8); hold on;
yline(lambda_c/2*1e3, 'r--', '半波长 \lambda_c/2', 'LineWidth', 1.2);
grid on; box on; ylim([0, 1.4*max(d_gap)*1e3]);
xlabel('等效相位中心序号'); ylabel('相邻间隔 (mm)');
title(sprintf('等效阵元间隔 %.2f~%.2f mm', min(d_gap)*1e3, max(d_gap)*1e3));
nexttile; hold on;
t_pri = (0:15.152e-6:3*15.152e-6)*1e6;         % 3 个 PRI 的时间轴 (us)
for k = 0:2
    patch([15.152*k 15.152*k+5 15.152*k+5 15.152*k], [0 0 1 1], [1 0.85 0.6], ...
        'EdgeColor', [0.7 0.5 0.2], 'HandleVisibility', 'off');   % 发射段
    patch([15.152*k+5 15.152*(k+1) 15.152*(k+1) 15.152*k+5], [0 0 1 1], [0.85 0.92 1.0], ...
        'EdgeColor', [0.4 0.6 0.9], 'HandleVisibility', 'off');   % 接收段
    text(15.152*k+2.5, 1.15, sprintf('发 %d', k+1), 'HorizontalAlignment', 'center');
    text(15.152*k+10, 1.15, '收', 'HorizontalAlignment', 'center');
end
xlim([0 45.5]); ylim([0 1.5]); xlabel('时间 (\mus)'); ylabel('收发状态（示意）');
title(sprintf('PRI = %.3f \\mus：发 %.0f \\mus + 收 %.2f \\mus（TDMA 24 时隙 = 1 快照）', ...
    PRI*1e6, T_p*1e6, (PRI-T_p)*1e6));
grid on; box on; set(gca, 'YTick', []);

%% 2. 三维数据立方体：分维处理① 距离压缩（沿拍频轴）
% 每个方位快照 m、每个虚拟通道 c，其拍频信号为
%   s(m,c,t) = sum_t A_t*exp(-1i*2*k_c*(x_m+dx_k)*u_t)*exp(-1i*2*k_c*y_pc(c)*v_t)*exp(-1i*2*k_eq*dR_t)
% 距离压缩：对 t 加 Hann 窗后做匹配滤波（等价于 FFT），只保留高度窗内的 G 个距离门：
%   Psi(dR) = sum_n w_t(n)*exp(+1i*2*k_eq_n*dR)/sum(w_t)
% 于是距离压缩后的立方体可解析写为
%   R(c,m,g) = sum_t A_t*Psi(dR_g-dR_t)*exp(-1i*2*k_c*(x_m+dx_k)*u_t)*exp(-1i*2*k_c*y_pc(c)*v_t)
N_ch = numel(y_v);
R_cube = complex(zeros(N_ch, N_s, G));          % 距离压缩后的立方体：576 x 769 x G
for t_idx = 1:size(tgt_3,1)
    psi = range_resp(dR_gate - dR_t3(t_idx), k_eq, w_t);           % 1 x G 距离响应
    ph_mc = reshape(exp(-1i*2*k_c*x_a*u_t3(t_idx))*exp(-1i*2*k_c*delta_slot.'*u_t3(t_idx)), N_s, N_slot, 1) ...
          .* reshape(exp(-1i*2*k_c*y_pc*v_t3(t_idx)), 1, N_slot, 24);   % 769 x 24 x 24
    ph_mc = reshape(ph_mc, N_s, N_ch).';                            % 576 x 769
    for g = 1:G
        R_cube(:,:,g) = R_cube(:,:,g) + tgt_3(t_idx,4)*psi(g)*ph_mc;
    end
end

fprintf('\n[分维处理① 距离压缩] 沿 %d 点拍频轴，保留 %d 个距离门（%.4f m 间隔，窗 %.1f m）\n', ...
    N_b, G, dR_bin, dR_win);
% 数值验证：取第一个快照的第一个通道，用真实 FFT 复核解析距离响应
s_chk = exp(-1i*2*k_c*(x_a(1)+delta_slot(1))*u_t3(2))*exp(-1i*2*k_c*y_pc(1)*v_t3(2)) ...
      * exp(-1i*2*k_eq*dR_t3(2));                                    % 1001 x 1 拍频信号（目标 2）
S_chk = fft(s_chk .* w_t)/sum(w_t);                                  % 加窗 FFT（距离压缩）
dR_bin_ax = -(0:N_b-1).'*dR_bin;                                     % FFT bin 对应的相对斜距（去斜相位为 -1i*2*k_eq*dR，故 bin 轴取负）
dR_bin_ax(dR_bin_ax < -dR_win/2) = dR_bin_ax(dR_bin_ax < -dR_win/2) + dR_win;  % 折叠到 ±W/2
ph_chk = exp(-1i*2*k_c*((x_a(1)+delta_slot(1))*u_t3(2) + y_pc(1)*v_t3(2)));   % 该通道的方位/跨航迹常相位
err_range = max(abs(S_chk - ph_chk*range_resp(dR_bin_ax - dR_t3(2), k_eq, w_t)))/max(abs(S_chk));
assert(err_range < 1e-8, '距离压缩的解析响应与 FFT 不一致。');
fprintf('  FFT 与解析距离响应最大相对偏差 %.2e（等价性验证通过）\n', err_range);
R_cube = add_noise(R_cube, SNR_dB);             % 按立方体平均功率加噪（SNR 定义在距离压缩后的立方体上）

%% 3. 分维处理② 跨航迹压缩（沿 576 个虚拟通道做波束形成）
% I_y(y,m,g) = sum_c w_y(c)*R(c,m,g)*exp(+1i*2*k_c*y_pc(c)*v)/sum(w_y)，v = y/R
v_grid = y_3/R_ref;                                                  % 跨航迹方向余弦栅格
A_y = exp(-1i*2*k_c*y_v*v_grid);                                     % 576 x 133 导向矩阵
R_cube = R_cube .* w_y;                                              % 按位置加窗
I_y = reshape(A_y'*reshape(R_cube, N_ch, []), numel(y_3), N_s, G)/sum(w_y);

fprintf('[分维处理② 跨航迹压缩] 沿 %d 个虚拟通道波束形成 -> %d 个跨航迹栅格（分辨率 %.3f m）\n', ...
    N_ch, numel(y_3), lambda_c*H_p/(2*L_v));

%% 4. 分维处理③ 方位压缩（RD：沿 769 个快照的方位匹配滤波）
% 平面波（非球面波）模型且方位二次相位已补偿 -> 无需 RCMC；
% 多普勒频率轴与方位位置轴一一对应，故方位像直接由方位 FFT（距离-多普勒域）给出。
u_grid = x_3/R_ref;                                                  % 方位方向余弦栅格
A_x = exp(-1i*2*k_c*x_a*u_grid);                                     % 769 x 121 导向矩阵
I_y = I_y .* w_x.';                                               % 方位加窗（1x769 隐式扩展）
cube = reshape(A_x'*reshape(permute(I_y, [2 1 3]), N_s, []), numel(x_3), numel(y_3), G)/sum(w_x);   % 三维复图像
cube = flip(cube, 3);                                                % 使高度轴递增
h_gate = flip(h_gate);
db_3 = db_norm(cube, -50);                                           % 归一化 dB 体数据

fprintf('[分维处理③ 方位压缩] RD：沿 %d 个快照 -> %d 个方位栅格（名义分辨率 %.4f m）\n', ...
    N_s, numel(x_3), lambda_c*H_p/(2*L_sar));
%% 5. 三维合成结果的验证与可视化
% 验证：各目标应在理论位置 2 个栅格内聚焦到 -3 dB 以上
stp = [x_3(2)-x_3(1), y_3(2)-y_3(1), dR_bin];                        % 三个维度的栅格步长
err_3 = zeros(size(tgt_3,1), 3);                                     % 各目标 [x, y, h] 定位误差
for t_idx = 1:size(tgt_3,1)
    mx = abs(x_3-tgt_3(t_idx,1)) <= 2*stp(1);
    my = abs(y_3-tgt_3(t_idx,2)) <= 2*stp(2);
    mh = abs(h_gate-tgt_3(t_idx,3)) <= 2*stp(3);
    assert(max(max(max(db_3(mx,my,mh)))) > -3, sprintf('目标 %d 未在理论位置附近聚焦。', t_idx));
    sub = db_3(mx,my,mh);                                        % 目标邻域子块
    [~, li] = max(sub(:));                                       % 子块峰值位置
    [ix, iy, ih] = ind2sub(size(sub), li);
    xs = x_3(mx); ys = y_3(my); hs = h_gate(mh);
    err_3(t_idx,:) = [abs(xs(ix)-tgt_3(t_idx,1)), abs(ys(iy)-tgt_3(t_idx,2)), abs(hs(ih)-tgt_3(t_idx,3))];
end
assert(all(err_3(:) <= 2*max(stp)), '三维定位误差超过 2 个栅格。');
for t_idx = 1:size(tgt_3,1)
    fprintf('  目标 %d 定位误差：x %.3f m，y %.3f m，h %.4f m\n', t_idx, err_3(t_idx,:));
end

% 绘图：三维点云（仅保留高于阈值的体素）
lvl_pc  = -10;                              % 点云幅度阈值 (dB)
mask_pc = db_3 >= lvl_pc;                   % 高于阈值的体素掩膜，121x133x48
[X3, Y3, H3] = ndgrid(x_3, y_3, h_gate);    % 三维体网格
x_pt    = X3(mask_pc);                      % 点云方位向位置 (m)
y_pt    = Y3(mask_pc);                      % 点云距离向位置 (m)
h_pt    = H3(mask_pc);                      % 点云高度 (m)
a_pt    = db_3(mask_pc);                    % 点云归一化幅度 (dB)
sz_pt   = 8 + 16*(a_pt-lvl_pc)/(-lvl_pc);   % 点面积随幅度线性增大 (pt^2)
figure('Name', 'MIMO-SAR 三维融合点云', 'Color', 'w', 'Position', [60 60 1180 780]);
hold on;
patch([min(x_3) max(x_3) max(x_3) min(x_3)], [min(y_3) min(y_3) max(y_3) max(y_3)], ...
    zeros(1, 4), [0.85 0.91 0.85], 'FaceAlpha', 0.40, 'EdgeColor', 'none', ...
    'HandleVisibility', 'off');
h_cl = scatter3(x_pt, y_pt, h_pt, sz_pt, h_pt, 'filled', ...
    'MarkerFaceAlpha', 0.60, 'DisplayName', sprintf('重建点云（%d dB 以上）', lvl_pc));
for t_idx = 1:size(tgt_3, 1)
    plot3(tgt_3(t_idx,1)*[1 1], tgt_3(t_idx,2)*[1 1], [0 tgt_3(t_idx,3)], ...
        '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1, 'HandleVisibility', 'off');
end
h_tgt = plot3(tgt_3(:,1), tgt_3(:,2), tgt_3(:,3), 'p', 'MarkerSize', 18, ...
    'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', 'LineWidth', 1.2, 'DisplayName', '真实目标');
xlabel('方位向 x (m)'); ylabel('距离向 y (m)'); zlabel('高度 h (m)');
title(sprintf('分维处理 + 三维合成点云（%d dB 阈值，按高度着色；高度向放大 2.5 倍，示意）', lvl_pc));
colormap turbo; view(-38, 24); grid on; box on;
pbaspect([range(x_3) range(y_3) 2.5*range(h_gate)]);
cb = colorbar; cb.Label.String = '目标高度 h (m)';
legend([h_cl h_tgt], 'Location', 'northeastoutside');
fprintf('三维点云：%d dB 以上 %d 个体素点。\n', lvl_pc, numel(x_pt));

% 绘图：三个维度分别的剖面（取目标 2 的峰值位置，验证"分维处理"）
t_prof = 2;
[~, ix2] = min(abs(x_3-tgt_3(t_prof,1)));
[~, iy2] = min(abs(y_3-tgt_3(t_prof,2)));
[~, ih2] = min(abs(h_gate-tgt_3(t_prof,3)));
px = 20*log10(abs(squeeze(cube(:,iy2,ih2)))/max(abs(cube(:))));
py = 20*log10(abs(squeeze(cube(ix2,:,ih2)))/max(abs(cube(:))));
ph = 20*log10(abs(squeeze(cube(ix2,iy2,:)))/max(abs(cube(:))));
figure('Name', '三个维度分别的剖面', 'Color', 'w', 'Position', [60 80 1450 420]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(x_3, max(px,-40), 'b-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('方位向 x (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('方位维剖面（目标 %d：x=%.1f m）', t_prof, tgt_3(t_prof,1)));
nexttile; plot(y_3, max(py,-40), 'm-', 'LineWidth', 1.3); hold on; yline(-3, 'r--', '-3 dB');
grid on; xlabel('距离向 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('跨航迹维剖面（目标 %d：y=%.1f m）', t_prof, tgt_3(t_prof,2)));
nexttile; plot(h_gate, max(ph,-40), 'Color', [0.10 0.60 0.25], 'LineWidth', 1.3); hold on;
yline(-3, 'r--', '-3 dB'); grid on; xlabel('高度 h (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('高度维剖面（目标 %d：h=%.1f m）', t_prof, tgt_3(t_prof,3)));

%% 6. 分维点扩展函数与分辨率验证
% 方位向/跨航迹向为加窗孔径的复相关主瓣；高度向为 LFM 带宽压缩的 sinc 主瓣，
% 第一零点位于 ±c_0/(2*B_h)，即 ±rho_h。
d_x   = linspace(-2, 2, 801);                  % 方位向偏移采样 (m)
d_y   = linspace(-20, 20, 801);                % 距离向偏移采样 (m)
d_h   = linspace(-0.6, 0.6, 801);              % 高度偏移采样 (m)
psf_x = apt_corr(x_a, -d_x/R_ref, 2*k_c, w_x); % 方位向点扩展函数
psf_y = apt_corr(y_v, -d_y/R_ref, 2*k_c, w_y); % 距离向点扩展函数
psf_h = range_resp(d_h, k_eq, w_t);            % 高度（斜距）点扩展函数（与处理链一致，含 Hann 窗）
psf_h0 = range_resp(d_h, k_eq, ones(N_b,1));   % 未加窗高度响应，用于核对 sinc 解析理论值
db_x = db_norm(psf_x, -70);                    % 方位向响应 (dB)
db_y = db_norm(psf_y, -70);                    % 距离向响应 (dB)
db_h = db_norm(psf_h, -70);                    % 高度响应 (dB，加窗)
db_h0 = db_norm(psf_h0, -70);                  % 高度响应 (dB，未加窗)
wid_x = width_3db(db_x, d_x);                  % 实测方位向 -3 dB 宽度 (m)
wid_y = width_3db(db_y, d_y);                  % 实测距离向 -3 dB 宽度 (m)
wid_h = width_3db(db_h, d_h);                  % 实测高度 -3 dB 宽度 (m，加窗)
wid_h0 = width_3db(db_h0, d_h);                % 实测高度 -3 dB 宽度 (m，未加窗)
rho_x_nom = lambda_c*H_p/(2*L_sar);            % 方位向名义分辨率 (m)
rho_y_nom = lambda_c*H_p/(2*L_v);              % 距离向名义分辨率 (m)
assert(abs(wid_h0/(0.886*rho_h) - 1) < 0.05, '高度向 -3 dB 宽度与 sinc 理论不符（未加窗）。');
assert(wid_h/rho_h > 1.3 && wid_h/rho_h < 1.6, '高度向加窗后 -3 dB 宽度偏离预期。');
assert(wid_x > 1.2*rho_x_nom && wid_x < 1.8*rho_x_nom, '方位向 -3 dB 宽度偏离名义分辨率过远。');
assert(wid_y > 1.2*rho_y_nom && wid_y < 1.8*rho_y_nom, '距离向 -3 dB 宽度偏离名义分辨率过远。');
fprintf(['实测 -3 dB 宽度：方位向 %.3f m（名义 %.3f m）/ 距离向 %.3f m（名义 %.3f m）' ...
    '/ 高度 %.4f m（加窗；未加窗 %.4f m，理论 0.886*rho_h = %.4f m）。\n'], ...
    wid_x, rho_x_nom, wid_y, rho_y_nom, wid_h, wid_h0, 0.886*rho_h);

figure('Name', '三维点扩展函数', 'Color', 'w', 'Position', [60 100 1560 500]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(d_x, db_x, 'b-', 'LineWidth', 1.3, 'DisplayName', 'SAR 方位向点扩展函数'); hold on;
yline(-3, 'r--', '-3 dB', 'DisplayName', '半功率电平');
grid on; ylim([-70 2]); xlabel('方位向偏移 (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('方位向响应：-3 dB 宽 %.2f m，名义 %.2f m', wid_x, rho_x_nom));
legend('Location', 'best');
nexttile;
plot(d_y, db_y, 'm-', 'LineWidth', 1.3, 'DisplayName', 'MIMO 距离向点扩展函数'); hold on;
yline(-3, 'r--', '-3 dB', 'DisplayName', '半功率电平');
grid on; ylim([-70 2]); xlabel('距离向偏移 (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('距离向响应：-3 dB 宽 %.2f m，名义 %.2f m', wid_y, rho_y_nom));
legend('Location', 'best');
nexttile;
plot(d_h, db_h0, '--', 'Color', [0.55 0.75 0.60], 'LineWidth', 1.1, ...
    'DisplayName', '高度响应（未加窗）'); hold on;
plot(d_h, db_h, 'Color', [0.10 0.60 0.25], 'LineWidth', 1.3, ...
    'DisplayName', '高度响应（加窗，处理链实际）');
yline(-3, 'r--', '-3 dB', 'DisplayName', '半功率电平');
grid on; ylim([-70 2]); xlabel('高度偏移 (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('高度响应：加窗 -3 dB 宽 %.4f m，未加窗 %.4f m', wid_h, wid_h0));
legend('Location', 'best');

%% 7. 保存数值结果与参数摘要
script_dir = fileparts(mfilename('fullpath'));                 % 脚本所在目录
if isempty(script_dir); script_dir = pwd; end
out_dir = fullfile(script_dir, '..', 'output', 'simulation_output_matlab');   % 结果输出目录（<项目根>/output，与 v2/v3 一致）
if ~exist(out_dir, 'dir'); mkdir(out_dir); end

save(fullfile(out_dir, '三维分维处理结果.mat'), 'cube', 'x_3', 'y_3', 'h_gate', 'tgt_3', ...
    'R_cube', 'err_3', '-v7.3');

fid = fopen(fullfile(out_dir, '仿真参数摘要.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, 'W 波段机载稀疏 MIMO-SAR 三维成像仿真参数摘要（分维处理版）\n');
fprintf(fid, '坐标约定（第 1 版旧约定，与 AMCS 的 x/y 互换）：x 方位向（沿航迹，SAR 孔径）、y 距离向（跨航迹，MIMO 阵元方向）、h 高度向\n');
fprintf(fid, '波形：LFM + 去斜（stretch）；调频带宽 %.0f MHz，脉宽 %.1f us，调频斜率 %.4g Hz/s\n', B_h/1e6, T_p*1e6, K_r);
fprintf(fid, '去斜参数：拍频采样 %.0f MS/s（%d 点），参考斜距 %.1f m，无模糊斜距窗 %.1f m，距离门 %.4f m\n', ...
    f_s/1e6, N_b, R_ref, dR_win, dR_bin);
fprintf(fid, '采样率推导：俯仰波束 %.0f deg -> 照射环带斜距跨度 %.1f m -> 最大拍频 %.2f MHz -> 奈奎斯特下限 %.2f MS/s；取 %.0f MS/s\n', ...
    theta_el, dR_swath, f_b_max/1e6, f_s_min/1e6, f_s/1e6);
fprintf(fid, '时序：PRF %.0f kHz（PRI %.3f us），TDMA %d 时隙，快照率 %.0f Hz（快照 %.2f us，平台前进 %.2f mm）\n', ...
    f_prf/1e3, PRI*1e6, N_slot, f_snap, T_snap*1e6, v_a*T_snap*1e3);
fprintf(fid, '角度分辨率：高度 %.4f m，名义方位向 %.4f m，名义距离向 %.4f m\n', rho_h, rho_x_nom, rho_y_nom);
fprintf(fid, '实测 -3 dB 宽度：高度 %.4f m，方位向 %.4f m，距离向 %.4f m\n', wid_h, wid_x, wid_y);
fprintf(fid, '虚拟通道数 %d，虚拟孔径 %.4f m；方位快照数 %d，合成孔径 %.1f m\n', ...
    numel(y_v), L_v, N_s, L_sar);
fprintf(fid, '方案给出的 0 度波束距离向分辨率：%.4f m\n', rho_doc);
fprintf(fid, '三维目标格式：[方位向 x, 距离向 y, 高度 h, 幅度]\n');
for t_idx = 1:size(tgt_3,1)
    fprintf(fid, '目标 %d：[%.2f, %.2f, %.2f, %.2f]，定位误差 [%.3f, %.3f, %.4f] m\n', ...
        t_idx, tgt_3(t_idx,:), err_3(t_idx,:));
end
fclose(fid);

fprintf('仿真完成，结果写入：%s\n', out_dir);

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
    p_n = mean(abs(x(:)).^2)/10^(snr_dB/10);   % 噪声功率
    y = x + sqrt(p_n/2)*(randn(size(x)) + 1i*randn(size(x)));
end

function psi = range_resp(delta, k_eq, w_t)
%RANGE_RESP 去斜距离压缩的归一化解析响应（加窗 Dirichlet 核）：
%   psi(dR) = sum_n w_t(n)*exp(+1i*2*k_eq_n*dR)/sum(w_t)
% delta 为任意相对斜距行矢量，k_eq 为等价波数偏移列矢量，w_t 为拍频维窗。
    psi = reshape(w_t.'*exp(1i*2*k_eq*delta(:).')/sum(w_t), size(delta));
end

function out = apt_corr(p_ap, dq, factor, window)
%APT_CORR 加窗孔径的归一化复相关 sum_m w_m*exp(1i*factor*p_ap_m*dq)/sum(w)。
    out = reshape(window.'*exp(1i*factor*p_ap*dq(:).')/sum(window), size(dq));
end

function y = db_norm(x, floor_dB)
%DBNORM 按峰值归一化的幅度 dB，并限制显示动态范围。
    a = abs(x);
    peak = max(a(:));
    if peak <= eps; peak = 1; end
    y = max(20*log10(max(a/peak, 1e-12)), floor_dB);
end

function w = width_3db(db, delta)
%WIDTH_3DB 取 -3 dB 以上采样（主瓣）的跨度作为主瓣宽度，网格需关于峰值对称。
    d = delta(db(:) >= -3);
    w = d(end) - d(1);
end
