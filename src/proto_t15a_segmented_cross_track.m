%% 原型 #15a：跨航迹分段合成（成立条件 + 分辨率代价）
% 问题（ticket #15 第 1 条）：跨航迹阵列名义口径 1.6 m，在近距越菲涅尔门限
%   （D_ap^2 <= R*lambda，非聚焦有效孔径 L_e = sqrt(R*lambda)）后，拆成两段 0.8 m 再合成
%   是否成立？给出成立条件与分辨率代价。
%
% 方法（跨航迹一维，自包含；本票 carve out 不含运动误差）：
%   真值   = 球面波精确匹配滤波，逐 VPC 用 r_v = sqrt((x_v-x_t)^2 + R^2)
%   对照 A = 全孔径平面波（线性相位：对阵列中心一阶展开）—— 越门限后应退化
%   对照 B = 分段平面波 + 段间相干合成（N_seg = 2 / 4）；另列段间非相干合成，作分辨率代价对照
%   观测量 = 跨航迹 -3 dB 宽、PSLR、与真值的复相关、峰值损失、峰值定位误差
%   加窗口径 = 主扫描用「整孔径 Hann」（沿用 v5 跨航迹）；段数代价一节另用「均匀加权」，
%             以便把「相干 = 全孔径 / 非相干 = N_seg x 单段」这条定律干净地量出来。
%
% 口径（一档一结）：
%   菲涅尔边缘双程相位  Phi = pi*D^2/(2*R*lambda)（即 ADR-0001 的双程路差 D^2/(4R) 形式），
%   门限 Phi <= pi/2  <=>  D^2 <= R*lambda  <=>  D <= L_e。
%   本票结论属「静态菲涅尔门限（ADR-0001）」，不是 R1/R2/R3 中任一残差档。
%   判据「-3 dB 主瓣增宽 <= 10%」只借用 ticket #22（R3）的**观测量定义**（聚焦质量），
%   不构成跨对象套用：R3 的对象是地面细支路残余相位，本票的对象是跨航迹阵列的平面波处理。
%
% 运行：cd('<项目根>/src'); proto_t15a_segmented_cross_track
% 产出：output/simulation_output_matlab_v4/ 下
%       t15a_系统模型.png、t15a_分段恢复.png、t15a_剖面对照.png、t15a_分辨率代价.png（追踪）
%       t15a_运行日志.txt（UTF-8，追踪；Windows 控制台为 GBK，不作准）
%       t15a_分段合成.mat（被 gitignore，不提交）

clear; clc; close all;
rng(20261015, 'twister');                                  % 固定随机种子（本票主链路无噪）
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 10);
t_script   = tic;                                          % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));              % 脚本所在目录
out_root   = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
if ~isfolder(out_root), mkdir(out_root); end
log_path   = fullfile(out_root, 't15a_运行日志.txt');        % 实测日志（UTF-8）
fid        = fopen(log_path, 'w', 'n', 'UTF-8');            % UTF-8 日志句柄（日志为准）
assert(fid > 0, '无法打开 UTF-8 日志文件：%s', log_path);
say(fid, '=== ticket #15a：跨航迹分段合成（成立条件 + 分辨率代价）===\n');

%% 1. 参数与阵列几何（项目基准，勿改）
c_0      = 299792458;                                      % 真空光速 (m/s)
f_c      = 93.6e9;                                         % 载波中心频率 (Hz)
B_r      = 150e6;                                          % 距离向带宽 (Hz)
lambda_c = c_0/f_c;                                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                                  % 中心波数 (rad/m)
H_p      = 5000;                                           % 平台高度 (m)
v_a      = 41.6666667;                                     % 沿航迹速度 (m/s)
f_prf    = 66e3;                                           % 硬件 PRF (Hz)
N_slot   = 24;                                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                                   % 方位快照率 (Hz)
dy_snap  = 0.015625;                                       % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p-3.0];                           % 目标 [x 跨航迹, y 方位, z 距离] (m)
x_t      = tgt(1); y_t = tgt(2); z_t = tgt(3);
R_0      = sqrt(x_t^2 + z_t^2);                            % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);                        % 方位 3 dB 场波束宽度 (rad)
L_illum  = 2*H_p*tan(theta_az/2);                          % 沿航迹照射区长度 (m)

d_rx = 0.060; x_rx = (0:23).'*d_rx;                        % 接收阵元跨航迹位置 (m)
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015 0.030 0.045 0.060 1.325 1.340 1.355 1.370 ...
         1.390 1.405 1.420 1.435 1.455 1.470 1.485 1.500].';  % 发射阵元跨航迹位置 (m)
x_v  = (x_tx + x_rx.')/2; x_v = x_v(:);                    % 576 个虚拟相位中心跨航迹位置 (m)
N_vpc = numel(x_v);                                        % VPC 数
w_x  = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));  % 整孔径 Hann 加权（沿用 v5）
w_x  = w_x/sum(w_x);                                       % 归一到单位相干增益
w_u  = ones(N_vpc,1)/N_vpc;                                % 均匀加权（干净定律对照用）

D_ap    = max(x_v) - min(x_v);                             % 实际 VPC 跨航迹跨度 (m)
D_ap_tx = max(x_tx) - min(x_tx);                           % 发射阵名义口径 (m)
phi_fres = @(D,R) pi*D.^2./(2*R*lambda_c);                 % 菲涅尔边缘双程相位 (rad)
rho_x    = @(R,D) lambda_c*R/(2*D);                        % 跨航迹一阶零点半边宽 (m)
w3_hann  = @(R,D) 0.886*1.62*rho_x(R,D);                   % Hann 窗 -3 dB 宽度解析参考 (m)
w3_rect  = @(R,D) 0.886*rho_x(R,D);                        % 矩形窗 -3 dB 宽度解析参考 (m)

%% 2. 解析期望与 TDD 断言（先写期望，后实现）
L_e      = sqrt(R_0*lambda_c);                             % R_0 处非聚焦有效孔径 (m)
R_thr_1  = D_ap^2/lambda_c;                                % 全孔径（1 段）可用下限 (m)
R_thr_1t = D_ap_tx^2/lambda_c;                             % 按名义 1.615 m 口径的门限 (m)
R_thr_2  = (D_ap/2)^2/lambda_c;                            % 两段（每段 D_ap/2）可用下限 (m)
R_thr_4  = (D_ap/4)^2/lambda_c;                            % 四段（每段 D_ap/4）可用下限 (m)

assert(abs(L_e - 4.001) < 0.01, 'R_0 处 L_e 应为 4.001 m。');
assert(abs(R_thr_1 - 700) < 5,  'D_ap^2/lambda 应按 1.4975 m 给约 700 m。');
assert(abs(R_thr_1t - 814) < 3, '名义 1.615 m 口径门限应给约 814 m。');
assert(abs(R_thr_2 - 175) < 3,  '两段门限应按 0.749 m 给约 175 m。');
assert(abs(R_thr_4 - 44) < 2,   '四段门限应按 0.374 m 给约 44 m。');
assert(abs(phi_fres(L_e, R_0)/pi - 0.5) < 1e-9, 'D = L_e 处边缘相位应恰为 pi/2（门限与相位公式互为定义）。');
assert(abs(phi_fres(D_ap, R_thr_1)/pi - 0.5) < 1e-9, '门限 R_thr_1 处全孔径边缘相位应为 pi/2。');
assert(abs(w3_hann(5000, D_ap) - 7.68) < 0.15, 'Hann -3 dB 解析参考应复现 v5 的 7.68 m。');
assert(phi_fres(D_ap, 5000)/pi < 0.08, '5 km 处全孔径应远在门限内侧。');
assert(phi_fres(D_ap, 300)/pi > 1.0,  '300 m 处全孔径应越门限（边缘相位 > pi）。');
assert(phi_fres(D_ap/2, 300)/pi < 0.30, '300 m 处每段应分别在门限内侧。');
assert(abs(phi_fres(D_ap,500)/phi_fres(D_ap,1000) - 2) < 1e-9, '边缘相位应随 R 反比。');

say(fid, 'lambda_c = %.4f mm，R_0 = %.1f m，L_e = %.3f m\n', lambda_c*1e3, R_0, L_e);
say(fid, '跨航迹：VPC 跨度 D_ap = %.4f m（%d 个 VPC；整孔径 Hann 加权）；发射阵名义口径 %.3f m\n', ...
    D_ap, N_vpc, D_ap_tx);
say(fid, ['门限（D^2 <= R*lambda）：全孔径 1 段 R >= %.0f m（按 D_ap）/ %.0f m（按名义 %.3f m）；' ...
    '两段 R >= %.0f m；四段 R >= %.0f m\n'], R_thr_1, R_thr_1t, D_ap_tx, R_thr_2, R_thr_4);
say(fid, ['跨航迹 -3 dB 参考：矩形窗 0.886*lambda*R/(2*D)（R_0 处 %.3f m）；' ...
    'Hann 窗 x1.62（R_0 处 %.3f m）\n'], w3_rect(R_0,D_ap), w3_hann(R_0,D_ap));

%% 3. 三维系统模型图（AMCS：飞机 + 航线 + 目标 + 地面 + 高度/斜距/地距辅助线 + 阵列方向）
K_zoom = 60;                                               % 目标横向偏移放大倍数（示意）
A_zoom = 200;                                              % 阵列跨航迹放大倍数（示意）
X_arr  = (x_v - mean(x_v))*A_zoom;                         % 阵列显示坐标（沿 x，放大）
y_arr  = -L_illum/2;                                       % 阵列显示位置：航线起点
figure('Name', 'AMCS 三维系统模型（跨航迹分段合成）', 'Color', 'w', ...
    'Position', [80, 60, 1160, 780]);
hold on;
patch([-400 260 260 -400], [-L_illum/2 -L_illum/2 L_illum/2 L_illum/2], H_p*[1 1 1 1], ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
h_path = plot3(zeros(2,1), [-L_illum/2; L_illum/2], [0; 0], '-', ...
    'Color', [0.10 0.35 0.70], 'LineWidth', 1.8);
quiver3(0, L_illum/5, 0, 0, L_illum/9, 0, 0, 'Color', [0.10 0.35 0.70], ...
    'LineWidth', 2, 'MaxHeadSize', 0.8, 'HandleVisibility', 'off');
L_ico = 0.014*H_p;                                         % 飞机图标长度尺度 (m)
V_j = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
       -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];
V_j = [-V_j(:,2), V_j(:,1), V_j(:,3)]*L_ico;               % 机头由 +x 旋到 +y（航向）
h_jet = patch('Vertices', V_j, 'Faces', [1,2,3; 4,5,6; 7,8,9; 10,11,12], ...
    'FaceColor', [0.20,0.35,0.50], 'EdgeColor', [0.10,0.15,0.20]);
h_tgt = plot3(x_t*K_zoom, y_t*K_zoom, z_t, 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.90,0.25,0.15], 'MarkerEdgeColor', 'k');
h_los = plot3([0, x_t*K_zoom], [0, y_t*K_zoom], [0, z_t], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.6);
h_aux = plot3([0,0,x_t*K_zoom], [0,0,y_t*K_zoom], [0,H_p,H_p], '--', ...
    'Color', [0.35,0.35,0.35], 'LineWidth', 1.2);
seg2 = double(x_v > mean(x_v)) + 1;                        % 两段标号（段界 = 阵列中心）
h_s1 = plot3(X_arr(seg2==1), y_arr*ones(sum(seg2==1),1), zeros(sum(seg2==1),1), '.', ...
    'Color', [0.10,0.55,0.25], 'MarkerSize', 8);
h_s2 = plot3(X_arr(seg2==2), y_arr*ones(sum(seg2==2),1), zeros(sum(seg2==2),1), '.', ...
    'Color', [0.70,0.20,0.65], 'MarkerSize', 8);
plot3([min(X_arr) max(X_arr)], y_arr*[1 1], [0 0], '-', 'Color', [0.30,0.30,0.35], ...
    'LineWidth', 1.6, 'HandleVisibility', 'off');
plot3([0 x_t*K_zoom], [y_arr y_t*K_zoom], [0 z_t], ':', 'Color', [0.45,0.45,0.45], ...
    'LineWidth', 1.0, 'HandleVisibility', 'off');
text(-380, y_arr-30, 260, sprintf('跨航迹阵列（沿 x，放大 %d 倍）\n%.4f m = 2 x %.3f m 两段', ...
    A_zoom, D_ap, D_ap/2));
text(60, -20, -220, '飞机（图标放大）');
text(30, L_illum/3, 300, '航向 v_a');
text(x_t*K_zoom+30, y_t*K_zoom, z_t, '目标（横向偏移放大 60 倍）');
text(20, 10, 3900, sprintf('H_p = %.1f km', H_p/1e3));
text(x_t*K_zoom*0.85, y_t*K_zoom*2.4, 3200, sprintf('斜距 R = %.2f km', R_0/1e3));
xlabel('x：跨航迹 / MIMO 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向 / 斜距（向下为正）(m)');
title('AMCS 三维系统模型：跨航迹阵列（1.4975 m = 2 x 0.749 m）与目标斜距 R');
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_s1, h_s2], ...
    {'飞机', '航线', '目标', '斜距视线', '高度/地距辅助线', '阵列第 1 段', '阵列第 2 段'}, ...
    'Location', 'northeastoutside');
xlim([-420 300]); ylim([-330 330]); zlim([-320 5400]);
view(35, 44); set(gca, 'ZDir', 'reverse'); grid on; box on;
exportgraphics(gcf, fullfile(out_root, 't15a_系统模型.png'));

%% 4. 扫斜距 R：真值 / 全孔径平面波 / 分段相干 / 分段非相干（整孔径 Hann）
R_scan = [300 500 800 1000 1500 2800 5000];                % 斜距扫描 (m)
Seg_coh = [1 2 4];                                         % 相干合成段数
Seg_nc  = [2 4];                                           % 非相干合成段数
lab = {'真值(球面)', '1段(全孔径平面波)', '2段相干', '4段相干', '2段非相干', '4段非相干'};
nR    = numel(R_scan);
nCol  = numel(lab);
w3_A  = NaN(nR, nCol);                                     % -3 dB 宽 (m)
pk_A  = NaN(nR, nCol);                                     % 峰值相对真值 (dB)
cr_A  = NaN(nR, nCol);                                     % 与真值复相关（非相干按幅度）
sl_A  = NaN(nR, nCol);                                     % 最高旁瓣 (dB)
px_A  = NaN(nR, nCol);                                     % 峰值定位误差 (m)
phi_A = NaN(nR, 1);                                        % 全孔径边缘相位 (rad)

say(fid, '\n=== 4. 跨航迹分段合成：扫斜距 R（目标 x_t = %.1f m，整孔径 Hann）===\n', x_t);
for iR = 1:nR
    R_k    = R_scan(iR);
    span_g = 8*rho_x(R_k, D_ap);                           % 输出窗口半宽 = 8 倍全孔径分辨率 (m)
    x_g    = x_t + linspace(-span_g, span_g, 1201).';      % 跨航迹输出网格 (m)
    s_v    = exp(-1i*2*k_c*sqrt((x_v-x_t).^2 + R_k^2));    % 回波（单位幅度，双程球面相位）
    assert(all(abs(abs(s_v)-1) < 1e-12), '回波应为有限单位幅度。');

    I_t  = mf_x(s_v, x_v, w_x, x_g, k_c, R_k, "sphere", 1, "global");   % 真值：球面精确匹配滤波
    pk_ref = max(abs(I_t));
    assert(abs(x_g(find(abs(I_t) == pk_ref, 1)) - x_t) < 1e-9, '真值峰值应落在目标跨航迹位置。');
    cur  = {I_t};
    for n = Seg_coh, cur{end+1} = mf_x(s_v, x_v, w_x, x_g, k_c, R_k, "segment",    n, "global"); end %#ok<SAGROW>
    for n = Seg_nc,  cur{end+1} = mf_x(s_v, x_v, w_x, x_g, k_c, R_k, "incoherent", n, "global"); end %#ok<SAGROW>
    for c = 1:nCol
        [w3_A(iR,c), sl_A(iR,c)] = psf_metrics(x_g, cur{c});
        pk_A(iR,c) = 20*log10(max(abs(cur{c}))/pk_ref);
        if c >= nCol-1                                          % 非相干：幅度剖面与 |真值| 比
            pr = abs(cur{c});
            cr_A(iR,c) = abs(abs(I_t)'*pr)/(norm(I_t)*norm(pr));
        else
            cr_A(iR,c) = abs(I_t'*cur{c})/(norm(I_t)*norm(cur{c}));
        end
        [~, i0]    = max(abs(cur{c}));
        px_A(iR,c) = x_g(i0) - x_t;
    end
    phi_A(iR) = phi_fres(D_ap, R_k);
    assert(abs(cr_A(iR,1) - 1) < 1e-9, '真值列应自洽（与自身复相关 = 1）。');
end

say(fid, '\n[4.1 分辨率：-3 dB 宽 (m)]\n');
say(fid, '%-8s %-8s %-9s %-10s %-9s %-9s %-10s %-10s\n', 'R(m)', 'Phi/pi', ...
    '真值', '1段平面波', '2段相干', '4段相干', '2段非相干', '4段非相干');
for iR = 1:nR
    say(fid, '%-8.0f %-8.3f %-9.3f %-10.3f %-9.3f %-9.3f %-10.3f %-10.3f\n', R_scan(iR), ...
        phi_A(iR)/pi, w3_A(iR,1), w3_A(iR,2), w3_A(iR,3), w3_A(iR,4), w3_A(iR,5), w3_A(iR,6));
end
say(fid, '\n[4.2 峰值相对真值 (dB)]\n');
say(fid, '%-8s %-10s %-9s %-9s %-10s %-10s\n', 'R(m)', '1段平面波', ...
    '2段相干', '4段相干', '2段非相干', '4段非相干');
for iR = 1:nR
    say(fid, '%-8.0f %-10.2f %-9.2f %-9.2f %-10.2f %-10.2f\n', R_scan(iR), ...
        pk_A(iR,2), pk_A(iR,3), pk_A(iR,4), pk_A(iR,5), pk_A(iR,6));
end
say(fid, '\n[4.3 与真值复相关（非相干行按幅度剖面）]\n');
say(fid, '%-8s %-10s %-9s %-9s %-10s %-10s\n', 'R(m)', '1段平面波', ...
    '2段相干', '4段相干', '2段非相干', '4段非相干');
for iR = 1:nR
    say(fid, '%-8.0f %-10.4f %-9.4f %-9.4f %-10.4f %-10.4f\n', R_scan(iR), ...
        cr_A(iR,2), cr_A(iR,3), cr_A(iR,4), cr_A(iR,5), cr_A(iR,6));
end
say(fid, '\n[4.4 最高旁瓣 (dB)]\n');
say(fid, '%-8s %-9s %-10s %-9s %-9s %-10s %-10s\n', 'R(m)', '真值', '1段平面波', '2段相干', ...
    '4段相干', '2段非相干', '4段非相干');
for iR = 1:nR
    say(fid, '%-8.0f %-9.1f %-10.1f %-9.1f %-9.1f %-10.1f %-10.1f\n', R_scan(iR), ...
        sl_A(iR,1), sl_A(iR,2), sl_A(iR,3), sl_A(iR,4), sl_A(iR,5), sl_A(iR,6));
end

% 关键断言（门限内 / 越门限 / 分段恢复）
[~, iR5] = min(abs(R_scan-5000)); [~, iR3] = min(abs(R_scan-300));
assert(cr_A(iR5,2) > 0.999 && w3_A(iR5,2)/w3_A(iR5,1) < 1.01, ...
    '5 km 处全孔径平面波应与真值几乎一致（远在门限内）。');
assert(w3_A(iR3,2)/w3_A(iR3,1) > 1.20 && pk_A(iR3,2) < -1.0 && cr_A(iR3,2) < 0.97, ...
    '300 m 处全孔径平面波应明显退化（增宽 > 20%、峰值损失 > 1 dB、复相关 < 0.97）。');
assert(w3_A(iR3,3)/w3_A(iR3,1) < 1.10 && cr_A(iR3,3) > 0.95, ...
    '300 m 处两段相干合成应恢复全孔径分辨率与真值相关性。');
assert(abs(pk_A(iR3,5) - (-10*log10(2))) < 0.3, '两段等权非相干峰值损失应为 -3.0 dB。');
assert(w3_A(iR3,5)/w3_A(iR3,3) > 1.15 && w3_A(iR3,6)/w3_A(iR3,4) > w3_A(iR3,5)/w3_A(iR3,3), ...
    '非相干合成的分辨率应劣于相干合成，且随段数继续变差。');

figure('Name', '分段合成：越门限退化与恢复', 'Color', 'w', 'Position', [80, 60, 1060, 440]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cmap = lines(nCol);
nexttile; hold on;
yline(0, 'k:', 'HandleVisibility', 'off');
for c = 2:nCol
    plot(R_scan, pk_A(:,c), 'o-', 'Color', cmap(c,:), 'LineWidth', 1.5);
end
xline(R_thr_1, 'r--', sprintf('全孔径门限 %.0f m', R_thr_1), 'LineWidth', 1.2, 'LabelOrientation', 'horizontal');
xline(R_thr_2, 'b:',  sprintf('两段门限 %.0f m', R_thr_2), 'LineWidth', 1.2, 'LabelOrientation', 'horizontal');
set(gca, 'XScale', 'log'); grid on; ylim([-14 1]);
xlabel('目标斜距 R (m)'); ylabel('峰值相对真值 (dB)');
title('越门限：全孔径平面波退化，分段相干恢复');
legend(lab(2:end), 'Location', 'southeast', 'FontSize', 8);
nexttile; hold on;
plot(R_scan, w3_A(:,1), 'k-', 'LineWidth', 1.8);
for c = 2:nCol
    plot(R_scan, w3_A(:,c), 'o--', 'Color', cmap(c,:), 'LineWidth', 1.4);
end
plot(R_scan, rho_x(R_scan,D_ap), ':', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
set(gca, 'XScale', 'log', 'YScale', 'log'); grid on;
xlabel('目标斜距 R (m)'); ylabel('跨航迹 -3 dB 宽 (m)');
title('分辨率：相干恢复到全孔径，非相干停在单段');
legend([{'真值'}, lab(2:end), {'\lambdaR/(2D_{ap})'}], 'Location', 'northwest', 'FontSize', 8);
exportgraphics(gcf, fullfile(out_root, 't15a_分段恢复.png'));

%% 5. 失效点定位（细扫 R，Hann 与均匀两种加权）与解析门限对照
R_fine = logspace(log10(250), log10(6000), 40).';          % 细扫斜距 (m)
nF = numel(R_fine);
w1_f = NaN(nF,1); wT_f = NaN(nF,1);                        % Hann：1 段 / 真值 宽度
w1_u = NaN(nF,1); wT_u = NaN(nF,1);                        % 均匀：1 段 / 真值 宽度
for iF = 1:nF
    R_k = R_fine(iF);
    span_g = 6*rho_x(R_k, D_ap);
    x_g = x_t + linspace(-span_g, span_g, 601).';
    s_v = exp(-1i*2*k_c*sqrt((x_v-x_t).^2 + R_k^2));
    wT_f(iF) = psf_metrics(x_g, mf_x(s_v, x_v, w_x, x_g, k_c, R_k, "sphere",  1, "global"));
    w1_f(iF) = psf_metrics(x_g, mf_x(s_v, x_v, w_x, x_g, k_c, R_k, "segment", 1, "global"));
    wT_u(iF) = psf_metrics(x_g, mf_x(s_v, x_v, w_u, x_g, k_c, R_k, "sphere",  1, "global"));
    w1_u(iF) = psf_metrics(x_g, mf_x(s_v, x_v, w_u, x_g, k_c, R_k, "segment", 1, "global"));
end
gain_f = w1_f./wT_f;                                       % Hann：1 段相对真值的增宽倍数
gain_u = w1_u./wT_u;                                       % 均匀：同上
ifail_f = find(gain_f >= 1.10, 1, 'last');                 % 增宽 >= 10% 的最大 R（越门限侧）
ifail_u = find(gain_u >= 1.10, 1, 'last');
if isempty(ifail_f), R_fail_f = NaN; else, R_fail_f = R_fine(ifail_f); end
if isempty(ifail_u), R_fail_u = NaN; else, R_fail_u = R_fine(ifail_u); end
say(fid, '\n=== 5. 全孔径失效点（判据：-3 dB 主瓣增宽 >= 10%%，借 #22 的观测量定义）===\n');
say(fid, '解析门限 R_thr（按均匀照射的 D_ap^2 <= R*lambda）= %.0f m\n', R_thr_1);
say(fid, '整孔径 Hann（v5 口径）：R_fail = %.0f m（边缘相位 %.3f pi、增宽 %.3f 倍），比值 %.3f\n', ...
    R_fail_f, phi_fres(D_ap,R_fail_f)/pi, interp1(R_fine,gain_f,R_fail_f), R_fail_f/R_thr_1);
say(fid, '均匀加权（解析口径）：R_fail = %.0f m（边缘相位 %.3f pi、增宽 %.3f 倍），比值 %.3f\n', ...
    R_fail_u, phi_fres(D_ap,R_fail_u)/pi, interp1(R_fine,gain_u,R_fail_u), R_fail_u/R_thr_1);
say(fid, '门限 R_thr 处实测增宽：Hann %.3f 倍 / 均匀 %.3f 倍（Hann 下解析门限更保守）\n', ...
    interp1(R_fine, gain_f, R_thr_1), interp1(R_fine, gain_u, R_thr_1));
say(fid, '\n[5.1 细扫明细：R(m) | Phi/pi | 增宽倍数 Hann | 增宽倍数 均匀]\n');
for iF = 1:nF
    say(fid, '%-7.0f %-8.3f %-14.4f %-14.4f\n', R_fine(iF), ...
        phi_fres(D_ap, R_fine(iF))/pi, gain_f(iF), gain_u(iF));
end
assert(R_fail_f > 0.35*R_thr_1 && R_fail_f <= R_fail_u && R_fail_u < 1.15*R_thr_1, ...
    '失效点应满足 0.35*R_thr < R_fail(Hann) <= R_fail(均匀) < 1.15*R_thr。');

figure('Name', '全孔径失效点：加权方式的影响', 'Color', 'w', 'Position', [80, 60, 660, 440]);
hold on;
plot(R_fine, gain_f, 'o-', 'Color', [0.10 0.35 0.70], 'LineWidth', 1.5, 'MarkerSize', 4);
plot(R_fine, gain_u, 's-', 'Color', [0.85 0.55 0.10], 'LineWidth', 1.5, 'MarkerSize', 4);
yline(1.10, 'r--', '判据：增宽 10%', 'LineWidth', 1.2);
xline(R_thr_1, 'k:', sprintf('解析门限 %.0f m', R_thr_1), 'LineWidth', 1.2, 'LabelOrientation', 'horizontal');
set(gca, 'XScale', 'log'); grid on;
xlabel('目标斜距 R (m)'); ylabel('全孔径平面波 / 真值 的 -3 dB 增宽倍数');
title('全孔径失效点：整孔径 Hann 比解析门限更靠内（边缘加权缩短有效口径）');
legend({'整孔径 Hann（v5 口径）','均匀加权（解析口径）'}, 'Location', 'northwest');
exportgraphics(gcf, fullfile(out_root, 't15a_失效点.png'));

%% 6. 剖面与分辨率代价（段数扫描）
R_prof = 300;                                              % 越门限的工作斜距 (m)
span_p = 8*rho_x(R_prof, D_ap);
x_p    = x_t + linspace(-span_p, span_p, 1201).';
s_p    = exp(-1i*2*k_c*sqrt((x_v-x_t).^2 + R_prof^2));
P_t = mf_x(s_p, x_v, w_x, x_p, k_c, R_prof, "sphere",     1, "global");
P_1 = mf_x(s_p, x_v, w_x, x_p, k_c, R_prof, "segment",    1, "global");
P_2 = mf_x(s_p, x_v, w_x, x_p, k_c, R_prof, "segment",    2, "global");
P_n = mf_x(s_p, x_v, w_x, x_p, k_c, R_prof, "incoherent", 2, "global");
w3_tH = psf_metrics(x_p, P_t);                             % 真值 Hann -3 dB 宽 (m)
figure('Name', '跨航迹剖面（R = 300 m，越门限）', 'Color', 'w', 'Position', [80, 60, 700, 460]);
hold on;
plot(x_p-x_t, 20*log10(abs(P_t)/max(abs(P_t)) + 1e-12), 'k-',  'LineWidth', 1.8);
plot(x_p-x_t, 20*log10(abs(P_1)/max(abs(P_t)) + 1e-12), '-',   'Color', [0.85 0.35 0.10], 'LineWidth', 1.5);
plot(x_p-x_t, 20*log10(abs(P_2)/max(abs(P_t)) + 1e-12), '--',  'Color', [0.10 0.55 0.25], 'LineWidth', 1.5);
plot(x_p-x_t, 20*log10(abs(P_n)/max(abs(P_t)) + 1e-12), ':',   'Color', [0.70 0.20 0.65], 'LineWidth', 1.8);
yline(-3, 'k:', '-3 dB', 'HandleVisibility', 'off'); grid on; ylim([-40 2]);
xlabel('跨航迹偏移 x - x_t (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('R = %d m（全孔径边缘相位 %.2f\\pi）：全孔径门限 %.0f m，已越限', ...
    R_prof, phi_fres(D_ap,R_prof)/pi, R_thr_1));
legend({'真值(球面)','1 段(全孔径平面波)','2 段相干','2 段非相干'}, 'Location', 'southwest');
exportgraphics(gcf, fullfile(out_root, 't15a_剖面对照.png'));

Seg_list = [1 2 4 8 16];                                   % 段数扫描
nS = numel(Seg_list);
w3_cH = NaN(nS,1); w3_nH = NaN(nS,1); pk_nH = NaN(nS,1);   % 整孔径 Hann
w3_cU = NaN(nS,1); w3_nU = NaN(nS,1); pk_nU = NaN(nS,1);   % 均匀加权（定律对照）
w3_tU = NaN(nS,1);                                         % 均匀真值宽 (m)
for iS = 1:nS
    D_s = D_ap/Seg_list(iS);                               % 本段跨度 (m)
    x_s = x_t + linspace(-4*rho_x(R_prof, D_s), 4*rho_x(R_prof, D_s), 1601).';
    s_s = exp(-1i*2*k_c*sqrt((x_v-x_t).^2 + R_prof^2));
    I_cH = mf_x(s_s, x_v, w_x, x_s, k_c, R_prof, "segment",    Seg_list(iS), "global");
    I_nH = mf_x(s_s, x_v, w_x, x_s, k_c, R_prof, "incoherent", Seg_list(iS), "global");
    w3_cH(iS) = psf_metrics(x_s, I_cH); w3_nH(iS) = psf_metrics(x_s, I_nH);
    pk_nH(iS) = 20*log10(max(abs(I_nH))/max(abs(I_cH)));
    w3_tU(iS) = psf_metrics(x_s, mf_x(s_s, x_v, w_u, x_s, k_c, R_prof, "sphere",     1, "global"));
    I_cU = mf_x(s_s, x_v, w_u, x_s, k_c, R_prof, "segment",    Seg_list(iS), "global");
    I_nU = mf_x(s_s, x_v, w_u, x_s, k_c, R_prof, "incoherent", Seg_list(iS), "global");
    w3_cU(iS) = psf_metrics(x_s, I_cU); w3_nU(iS) = psf_metrics(x_s, I_nU);
    pk_nU(iS) = 20*log10(max(abs(I_nU))/max(abs(I_cU)));
    assert(abs(w3_tU(iS)/w3_rect(R_prof, D_ap) - 1) < 0.06, ...
        '均匀加权真值宽应与 0.886*lambda*R/(2*D_ap) 一致（6% 内）。');
end
say(fid, '\n=== 6. 分辨率代价（R = %d m）===\n', R_prof);
say(fid, '真值 -3 dB：整孔径 Hann %.3f m（解析 %.3f）、均匀 %.3f m（解析 %.3f）\n', ...
    w3_tH, w3_hann(R_prof,D_ap), w3_tU(1), w3_rect(R_prof,D_ap));
say(fid, '%-7s %-9s %-11s | %-11s %-11s %-9s %-10s | %-11s %-11s %-9s %-10s\n', ...
    'N_seg', 'D_seg(m)', 'Phi_seg/pi', 'Hann:相干', 'Hann:非相干', 'Hann:比', 'Hann:峰值', ...
    '均匀:相干', '均匀:非相干', '均匀:比/真值', '均匀:峰值');
for iS = 1:nS
    say(fid, '%-7d %-9.4f %-11.3f | %-11.3f %-11.3f %-9.2f %-10.2f | %-11.3f %-11.3f %-9.2f %-10.2f\n', ...
        Seg_list(iS), D_ap/Seg_list(iS), phi_fres(D_ap/Seg_list(iS),R_prof)/pi, ...
        w3_cH(iS), w3_nH(iS), w3_nH(iS)/w3_cH(iS), pk_nH(iS), ...
        w3_cU(iS), w3_nU(iS), w3_nU(iS)/w3_tU(iS), pk_nU(iS));
end
say(fid, '（比 = 非相干/相干；均匀:比/真值 = 非相干宽 / 全孔径均匀真值宽，理论 = N_seg）\n');
say(fid, '均匀加权非相干峰值损失理论 = -10log10(N_seg)；实测（1/2/4/8/16 段）：%.2f / %.2f / %.2f / %.2f / %.2f dB\n', ...
    pk_nU);
assert(all(w3_cU(2:end)./w3_tU(2:end) < 1.05), ...
    '相干合成（均匀加权，N >= 2）应恢复到全孔径（<= 1.05 倍真值）。');
assert(all(abs(w3_nU(2:end)./(w3_tU(2:end).*Seg_list(2:end).') - 1) < 0.15), ...
    '非相干合成的分辨率应约为单段宽 = N_seg x 全孔径（15% 容差）。');
assert(all(abs(pk_nU + 10*log10(Seg_list(:))) < 0.5), ...
    '非相干峰值损失应约为 -10log10(N_seg) dB。');
assert(all(pk_nH(2:end) < -2.5), 'Hann 加权非相干峰值损失应显著（> 2.5 dB）。');

figure('Name', '分辨率代价：相干 vs 非相干', 'Color', 'w', 'Position', [80, 60, 1000, 440]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on;
plot(Seg_list, w3_cU, 'o-', 'Color', [0.10 0.55 0.25], 'LineWidth', 1.6, 'MarkerFaceColor', 'w');
plot(Seg_list, w3_nU, 's-', 'Color', [0.70 0.20 0.65], 'LineWidth', 1.6, 'MarkerFaceColor', 'w');
plot(Seg_list, w3_cH, 'o--', 'Color', [0.10 0.35 0.70], 'LineWidth', 1.3, 'MarkerFaceColor', 'w');
plot(Seg_list, w3_nH, 's--', 'Color', [0.85 0.55 0.10], 'LineWidth', 1.3, 'MarkerFaceColor', 'w');
plot(Seg_list, w3_rect(R_prof, D_ap)*Seg_list(:), 'k:', 'LineWidth', 1.3);
plot(Seg_list, w3_hann(R_prof, D_ap)*ones(nS,1), 'k--', 'LineWidth', 1.2);
set(gca, 'XScale', 'log', 'YScale', 'log'); grid on;
xlabel('段数 N_{seg}'); ylabel('跨航迹 -3 dB 宽 (m)');
title(sprintf('R = %d m：相干 = 全孔径，非相干 = N_{seg} x 单段', R_prof));
legend({'相干(均匀)','非相干(均匀)','相干(Hann)','非相干(Hann)', ...
    '均匀：N_{seg}x 全孔径','Hann：全孔径'}, 'Location', 'northwest', 'FontSize', 8);
nexttile; hold on;
plot(Seg_list, pk_nU, 's-', 'Color', [0.70 0.20 0.65], 'LineWidth', 1.6, 'MarkerFaceColor', 'w');
plot(Seg_list, pk_nH, 's--', 'Color', [0.85 0.55 0.10], 'LineWidth', 1.4, 'MarkerFaceColor', 'w');
plot(Seg_list, -10*log10(Seg_list), 'k--', 'LineWidth', 1.2);
set(gca, 'XScale', 'log'); grid on;
xlabel('段数 N_{seg}'); ylabel('非相干峰值相对相干 (dB)');
title('非相干峰值损失 \approx -10log_{10}N_{seg}（幅度 1/\surdN，即 \surdN 损失）');
legend({'均匀加权','整孔径 Hann','-10log_{10}N_{seg}'}, 'Location', 'southwest', 'FontSize', 8);
exportgraphics(gcf, fullfile(out_root, 't15a_分辨率代价.png'));

%% 7. 结论、导出与日志收尾
say(fid, '\n=== 7. 结论 ===\n');
say(fid, '① 成立条件：每段跨度 D_seg 满足 D_seg^2 <= R*lambda（D_seg <= L_e = sqrt(R*lambda)），\n');
say(fid, '   等价于每段边缘双程菲涅尔相位 Phi_seg = pi*D_seg^2/(2*R*lambda) <= pi/2；\n');
say(fid, '   且段间必须相干（用逐段中心斜距作参考相位）。段数下界 N_seg >= D_ap/sqrt(R*lambda)。\n');
say(fid, '② 实测失效点：整孔径 Hann %.0f m、均匀加权 %.0f m，解析门限 %.0f m（比值 %.2f / %.2f）。\n', ...
    R_fail_f, R_fail_u, R_thr_1, R_fail_f/R_thr_1, R_fail_u/R_thr_1);
say(fid, ['   %d m 处：1 段增宽 %.2f 倍、复相关 %.4f、峰值损失 %.2f dB；' ...
    '2 段相干增宽 %.2f 倍、复相关 %.4f、峰值损失 %.2f dB。\n'], ...
    R_prof, w3_A(iR3,2)/w3_A(iR3,1), cr_A(iR3,2), pk_A(iR3,2), ...
    w3_A(iR3,3)/w3_A(iR3,1), cr_A(iR3,3), pk_A(iR3,3));
say(fid, '③ 分辨率代价：相干合成回到全孔径（均匀加权与真值差 <= 5%%，Hann 与真值差 %.1f%%@2 段）；\n', ...
    100*(w3_A(iR3,3)/w3_A(iR3,1)-1));
say(fid, '   非相干合成的分辨率停在单段 = N_seg x 全孔径（均匀加权实测比值 %.2f-%.2f / 理论 %.0f-%.0f），\n', ...
    min(w3_nU(2:end)./w3_tU(2:end)), max(w3_nU(2:end)./w3_tU(2:end)), min(Seg_list(2:end)), max(Seg_list));
say(fid, '   峰值损失 -10log10(N_seg) dB（幅度 1/sqrt(N_seg)）—— 即相对相干合成有 sqrt(N_seg) 幅度损失。\n');
say(fid, '④ 口径：本票结论属静态菲涅尔门限（ADR-0001），非 R1/R2/R3 残差档；\n');
say(fid, '   「增宽 <= 10%%」只借 #22 的观测量定义，不构成跨对象套用。\n');
say(fid, '⑤ 残余风险：段间相干所需的逐段相位估计误差未建模（运动误差属本票 carve-out）。\n');

save(fullfile(out_root, 't15a_分段合成.mat'), 'R_scan', 'R_fine', 'R_prof', ...
    'R_fail_f', 'R_fail_u', 'R_thr_1', 'R_thr_1t', 'R_thr_2', 'R_thr_4', 'lab', ...
    'w3_A', 'pk_A', 'cr_A', 'sl_A', 'px_A', 'phi_A', 'gain_f', 'gain_u', 'w1_f', 'wT_f', ...
    'w1_u', 'wT_u', 'Seg_list', 'w3_cH', 'w3_nH', 'pk_nH', 'w3_cU', 'w3_nU', 'pk_nU', ...
    'w3_tH', 'w3_tU', 'D_ap', 'D_ap_tx', 'L_e', 'lambda_c', 'R_0', 'x_t', 'N_vpc');
say(fid, '\n纯计算耗时 %.1f s；日志（UTF-8）：output/simulation_output_matlab_v4/t15a_运行日志.txt\n', toc(t_script));
fclose(fid);

%% 局部函数
function say(fid, fmt, varargin)
% SAY 同时写控制台与 UTF-8 日志（Windows 控制台为 GBK，日志为准）。
fprintf(fmt, varargin{:});
fprintf(fid, fmt, varargin{:});
end

function I = mf_x(s, x_v, w, x_g, k_c, R_0, mode, N_seg, wt)
% MF_X 跨航迹一维匹配滤波输出（x_g 为假设的目标跨航迹位置）
%   mode = "sphere"     球面波精确匹配滤波（真值）
%        = "segment"    分段一阶（平面波）匹配滤波，段间相干（N_seg 段；N_seg = 1 即全孔径平面波）
%        = "incoherent" 分段平面波，段间非相干（段功率和的平方根，与相干剖面同量纲）
%   wt   = "global"     用调用者给定的 w（整孔径加权；sum(w) = 1 -> 相干峰值 = 1）
%        = "perseg"     每段各自一条 Hann（段间独立成束），各段归一到 1/N_seg
% 分段：按位置把阵列跨度等分为 N_seg 段；段内用段中心的一阶展开（平面波），
%       段间用「段中心精确斜距」作参考相位（即段间相干所需的参考相位）。
n_g = numel(x_g);
I   = zeros(n_g, 1);
if mode == "sphere"
    for q = 1:n_g
        I(q) = sum(w(:).*s(:).*exp(1i*2*k_c*sqrt((x_v(:)-x_g(q)).^2 + R_0^2)));
    end
    return;
end
edge = linspace(min(x_v), max(x_v), N_seg+1);              % 段边界位置 (m)
seg  = discretize(x_v(:), edge);                           % 段号（按位置切分）
seg  = min(max(seg, 1), N_seg);
xc   = zeros(N_seg, 1);
wt_v = w(:);
for m = 1:N_seg
    id = (seg == m);
    xc(m) = mean(x_v(id));                                 % 段中心位置 (m)
    if wt == "perseg"                                      % 段内一条 Hann，归一到 1/N_seg
        u  = (x_v(id) - min(x_v(id)))/(max(x_v(id)) - min(x_v(id)) + eps);
        wl = 0.5 - 0.5*cos(2*pi*u);
        wt_v(id) = wl/sum(wl)/N_seg;
    end
end
for q = 1:n_g
    acc = 0;
    for m = 1:N_seg
        id = (seg == m);
        Rm = sqrt((xc(m)-x_g(q))^2 + R_0^2);               % 段中心精确斜距 (m)
        Hm = exp(1i*2*k_c*(Rm + (x_v(id)-xc(m))*(xc(m)-x_g(q))/Rm));   % 段内一阶（线性相位）
        Sm = sum(wt_v(id).*s(id).*Hm);
        if mode == "segment", acc = acc + Sm; else, acc = acc + abs(Sm)^2; end   % 相干 / 段功率和
    end
    I(q) = acc;
end
if mode == "incoherent", I = sqrt(I); end                  % 转到幅度量纲
end

function [w3, sl] = psf_metrics(y, p)
% PSF_METRICS 剖面 p(y) 的 -3 dB 宽度与最高旁瓣电平（口径沿用 design_antialias_azimuth.m）。
a = abs(p(:)); a = a/max(a); Adb = 20*log10(max(a,1e-12));
[~, i0] = max(a); dy = abs(y(2)-y(1));
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; sl = NaN; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
jl = il; while jl > 1 && a(jl-1) <= a(jl), jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr), jr = jr + 1; end
if jl >= i0 || jr <= i0
    nm = max(1, round(0.6*w3/dy)); jl = max(1,i0-nm); jr = min(numel(a),i0+nm);
end
ml = false(size(a)); ml(jl:jr) = true;
if all(ml), sl = -300; else, sl = max(Adb(~ml)); end
end
