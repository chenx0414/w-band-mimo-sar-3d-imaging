%% proto_t34_point_targets.m
% #34 最小闭环：点目标 → 多点目标；不补偿粗图 + 地面精图
%
% 口径（主任 2026-10-22 确认）：
%   先仿真点目标，再仿真多点目标。
%   本轮不做连续场景（分布式地物），不做三轴逐体素反演。
%
% 链路（两叉）：
%   回波 S(n,v) ──[机上：Hann 窗和 W，按 Δ 抽取]──> C(n,v) 下传
%     ├─ 粗图：逐通道 L_e 窗和（不做方位相位补偿）+ 跨航迹导向
%     └─ 精图：逐通道方位 ω-k（C 的全域匹配滤波）+ 跨航迹导向
%
% 为什么精图用 ω-k 而不是对 C 直接 BP：
%   W=4 m、Δ=1 m 时 C 的方位相位已欠采样，直接 BP 会出条纹；
%   ω-k 在频域完成匹配滤波，是 v5 已验证的细支路口径。
%
% 分辨率口径：
%   方案要求细图名义分辨率优于 1 m（设计文档 §9.1.2，ρ_a = λR/(2L)）。
%   两叉细图的名义分辨率 = W/4；W = L_e = 4.001 m → 1.000 m，与方案同口径。
%   Hann 窗的 -3 dB 宽度约 0.3635W = 1.45 m，这是窗形展宽，不是名义分辨率。
%   验收用「名义 1.0 m + 主瓣增宽 ≤10%」，不拿 -3 dB 宽度直接对 1 m 指标。
%
% 运行：
%   cd('<项目根>/src'); proto_t34_point_targets
%   T34_STAGE=multi proto_t34_point_targets   % 多点（bash 环境变量）
% 产物：
%   output/t34_point/（目标距离门上的 x-y 两张图，不是整块三维体）

clear; clc; close all;
rng(0, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);

%% 0. 开关与输出目录
STAGE = string(getenv('T34_STAGE'));
if strlength(STAGE) == 0; STAGE = "single"; end
W_env   = getenv('T34_W');   % 可选环境变量：W=1 做对照
if isempty(W_env)
    W_k = 4.001;             % 求和窗长 W (m)，设计点 W = L_e
else
    W_k = str2double(W_env); % 对照窗长 (m)
end
if abs(W_k - 4.001) > 1e-6
    wtag = sprintf('_W%.2f', W_k);  % 非设计点的文件后缀
else
    wtag = '';
end
tag = sprintf('%s%s', STAGE, wtag);  % 本次产物标签
SNR_dB  = 30;                % 归一化回波信噪比 (dB)
script_dir = fileparts(mfilename('fullpath'));
out_dir = fullfile(script_dir, '..', 'output', 't34_point');
if ~isfolder(out_dir); mkdir(out_dir); end
fid = fopen(fullfile(out_dir, sprintf('t34_%s_运行日志.txt', tag)), 'w', 'n', 'UTF-8');
logf(fid, '=== #34 点目标 → 多点目标：不补偿粗图 + 地面精图 ===\n');
logf(fid, 'STAGE = %s | W = %.3f m | SNR = %d dB\n', STAGE, W_k, SNR_dB);

%% 1. 参数（与 v4 / t15b 同口径）
c_0      = 299792458;
f_c      = 93.6e9;
B_r      = 150e6;
T_p      = 5e-6;
f_s      = 200e6;
N_b      = round(f_s*T_p) + 1;
w_t      = hann_win(N_b);
H_p      = 5000;
v_a      = 41.6666667;
f_prf    = 66e3;
N_slot   = 24;
f_snap   = f_prf/N_slot;
lambda_c = c_0/f_c;
k_c      = 2*pi/lambda_c;
dy_snap  = 0.015625;
theta_az = lambda_c*f_snap/(2*v_a);
D_az     = 0.886*lambda_c/theta_az;
L_illum  = 2*H_p*tan(theta_az/2);
N_illum  = 2*floor(L_illum/dy_snap/2)+1;
R_ref    = H_p;
rho_z    = c_0/(2*B_r);

z_t = H_p - 3.0;
x_t = -5.0;
y_t = 2.5;
R_0 = sqrt(x_t^2 + z_t^2);
R_c = H_p;                 % 成像参考斜距（场景中心，不读目标真值 x_t）
L_e = sqrt(R_0*lambda_c);

% 收发阵列（跨航迹 x，576 VPC）
d_rx = 0.060;
x_rx = (0:23).'*d_rx;
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060  1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435  1.455  1.470  1.485  1.500].';
x_v  = (x_tx + x_rx.')/2; x_v = x_v(:);
w_x  = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));

% 目标场景
if STAGE == "single"
    tgt_s = [x_t, y_t, z_t, 1.0];
elseif STAGE == "slice3d"
    tgt_s = [x_t, -4.0, z_t, 1.0
             x_t,  0.0, z_t, 0.8
              8.0, 4.0, z_t, 0.6];
elseif STAGE == "multi2"
    tgt_s = [x_t, -4.0, z_t, 1.0
             x_t,  0.0, z_t, 0.8
              8.0, 4.0, z_t, 0.6];
else
    tgt_s = [x_t, -4.0, z_t, 1.0
             x_t,  0.0, z_t, 0.8
             x_t,  4.0, z_t, 0.6];
end

% 全驻留（点目标不需要截断；两叉的压缩比与全驻留一致）
N_ap = N_illum;
y_ap = y_t + ((0:N_ap-1).' - (N_ap-1)/2)*dy_snap;

% 自洽性断言
assert(abs(lambda_c*1e3 - 3.2029) < 1e-3, '波长应为 3.2029 mm。');
assert(abs(L_e - 4.001) < 0.01, 'L_e 应约为 4.001 m。');
assert(abs(L_e/4 - 1.0) < 0.01, 'W = L_e 时名义细图分辨率应为 1.0 m。');
logf(fid, 'λ = %.4f mm | R_0 = %.3f m | L_e = %.3f m | 驻留 %.2f m / %d 快照\n', ...
    lambda_c*1e3, R_0, L_e, L_illum, N_ap);

% 绘图：AMCS 三维系统模型（目标横向偏移放大显示；非等比示意）
K_zoom = 60;                                % 目标横向偏移放大倍数
p_tgt  = [tgt_s(:,1)*K_zoom, tgt_s(:,2)*K_zoom, tgt_s(:,3)];  % 目标显示位置 [x,y,z] (m)
L_ico  = 0.020 * H_p;                       % 飞机图标长度尺度 (m)
V_jet  = [1,0,0; -.7,.12,0; -.7,-.12,0; -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
          -.6,0,0; -.9,.38,0; -.9,-.38,0; -.55,0,0; -.9,0,.4; -.9,0,0];
F_jet  = [1,2,3; 4,5,6; 7,8,9; 10,11,12];
V_jet  = [-V_jet(:,2), V_jet(:,1), V_jet(:,3)] * L_ico;
figure('Name', 'AMCS 三维系统模型（#34 点目标）', 'Color', 'w', 'Position', [80,80,1180,780]);
hold on;
patch([-60, 60, 60, -60], [-L_illum/2, -L_illum/2, L_illum/2, L_illum/2], H_p*[1,1,1,1], ...
    [0.85,0.91,0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none', 'HandleVisibility', 'off');
h_path = plot3(zeros(2,1), [-L_illum/2; L_illum/2], [0; 0], '-', ...
    'Color', [0.10,0.35,0.70], 'LineWidth', 1.8);
quiver3(0, L_illum/5, 0, 0, L_illum/9, 0, 0, 'Color', [0.10,0.35,0.70], ...
    'LineWidth', 2, 'MaxHeadSize', 0.8, 'HandleVisibility', 'off');
h_jet = patch('Vertices', V_jet, 'Faces', F_jet, 'FaceColor', [0.20,0.35,0.50], ...
    'EdgeColor', [0.10,0.15,0.20]);
h_arr = plot3(x_v*K_zoom, zeros(numel(x_v),1), zeros(numel(x_v),1), '.', ...
    'Color', [0.55,0.20,0.65], 'MarkerSize', 4);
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
text(p_tgt(1,1)+15, p_tgt(1,2), p_tgt(1,3), '目标（横向偏移放大 60 倍）');
text(0, L_illum/8, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
xlabel('x：跨航迹 / MIMO 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)');
zlabel('z：距离向 / 斜距（向下为正）(m)');
title('AMCS 三维系统模型：方位两叉 × 跨航迹 576 VPC × 点目标');
legend([h_jet, h_path, h_tgt, h_los, h_aux, h_arr], ...
    {'飞机', '航线', '目标', '斜距视线', '高度/地距辅助线', 'VPC 阵列 x'}, ...
    'Location', 'northeastoutside');
axis equal; view(35, 44); set(gca, 'ZDir', 'reverse'); grid on; box on;
drawnow; print(gcf, '-dpng', '-r150', fullfile(out_dir, 't34_系统模型.png'));

%% 2. 回波 + 机上预求和
S = echo_2d(tgt_s, y_ap, x_v, D_az, lambda_c, k_c, R_ref);
S = S + 10^(-SNR_dB/20)*(randn(size(S)) + 1i*randn(size(S)))/sqrt(2);
assert(all(isfinite(S(:))), '回波应有限。');

D_k = W_k/4;
[C, kk] = chain_1d(S, W_k, D_k, dy_snap);
y_c = y_ap(kk);
n_win = 2*round(W_k/2/dy_snap) + 1;
logf(fid, '窗长 %d 点（首末间隔 %.3f m；设计 W=%.3f m），抽取步长 %.3f m，下传 %d 点（压缩 %.1f×）\n', ...
    n_win, (n_win-1)*dy_snap, W_k, D_k, numel(kk), N_ap/numel(kk));

%% 3. 成像网格
x_g  = (-20:0.5:20).';                       % 跨航迹 (m)
dy_plot = min(0.25, W_k/16);                  % 方位绘图步长 (m)
y_g  = (-8:dy_plot:8).';                     % 方位 (m)

%% 4. 粗图：逐通道 L_e 窗和 + 跨航迹导向（不补偿方位相位）
I_co = zeros(numel(x_g), numel(y_g));
for v = 1:numel(x_v)
    p_v = coarse_az(C(:,v), y_c, y_g, L_e);
    ax  = w_x(v)*exp(1i*2*k_c*(sqrt((x_v(v)-x_g).^2 + z_t^2) - R_c));
    I_co = I_co + ax * p_v.';
end

%% 5. 精图：逐通道方位 ω-k + 跨航迹导向
I_fi = zeros(numel(x_g), numel(y_g));
for v = 1:numel(x_v)
    [y_v, p_v] = omegak_az(C(:,v), y_c, R_c, k_c, 8);
    p_v = interp1(y_v, p_v, y_g, 'linear', 0);
    ax  = w_x(v)*exp(1i*2*k_c*(sqrt((x_v(v)-x_g).^2 + z_t^2) - R_c));
    I_fi = I_fi + ax * p_v.';
end

%% 6. 指标
logf(fid, '\n=== 指标 ===\n');
[~, x_co, y_co, wx_co, wy_co] = peak_metrics(I_co, x_g, y_g);
[~, x_fi, y_fi, wx_fi, wy_fi] = peak_metrics(I_fi, x_g, y_g);
logf(fid, '粗图：全局峰值 (x=%.2f, y=%.2f) m；-3 dB 宽 x=%.2f m, y=%.2f m\n', ...
    x_co, y_co, wx_co, wy_co);
logf(fid, '精图：全局峰值 (x=%.2f, y=%.2f) m；-3 dB 宽 x=%.2f m, y=%.2f m\n', ...
    x_fi, y_fi, wx_fi, wy_fi);
logf(fid, '名义细图分辨率 W/4 = %.3f m（与方案 0.9375 m 同口径；W/4 与抽取步长 Δ 同值但含义不同）；-3 dB 宽 = %.2f × 0.3635W（Hann 窗展宽）\n', ...
    W_k/4, wy_fi/(0.3635*W_k));

% 回归断言：峰值位置与主瓣宽度（首版平面波导向的 0.5 m 偏置会在这里被截住）
assert(abs(x_fi - tgt_s(1,1)) <= 0.25, '精图 x 峰值偏离目标超过 0.25 m');
assert(abs(y_fi - tgt_s(1,2)) <= 0.25, '精图 y 峰值偏离目标超过 0.25 m');
assert(abs(wy_fi/(0.3635*W_k) - 1) <= 0.10, '精图 -3 dB 宽偏离 0.3635W 超过 10%');

if STAGE ~= "single"
    logf(fid, '\n多点目标峰值与局部 -3 dB 宽（精图）：\n');
    for p = 1:size(tgt_s,1)
        xp = tgt_s(p,1); yp = tgt_s(p,2);
        ixs = find(abs(x_g - xp) <= 1);
        iys = find(abs(y_g - yp) <= 1.5);
        sub = abs(I_fi(ixs, iys));
        [~, idx_peak] = max(sub(:)); [idx_row, idx_col] = ind2sub(size(sub), idx_peak);
        xp_hat = x_g(ixs(idx_row)); yp_hat = y_g(iys(idx_col));
        w_local = psf_width(y_g(iys), I_fi(ixs(idx_row), iys));
        logf(fid, '  目标 %d：真值 (%6.2f,%6.2f)，峰值 (%6.2f,%6.2f)，偏差 (%.2f,%.2f) m，局部 -3 dB 宽 %.2f m\n', ...
            p, xp, yp, xp_hat, yp_hat, abs(xp_hat-xp), abs(yp_hat-yp), w_local);
        assert(abs(xp_hat-xp) <= 0.25 && abs(yp_hat-yp) <= 0.25, ...
            sprintf('目标 %d 的精图峰值偏离真值超过 0.25 m', p));
    end
end

%% 7. 出图
fig = figure('Name', 't34 粗图', 'Color', 'w', 'Position', [60 60 980 520]);
imagesc(y_g, x_g, db_norm(I_co), [-40 0]); axis xy; colorbar; colormap(turbo);
hold on; plot(tgt_s(:,2), tgt_s(:,1), 'w+', 'MarkerSize', 10, 'LineWidth', 1.2);
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)');
title({sprintf('不补偿粗图（W=%.2f m，-3 dB x=%.2f / y=%.2f m）', W_k, wx_co, wy_co), ...
    '视场 x±20 m / y±8 m'});
drawnow; print(fig, '-dpng', '-r150', fullfile(out_dir, sprintf('t34_%s_粗图.png', tag)));

fig = figure('Name', 't34 精图', 'Color', 'w', 'Position', [60 60 980 520]);
imagesc(y_g, x_g, db_norm(I_fi), [-40 0]); axis xy; colorbar; colormap(turbo);
hold on; plot(tgt_s(:,2), tgt_s(:,1), 'w+', 'MarkerSize', 10, 'LineWidth', 1.2);
xlabel('方位向 y (m)'); ylabel('跨航迹 x (m)');
title({sprintf('地面精图（W=%.2f m，名义 %.2f m，-3 dB x=%.2f / y=%.2f m）', W_k, W_k/4, wx_fi, wy_fi), ...
    '视场 x±20 m / y±8 m'});
drawnow; print(fig, '-dpng', '-r150', fullfile(out_dir, sprintf('t34_%s_精图.png', tag)));

% 方位剖面对照（在精图峰值 x 处）
[~, ix_fi] = min(abs(x_g - x_fi));
fig = figure('Name', 't34 剖面对照', 'Color', 'w', 'Position', [60 60 980 420]);
plot(y_g, 20*log10(abs(I_co(ix_fi,:))/max(abs(I_co(:)))+1e-12), 'LineWidth', 1.4); hold on;
plot(y_g, 20*log10(abs(I_fi(ix_fi,:))/max(abs(I_fi(:)))+1e-12), 'LineWidth', 1.4);
yline(-3, 'k--', '-3 dB');
xline(y_t, 'r:', '目标');
grid on; xlabel('方位向 y (m)'); ylabel('归一化幅度 (dB)');
legend('粗图', '精图', 'Location', 'southwest');
title(sprintf('方位剖面：粗图 %.2f m / 精图 %.2f m（-3 dB；精图名义 %.2f m）', wy_co, wy_fi, W_k/4));
drawnow; print(fig, '-dpng', '-r150', fullfile(out_dir, sprintf('t34_%s_剖面对照.png', tag)));

% 三维切片：距离维用解析距离 PSF 合成（分维处理，不是全三维 BP）
if STAGE == "slice3d"
    z_gate = z_t + (-2:0.25:2).';
    dR_t = sqrt(tgt_s(1,1)^2 + tgt_s(1,2)^2 + tgt_s(1,3)^2) - R_ref;
    prof = range_psi((z_gate - R_ref) - dR_t, N_b, B_r, c_0, w_t);
    prof = prof / max(abs(prof));
    cube_fi = I_fi .* reshape(prof, 1, 1, []);
    cube_co = I_co .* reshape(prof, 1, 1, []);
    db3 = 20*log10(max(abs(cube_fi)/max(abs(cube_fi(:))), 1e-12));
    db3 = max(db3, -60);

    [~, idx_tx] = min(abs(x_g - tgt_s(1,1)));
    [~, idx_ty] = min(abs(y_g - tgt_s(1,2)));
    [~, idx_tz] = min(abs(z_gate - z_t));

    fig = figure('Name', 't34 三正交切片', 'Color', 'w', 'Position', [60 60 1280 420]);
    tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
    nexttile;
    imagesc(y_g, x_g, db3(:,:,idx_tz), [-40 0]); axis xy; colorbar; colormap(turbo);
    xlabel('y (m)'); ylabel('x (m)'); title('x-y @ z_t');
    nexttile;
    imagesc(z_gate, x_g, squeeze(db3(:,idx_ty,:)), [-40 0]); axis xy; colorbar; colormap(turbo);
    xlabel('z (m)'); ylabel('x (m)'); title('x-z @ y_t');
    nexttile;
    imagesc(z_gate, y_g, squeeze(db3(idx_tx,:,:)), [-40 0]); axis xy; colorbar; colormap(turbo);
    xlabel('z (m)'); ylabel('y (m)'); title('y-z @ x_t');
    drawnow; print(fig, '-dpng', '-r150', fullfile(out_dir, sprintf('t34_%s_三正交.png', tag)));

    [X3, Y3, Z3] = ndgrid(x_g, y_g, z_gate);
    mask = db3 >= -3;
    fig = figure('Name', 't34 三维点云', 'Color', 'w', 'Position', [60 60 900 700]);
    scatter3(X3(mask), Y3(mask), Z3(mask), 12, Z3(mask), 'filled');
    colorbar; colormap(turbo); grid on; box on;
    xlabel('x (m)'); ylabel('y (m)'); zlabel('z (m)'); set(gca, 'ZDir', 'reverse');
    title('三维体阈值图（-3 dB 以上，颜色 = z）');
    drawnow; print(fig, '-dpng', '-r150', fullfile(out_dir, sprintf('t34_%s_点云.png', tag)));

    w_z = psf_width(z_gate, squeeze(cube_fi(idx_tx, idx_ty, :)));
    logf(fid, '三维切片：目标 (x,y) 处距离 -3 dB 宽 %.2f m（名义 %.3f m，Hann 理论 %.2f m）\n', ...
        w_z, rho_z, 1.437*rho_z);
    assert(abs(w_z/(1.437*rho_z) - 1) <= 0.10, '距离 -3 dB 宽偏离 Hann 理论超过 10%');
    save(fullfile(out_dir, sprintf('t34_%s.mat', tag)), ...
        'I_co', 'I_fi', 'cube_co', 'cube_fi', 'x_g', 'y_g', 'z_gate', ...
        'tgt_s', 'W_k', 'L_e', 'lambda_c', 'R_0', 'x_t', 'y_t', 'z_t');
    logf(fid, '\n结果已写入 %s\n', out_dir);
    fclose(fid);
    fprintf('结果已写入 %s\n', out_dir);
    return;
end

save(fullfile(out_dir, sprintf('t34_%s.mat', tag)), ...
    'I_co', 'I_fi', 'x_g', 'y_g', 'tgt_s', 'W_k', ...
    'L_e', 'lambda_c', 'R_0', 'x_t', 'y_t', 'z_t', 'wy_co', 'wy_fi');

logf(fid, '\n结果已写入 %s\n', out_dir);
fclose(fid);
fprintf('结果已写入 %s\n', out_dir);

%% 局部函数
function p = coarse_az(c, y_c, y_q, L_e)
% COARSE_AZ 单通道非聚焦粗图：L_e 窗和（Hann 形权重，不做相位补偿）。
p = zeros(numel(y_q), 1);
for idx_q = 1:numel(y_q)
    d  = y_c - y_q(idx_q);
    ww = 0.5 + 0.5*cos(pi*d/(L_e/2));
    ww(abs(d) > L_e/2) = 0;
    if ~any(ww); continue; end
    p(idx_q) = sum(ww .* c) / sum(ww);
end
end

function [y, p] = omegak_az(s_c, y_c, R_0, k_c, os)
% OMEGAK_AZ 方位 ω-k（距离徙动算法的一维形式），取自 v5。
N = numel(s_c); d = y_c(2) - y_c(1); kr0 = 2*k_c;
n = (-floor(N/2):ceil(N/2)-1).';
k = 2*pi*n/(N*d);
S = fftshift(fft(s_c(:))) .* exp(-1i*k*y_c(1));
H = exp(1i*R_0*sqrt(max(kr0^2 - k.^2, 0)));
Isp = ifftshift(S .* H);
Nf = os*N; h = ceil(N/2);
Ip = [Isp(1:h); zeros(Nf-N,1); Isp(h+1:N)];
p = fftshift(ifft(Ip)) * (Nf/N);
y = ((-Nf/2):(Nf/2-1)).' * (d*N/Nf);
end

function S = echo_2d(tgt_s, y_p, x_v, D_az, lambda_c, k_c, R_ref)
% ECHO_2D 多目标回波（逐 VPC 的距离压缩复幅度）
S = zeros(numel(y_p), numel(x_v));
for p = 1:size(tgt_s, 1)
    xp = tgt_s(p,1); yp = tgt_s(p,2); zp = tgt_s(p,3); Ap = tgt_s(p,4);
    r   = sqrt((x_v(:).' - xp).^2 + (y_p(:) - yp).^2 + zp^2);
    env = sinc_l(D_az*((y_p(:) - yp)./r)/lambda_c).^2;
    S = S + Ap*env.*exp(-1i*2*k_c*(r - R_ref));
end
end

function [C, kk] = chain_1d(S, W_k, D_k, dy)
% CHAIN_1D 机上两叉链：逐通道加窗滑动求和（Hann，窗长 W_k）+ 按 Δ 抽取
n_win = 2*round(W_k/2/dy) + 1;
n_stp = round(D_k/dy);
half  = (n_win-1)/2;
w     = hann_win(n_win); w = w/sum(w);
kk    = (half+1):n_stp:(size(S,1)-half);
yf    = filter(w, 1, S);
C     = yf(kk + half, :);
end

function y = sinc_l(x)
y = ones(size(x));
nz = (x ~= 0);
y(nz) = sin(pi*x(nz))./(pi*x(nz));
end

function w = hann_win(n)
w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
end

function db = db_norm(I)
a = abs(I)/max(abs(I(:)));
db = 20*log10(max(a, 1e-12));
db = max(db, -60);
end

function [pk, xp, yp, wx, wy] = peak_metrics(I, x_g, y_g)
[~, idx_peak] = max(abs(I(:))); [idx_x, idx_y] = ind2sub(size(I), idx_peak);
xp = x_g(idx_x); yp = y_g(idx_y); pk = abs(I(idx_x,idx_y));
wx = psf_width(x_g, I(:,idx_y));
wy = psf_width(y_g, I(idx_x,:));
end

function w3 = psf_width(y, p)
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

function psi = range_psi(delta, N_b, B_r, c_0, w_t)
% RANGE_PSI 去斜距离压缩解析响应（Hann 加权 Dirichlet 核），取自 v4。
beta = 2*pi*B_r/((N_b-1)*c_0);
phi  = 2*pi/(N_b-1);
a = 2*beta*delta;
psi = (0.5*Sdir(a, N_b) - 0.25*Sdir(a+phi, N_b) - 0.25*Sdir(a-phi, N_b))/sum(w_t);
end

function s = Sdir(a, N_b)
% SDIR 有限几何级数 sum_{n=0}^{N-1} exp(1i*a*n) 的闭式。
s = exp(1i*a*(N_b-1)/2) .* (N_b*sinc_l(a*N_b/(2*pi))./sinc_l(a/(2*pi)));
s(a == 0) = N_b;
end

function logf(fid, fmt, varargin)
fprintf(fmt, varargin{:});
fprintf(fid, fmt, varargin{:});
end
