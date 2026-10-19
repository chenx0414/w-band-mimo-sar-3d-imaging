%% 原型 #15d：反卷积能否兑现（窗口求和的「可逆低通」实测）
%  上游：#13（维纳反卷积给出 0.04 m，判为混叠假象、不进汇报）；#22（细图档 R3 = π/2，双程相位）；
%        src/design_antialias_azimuth.m（Δ、窗长、可用幅宽 ±λR/(4Δ) 的设计律）。
%  问题：窗口求和理论上是可逆低通（只在离散零点真丢频率），噪声与混叠会放大 —— 实测能否兑现？
%  信号链（方位一维，AMCS 的 y 轴）：
%    s(y) → 加窗滑动求和 ⊛ w(窗长 W) → 按 Δ 抽取 → 地面整段 BP → I_fine = I_focus ⊛ w
%         → 正则化反卷积（Wiener / Tikhonov，参数扫）→ I_dc
%  两条闭式（代码按此）：
%    恒等式：  I_fine(y_g) = Σ_j w_j · I_focus(y_g − j·dy_snap)，w = 单位直流增益的 Hann
%    维纳反卷积：Î(f) = P(f)·conj(W(f)) / (|W(f)|² + K)，W = 窗的传递函数，K = 正则参数
%  口径：R3（细图档，残余双程相位 π/2）出自 #22 / 论文 §0.2，本票不新开口径、不重开档位；
%        反卷积是细图上的后处理，不改变相位容差，**不得**用来把 R3 放宽。
%  运行：cd('<项目根>/src'); proto_t15d_deconvolution
clear; clc; close all;
rng(20261101, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
script_dir = fileparts(mfilename('fullpath'));
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
fid = fopen(fullfile(out_root, 't15d_运行日志.txt'), 'w', 'n', 'UTF-8');   % UTF-8 实测日志
assert(fid > 0, '日志文件打不开。');

%% 1. 参数、闭式设计量与信号链关系图
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
B_r      = 150e6;                          % 距离向带宽 (Hz) → ρ_r = c_0/(2B_r) = 0.9993 m
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿航迹速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                   % 方位快照率 (Hz)，2750 Hz（临界采样）
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p-3.0];           % 目标 [x 跨航迹, y 方位, z 距离] (m)
R_0      = sqrt(tgt(1)^2 + tgt(3)^2);      % 目标零多普勒斜距 (m)
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
rho_r    = c_0/(2*B_r);                    % 距离向分辨率 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 = 细支路相干孔径 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留快照数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 (m)
rho_focus = 0.886*lambda_c*R_0/(2*L_illum);% 满驻留聚焦 -3 dB 宽（解析，m；包络锥削另加 ~10%）
rho_win   = @(W) 0.3635*W;                 % 加窗细图 -3 dB 宽（Hann，m；design_antialias 口径）
swath_of  = @(D) lambda_c*R_0./(4*D);       % 抽取 Δ 下的单侧可用幅宽 (m)
mirror_of = @(D) lambda_c*R_0/(2*D);       % 幅宽外目标折叠的镜像周期 (m)
dy_g     = dy_snap/8;                      % 细图 / 反卷积网格 (m) = dy_snap/8
K_up     = round(dy_snap/dy_g);            % 细网格上相邻原始采样点的格数
y_ex     = (-3.0:dy_g:3.0).';              % 细图扩展网格（含窗和所需外扩）(m)
sel_c    = abs(y_ex) <= 2.5 + 1e-9;        % 测量域 ±2.5 m
y_g      = y_ex(sel_c);                    % 细图测量网格 (m)
n_g      = numel(y_g);                     % 细图测量点数
n0       = find(sel_c, 1);                 % y_g(1) 在 y_ex 中的位置
dy_w     = dy_snap/2;                      % 宽域网格 (m)，用于看幅宽外镜像
y_w      = (-20:dy_w:20).';                % 宽域 (±20 m)
SNR_list = [Inf 50 40 30];                 % 回波信噪比扫描 (dB)，Inf = 无噪
K_scan   = 10.^(-16:1:0);                  % 维纳正则参数扫描（相对 |W|² 峰值 1）
G_need   = 2;                              % 兑现判据：恢复倍数下限（1 倍 = 没有改善）
SL_max   = -13;                            % 兑现判据：最高旁瓣上限 (dB)，矩形窗电平 -13.2 dB
C_need   = 0.90;                           % 兑现判据：与真值复相关下限

plog(fid, '=== 原型 #15d：反卷积能否兑现（窗口求和的「可逆低通」实测）===');
plog(fid, 'λ = %.4f mm，R_0 = %.2f m，L_illum = %.2f m（%d 快照），ρ_focus = %.4f m', ...
    lambda_c*1e3, R_0, L_illum, N_illum, rho_focus);
plog(fid, '细图网格 dy_g = %.6f m（dy_snap/8），测量域 ±2.5 m（%d 点）；宽域 ±20 m', dy_g, n_g);
plog(fid, '兑现判据：G = ρ_细/w_dc ≥ %.1f、最高旁瓣 ≤ %.0f dB、复相关 ≥ %.2f、峰位偏移 ≤ 2 格', ...
    G_need, SL_max, C_need);

assert(N_illum == 33855, '驻留快照数应为 33855。');
assert(abs(L_illum - 528.97) < 0.01, '照射区长度应为 528.97 m。');
assert(abs(rho_focus - 0.0134) < 0.0002, '满驻留聚焦解析宽应为 0.0134 m。');
assert(abs(swath_of(0.25) - 16.0) < 0.1, 'Δ = 0.25 m 的单侧幅宽应为 ±16.0 m。');

% 绘图：一维信号链关系图（输入 → 核心运算 → 输出）
figure('Name', '信号链：反卷积的位置', 'Color', 'w', 'Position', [80,80,1120,300]);
hold on; axis off; xlim([0 12.6]); ylim([0 3]);
box_txt = {'方位回波 s(y)', '加窗滑动求和 ⊛ w（窗长 W）', '按 Δ 抽取：存下 C', ...
           '地面整段 BP → I_{fine}', '正则化反卷积 conj(W)/(|W|²+K)', '反卷积像 I_{dc}'};
box_x   = [0.10 2.15 4.20 6.25 8.30 10.35];
for b = 1:6
    rectangle('Position', [box_x(b), 1.0, 1.9, 1.0], 'Curvature', 0.15, ...
        'FaceColor', [0.95,0.96,0.98], 'EdgeColor', [0.40,0.40,0.45]);
    text(box_x(b)+0.95, 1.5, box_txt{b}, 'HorizontalAlignment', 'center', 'FontSize', 9);
    if b < 6
        annotation('arrow', [(box_x(b)+1.9)/12.6, box_x(b+1)/12.6], [0.5, 0.5]);
    end
end
text(6.3, 0.42, '本票要问：窗和（低通）之后的第 6 步，能把 \rho_细 ≈ 0.3635W 恢复到什么程度？', ...
    'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', [0.55,0.20,0.15]);
text(1.2, 2.60, sprintf('I_{focus}：满驻留聚焦 %.4f m', rho_focus), 'FontSize', 9, 'Color', [0.10,0.35,0.70]);
text(5.6, 2.60, '恒等式 I_{fine} = I_{focus} ⊛ w（本票复算）', 'FontSize', 9, 'Color', [0.10,0.35,0.70]);
text(9.9, 2.60, '幅宽 ±λR/(4Δ) 是抽取的硬边界', 'FontSize', 9, 'Color', [0.85,0.55,0.10]);
title('信号链：反卷积改不了前 5 步丢掉的信息');
exportgraphics(gcf, fullfile(out_root, 't15d_信号链.png'));

%% 2. 方位回波、满驻留聚焦真值与恒等式复算
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;                 % 平台相对目标的方位位置 (m)
s_az  = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c);               % 无噪方位回波（目标处归一为 1）
assert(all(isfinite(s_az)), '方位回波应有限。');

I_ex    = bp_grid(s_az, y_ill, y_ex, R_0, k_c);                     % 满驻留聚焦（扩展网格）
I_focus = I_ex(sel_c);                                              % 真值 I_focus（测量域）
w_focus = psf_width(y_g, I_focus);                                  % 实测满驻留 -3 dB 宽 (m)

W_ds  = 1.0;                                                        % 设计点窗长 (m)
n_win = 2*round(W_ds/2/dy_snap)+1;                                  % 窗内采样点数（奇数）
half  = (n_win-1)/2;                                                % 窗半长（原始采样点数）
w_win = (0.5 - 0.5*cos(2*pi*(0:n_win-1).'/(n_win-1)));              % Hann 窗
w_win = w_win/sum(w_win);                                           % 单位直流增益的求和窗
cfull = conv(s_az, w_win);                                          % 加窗滑动求和（全速率）
kk    = (half+1):(N_illum-half);                                    % 全部窗中心索引（无抽取）
C_all = cfull(kk+half);                                             % 存下的数据（无抽取）
I_fine = bp_grid(C_all, y_ill(kk), y_g, R_0, k_c);                  % I_fine：对窗和数据做整段 BP
p_pred = zeros(n_g, 1);                                             % 恒等式右端 Σ_j w_j I_focus(y_g − j·dy)
for j = 1:n_win
    p_pred = p_pred + w_win(j)*I_ex((n0:n0+n_g-1) + (j-1-half)*K_up);
end
res_id  = norm(I_fine - p_pred)/norm(p_pred);                       % 恒等式相对残差
w_fine  = psf_width(y_g, I_fine);                                   % 窗下界 ρ_细（实测）
w_kern  = psf_width((-(n_win-1)/2:(n_win-1)/2).'*dy_snap, w_win);   % 窗自身的 -3 dB 宽

plog(fid, '\n=== 2. 恒等式复算（无抽取）===');
plog(fid, '满驻留聚焦 -3 dB 宽实测 = %.5f m（解析 %.5f m）', w_focus, rho_focus);
plog(fid, 'I_fine 宽 = %.5f m；恒等式右端宽 = %.5f m；窗自身宽 = %.5f m', w_fine, psf_width(y_g, p_pred), w_kern);
plog(fid, '恒等式相对残差 ‖I_fine − Σ_j w_j I_focus(·−j·dy_snap)‖/‖·‖ = %.3e', res_id);
plog(fid, 'ρ_细 设计值 0.3635W = %.5f m，实测 / 设计 = %.4f', rho_win(W_ds), w_fine/rho_win(W_ds));

assert(res_id < 1e-4, '恒等式 I_fine = I_focus ⊛ w 不成立。');
assert(abs(w_fine - w_kern) < 2e-3, 'I_fine 的宽度应等于窗自身的 -3 dB 宽度。');
assert(abs(w_fine/rho_win(W_ds) - 1) < 0.05, 'ρ_细 应接近 0.3635W。');
assert(abs(w_focus - rho_focus)/rho_focus < 0.2, '满驻留聚焦宽度偏离解析值过远。');

% 绘图：真值 / 窗和细图 / 恒等式右端与残差
figure('Name', '恒等式 I_fine = I_focus ⊛ w', 'Color', 'w', 'Position', [80,80,1000,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(y_g, 20*log10(abs(I_focus)/max(abs(I_focus))), 'LineWidth', 1.4); hold on; grid on;
plot(y_g, 20*log10(abs(I_fine)/max(abs(I_fine))), 'LineWidth', 1.4);
plot(y_g, 20*log10(abs(p_pred)/max(abs(p_pred))), 'k--', 'LineWidth', 1.0);
xlim([-0.6 0.6]); ylim([-50 3]); xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title('I_{focus}（真值）与 I_{fine} = I_{focus} ⊛ w');
legend({'I_{focus}（满驻留）', 'I_{fine}（窗和 W = 1 m）', '恒等式右端'}, 'Location', 'southwest', 'FontSize', 9);
nexttile;
plot(y_g, abs(I_fine - p_pred)/max(abs(p_pred)), 'LineWidth', 1.3); hold on; grid on;
set(gca, 'YScale', 'log'); xlim([-0.6 0.6]); xlabel('方位偏移 y (m)'); ylabel('|残差| / 峰值');
title(sprintf('恒等式残差（相对 L2 = %.2e）', res_id));
exportgraphics(gcf, fullfile(out_root, 't15d_恒等式.png'));

%% 3. 窗的传递函数与反卷积的增益需求（频域证据）
Nf    = 2^15;                                                       % 频谱计算点数
Wf_hi = abs(fft(w_win, Nf)); Wf_hi = Wf_hi/max(Wf_hi);              % |W(f)|（归一峰值 1）
fr    = (0:Nf/2-1)'/(Nf*dy_snap);                                   % 频率轴 (cyc/m)，单边
Wf_h  = Wf_hi(1:Nf/2);                                              % 单边幅度
[f_lm, i_lm] = local_minima(fr, Wf_h);                              % |W(f)| 的局部极小（含零点）
i_n1  = i_lm(find(fr(i_lm) > 0.3/W_ds, 1));                         % 第一零点（主瓣外）
f_z1  = fr(i_n1);                                                   % 第一零点频率 (cyc/m)
att_z1 = -20*log10(max(Wf_h(i_n1), 1e-14));                          % 第一零点处增益需求 (dB)
i_sl  = find(fr > 1.05*f_z1 & fr < 2.5*f_z1);                       % 第一旁瓣区
att_sl1 = -20*log10(max(max(Wf_h(i_sl)), 1e-14));                    % 第一旁瓣电平 / 增益需求 (dB)
f_nyq = 1/(2*dy_snap);                                              % 原始采样 Nyquist (cyc/m)
att_nyq = -20*log10(max(Wf_h(end), 1e-14));                          % 原始 Nyquist 处增益需求 (dB)
f_nyq_ds = 1/(2*(W_ds/4));                                          % 设计点 Δ = W/4 的数据 Nyquist (cyc/m)

plog(fid, '\n=== 3. 窗的传递函数与反卷积增益需求 ===');
plog(fid, 'W = %.2f m（%d 点）：|W(f)| 主瓣外第一零点 f = %.4f cyc/m（= 2/W），该处增益 %.1f dB', ...
    W_ds, n_win, f_z1, att_z1);
plog(fid, '第一旁瓣电平 %.1f dB（增益需求 %.1f dB）；原始 Nyquist %.1f cyc/m 处 |W| = %.1f dB', ...
    -att_sl1, att_sl1, f_nyq, -att_nyq);
plog(fid, '设计点 Δ = W/4 的数据 Nyquist %.3f cyc/m = 窗的第一零点 —— 设计律把两者对齐，', f_nyq_ds);
plog(fid, '⇒ 带边信息彻底丢失；读数降到 0.3635W 以下就要反演窗的过渡带，低于 0.22W 则必须反演阻带（≥ 31.5 dB 起）。');

assert(f_z1 < 3/W_ds && f_z1 > 0.5/W_ds, '第一零点频率应落在 (0.5/W, 3/W) 内。');
assert(abs(f_nyq_ds - f_z1) < 0.05, 'Δ = W/4 的数据 Nyquist 应等于窗的第一零点 2/W。');
assert(att_z1 > 60, '第一零点处的增益需求应远大于 60 dB（真丢频率）。');
assert(att_sl1 > 25 && att_sl1 < 45, '第一旁瓣的增益需求应在 25–45 dB。');

% 绘图：|W(f)| 与所需增益
figure('Name', '窗的传递函数与反卷积增益', 'Color', 'w', 'Position', [80,80,1000,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(fr, 20*log10(max(Wf_h, 1e-14)), 'LineWidth', 1.4); hold on; grid on;
xline(f_z1, 'r--', sprintf('第一零点 %.2f cyc/m', f_z1));
xline(1/W_ds, 'k:', '1/W'); xlim([0 6]); ylim([-80 3]);
xlabel('频率 f (cyc/m)'); ylabel('|W(f)| (dB)');
title('Hann 窗（W = 1 m）的传递函数：离散零点');
nexttile;
plot(fr, -20*log10(max(Wf_h, 1e-14)), 'LineWidth', 1.4, 'Color', [0.85,0.35,0.10]); hold on; grid on;
xline(f_z1, 'r--'); xlim([0 6]); ylim([0 80]);
xlabel('频率 f (cyc/m)'); ylabel('所需增益 1/|W| (dB)');
title('反卷积的增益需求：阻带里 30–60 dB 起');
exportgraphics(gcf, fullfile(out_root, 't15d_窗传递函数.png'));

%% 4. 正则化反卷积：算子自检 + 无噪兑现
kern  = kernel_on_grid(w_win, K_up, n_g);                           % 反卷积核（细网格、环形放置）
i0    = find(abs(y_g) < 1e-12, 1);                                  % 原点索引
itrue = zeros(n_g, 1); itrue(i0) = 1; itrue(i0-2*K_up:i0+2*K_up) = 0.1;   % 合成真值：5 格窄峰
p_syn = zeros(n_g, 1);
for j = 1:n_win
    p_syn = p_syn + w_win(j)*circshift(itrue, (j-1-half)*K_up);
end
i_syn   = wiener_deconv(p_syn, kern, 1e-14);                        % 合成自检：算子应还原窄峰
err_syn = norm(i_syn - itrue)/norm(itrue);

[i_nl, ~] = wiener_deconv(I_fine, kern, 1e-10);                     % 无噪无抽取：反卷积结果
w_dc_nl   = psf_width(y_g, i_nl);                                   % 反卷积后 -3 dB 宽 (m)
sl_nl     = psf_pslr(y_g, i_nl);                                    % 最高旁瓣 (dB)
cc_nl     = corr_win(i_nl, I_focus, y_g, 0.5);                      % 与真值复相关
pk_off_nl = peak_offset(y_g, i_nl);                                 % 峰位偏移 (m)
G_nl      = w_fine/w_dc_nl;                                         % 恢复倍数

plog(fid, '\n=== 4. 正则化反卷积：算子自检 + 无噪兑现 ===');
plog(fid, '合成自检（5 格窄峰 → Hann 卷积 → 维纳反卷积）相对误差 = %.3e', err_syn);
plog(fid, '无噪无抽取：w_dc = %.5f m（G = %.2f×）、旁瓣 %.1f dB、复相关 %.3f、峰位偏移 %.4f m', ...
    w_dc_nl, G_nl, sl_nl, cc_nl, pk_off_nl);
plog(fid, '⇒ 正向模型精确且无噪时，「可逆低通」这半边成立：%.4f m 的窗下界可恢复到 %.5f m。', w_fine, w_dc_nl);
w_target = [rho_win(W_ds) 0.25*W_ds 0.1*W_ds rho_focus];            % 目标宽度 (m)：窗下界 / W/4 / W/10 / 满驻留
plog(fid, '  要做到某个宽度 w_t，需要的空间频率 f_t ≈ 0.886/w_t，及窗在该处的衰减（= 所需增益）：');
plog(fid, '  %-14s %-14s %-14s %-16s', 'w_t (m)', 'f_t (cyc/m)', '|W(f_t)| (dB)', '所需细图 SNR (dB)');
for k = 1:numel(w_target)
    f_t = min(0.886/w_target(k), fr(end));                          % 目标频率（超出频谱网格时截到 Nyquist）
    a_t = -20*log10(max(interp1(fr, Wf_h, f_t), 1e-14));
    plog(fid, '  %-14.5f %-14.2f %-14.1f %-16.1f', w_target(k), f_t, -a_t, a_t);
end
plog(fid, '  （所需细图 SNR = 增益；实测细图 SNR 见 §5：回波 30–50 dB 时为 39–70 dB。）');

assert(err_syn < 5e-2, '反卷积算子自检未通过（残差应小于 5%%，零点频率不可逆）。');
assert(G_nl >= 10 && cc_nl >= 0.9, '无噪无抽取时应能大幅兑现。');
assert(abs(pk_off_nl) <= 2*dy_g, '无噪无抽取时峰位不应偏移。');

% 绘图：反卷积前后的时域与频域
figure('Name', '无噪兑现：反卷积前后', 'Color', 'w', 'Position', [80,80,1000,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(y_g, 20*log10(abs(I_fine)/max(abs(I_fine))), 'LineWidth', 1.4); hold on; grid on;
plot(y_g, 20*log10(abs(i_nl)/max(abs(i_nl))), 'LineWidth', 1.4);
plot(y_g, 20*log10(abs(I_focus)/max(abs(I_focus))), 'k--', 'LineWidth', 1.0);
xlim([-0.4 0.4]); ylim([-60 3]); xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('无噪（K = 1e-10）：G = %.1f×，旁瓣 %.1f dB', G_nl, sl_nl));
legend({'I_{fine}', 'I_{dc}', 'I_{focus}'}, 'Location', 'southwest', 'FontSize', 9);
nexttile;
fq  = (0:floor(n_g/2)-1)'/(n_g*dy_g);                               % 细图域频率轴 (cyc/m)
P_f = abs(fft(I_fine)); P_f = P_f/max(P_f);
I_f = abs(fft(i_nl));   I_f = I_f/max(I_f);
K_f = abs(fft(kern));   K_f = K_f/max(K_f);
plot(fq, -20*log10(max(K_f(1:floor(n_g/2)), 1e-14)), 'LineWidth', 1.3); hold on; grid on;
plot(fq, 20*log10(max(P_f(1:floor(n_g/2)), 1e-14)), 'LineWidth', 1.3);
plot(fq, 20*log10(max(I_f(1:floor(n_g/2)), 1e-14)), 'LineWidth', 1.3);
xlim([0 60]); ylim([-80 3]); xlabel('频率 f (cyc/m)'); ylabel('dB');
title('频域：反卷积把阻带抬到带内（未建模分量同步放大）');
legend({'1/|W| (dB)', 'I_{fine}', 'I_{dc}'}, 'Location', 'southwest', 'FontSize', 9);
exportgraphics(gcf, fullfile(out_root, 't15d_反卷积兑现.png'));

%% 5. 抽取 Δ 扫描 × 回波 SNR 扫描：兑现区与不可兑现区
D_list  = [0.0625 0.125 0.25 0.5 1.0 2.0];                          % 抽取步长扫描 (m)
kD_ds   = find(abs(D_list - W_ds/4) < 1e-9, 1);                     % 设计点 Δ = W/4 的列
nD = numel(D_list); nS = numel(SNR_list); nK = numel(K_scan);
G_best  = NaN(nS, nD); K_best = NaN(nS, nD); sl_best = NaN(nS, nD); cc_best = NaN(nS, nD);
G_curve = NaN(nS, nD, nK); C_curve = NaN(nS, nD, nK); SL_curve = NaN(nS, nD, nK); snr_prof = NaN(nS, nD);
for kD = 1:nD
    D_k = D_list(kD); n_stp = round(D_k/dy_snap);
    kk_d = (half+1):n_stp:(N_illum-half);                           % 抽取后的窗中心索引
    c_0  = conv(s_az, w_win);
    p_0  = bp_grid(c_0(kk_d+half), y_ill(kk_d), y_g, R_0, k_c);     % 该 Δ 下的无噪细图
    w_in = psf_width(y_g, p_0);                                     % 窗下界读数 (m)
    m_w  = abs(y_g) <= 0.5 + 1e-12;                                 % 相关/噪声统计窗口
    for kS = 1:nS
        p_in = p_0;
        if kS > 1
            sg = 10^(-SNR_list(kS)/20);                             % 每样点噪声标准差
            c_n = conv(s_az + sg*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2), w_win);
            p_in = bp_grid(c_n(kk_d+half), y_ill(kk_d), y_g, R_0, k_c);
        end
        snr_prof(kS,kD) = 20*log10(max(abs(p_0))/sqrt(mean(abs(p_in(m_w) - p_0(m_w)).^2)));
        for kK = 1:nK
            i_k = wiener_deconv(p_in, kern, K_scan(kK));
            G_curve(kS,kD,kK) = w_in/psf_width(y_g, i_k);
            C_curve(kS,kD,kK) = corr_win(i_k, I_focus, y_g, 0.5);
            SL_curve(kS,kD,kK) = psf_pslr(y_g, i_k);
            if is_ok(i_k, y_g, w_in, I_focus, G_need, SL_max, C_need)
                if isnan(G_best(kS,kD)) || G_curve(kS,kD,kK) > G_best(kS,kD)
                    G_best(kS,kD) = G_curve(kS,kD,kK); K_best(kS,kD) = K_scan(kK);
                    sl_best(kS,kD) = psf_pslr(y_g, i_k); cc_best(kS,kD) = C_curve(kS,kD,kK);
                end
            end
        end
    end
end
plog(fid, '\n=== 5. 抽取 Δ × 回波 SNR：兑现区（G ≥ %.1f、旁瓣 ≤ %.0f dB、复相关 ≥ %.2f）===', ...
    G_need, SL_max, C_need);
plog(fid, 'W = %.2f m（ρ_细 = %.4f m）；每格 = 可兑现的最大 G / 对应 K；「—」= 不可兑现', W_ds, w_fine);
hdr = '  SNR(dB)  ';
for kD = 1:nD, hdr = [hdr, sprintf('%-16s', sprintf('Δ=%.4g m', D_list(kD)))]; end %#ok<AGROW>
plog(fid, '%s', hdr);
for kS = 1:nS
    row = '';
    for kD = 1:nD
        if isnan(G_best(kS,kD))
            row = [row, sprintf('%-16s', '—')];                     %#ok<AGROW>
        else
            row = [row, sprintf('%-16s', sprintf('%.2f× (K=%.0e)', G_best(kS,kD), K_best(kS,kD)))]; %#ok<AGROW>
        end
    end
    plog(fid, '  %-9s %s', num2str(SNR_list(kS)), row);
end
plog(fid, '  同表（不加旁瓣/相关约束，只看读数能压多窄）—— 用于识别假象读数：');
for kS = 1:nS
    row = '';
    for kD = 1:nD
        [g_mx, i_mx] = max(G_curve(kS,kD,:));
        row = [row, sprintf('%-16s', sprintf('%.1f×/corr %.2f', g_mx, C_curve(kS,kD,i_mx)))]; %#ok<AGROW>
    end
    plog(fid, '  %-9s %s', num2str(SNR_list(kS)), row);
end
plog(fid, '  细图的信噪比（峰 / 噪声 rms）随 Δ：');
for kS = 1:nS
    row = '';
    for kD = 1:nD
        row = [row, sprintf('%-16s', sprintf('%.1f dB', snr_prof(kS,kD)))]; %#ok<AGROW>
    end
    plog(fid, '  %-9s %s', num2str(SNR_list(kS)), row);
end
plog(fid, '  设计点（Δ = W/4 = %.4f m）的完整权衡（G / 旁瓣 dB / 复相关）：', W_ds/4);
K_show = [1e-2 1e-3 1e-4 1e-5 1e-6 1e-8];
hdr2 = '    SNR(dB)  ';
for kc = 1:numel(K_show), hdr2 = [hdr2, sprintf('%-20s', sprintf('K=%.0e', K_show(kc)))]; end %#ok<AGROW>
plog(fid, '%s', hdr2);
for kS = 1:nS
    row = '';
    for kc = 1:numel(K_show)
        kK = find(abs(K_scan - K_show(kc)) < 1e-18, 1);
        row = [row, sprintf('%-20s', sprintf('%.2f×/%.0f/%.2f', G_curve(kS,kD_ds,kK), ...
            SL_curve(kS,kD_ds,kK), C_curve(kS,kD_ds,kK)))]; %#ok<AGROW>
    end
    plog(fid, '    %-9s %s', num2str(SNR_list(kS)), row);
end
kS_ok = find(~isnan(G_best(:, kD_ds)), 1, 'first');                  % 从高 SNR 往下首次可兑现
SNR_need = tern(isempty(kS_ok), NaN, SNR_list(kS_ok));
plog(fid, '  设计点（Δ = W/4 = %.4f m）：可兑现所需回波 SNR = %s dB（判据同时含旁瓣与复相关）', ...
    W_ds/4, num2str(SNR_need));
plog(fid, '  点：Δ = W/2 及更粗时折叠进入幅宽内，兑现倍数与复相关同时退化（见上表与 §6）。');

assert(~isnan(G_best(1, kD_ds)), '无噪时设计点应可兑现。');
assert(isnan(G_best(end, kD_ds)) || G_best(end,kD_ds) < G_best(1,kD_ds), ...
    '噪声应削弱兑现能力（SNR 30 dB 不应优于无噪）。');
assert(max(G_curve(end,:,:), [], 'all') > G_need, '低 SNR 下无约束读数仍能压窄（假象来源）。');

% 绘图：兑现区矩阵 + G 随 K 的曲线
figure('Name', '反卷积兑现区', 'Color', 'w', 'Position', [80,80,1020,420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
imagesc(1:nD, 1:nS, G_best); colorbar; hold on;
set(gca, 'XTick', 1:nD, 'XTickLabel', compose('%.4g', D_list), 'YTick', 1:nS, ...
    'YTickLabel', compose('%.4g', SNR_list));
xlabel('抽取步长 Δ (m)'); ylabel('回波 SNR (dB)');
title('可兑现的最大恢复倍数 G（空白 = 不可兑现）');
for kS = 1:nS
    for kD = 1:nD
        if ~isnan(G_best(kS,kD))
            text(kD, kS, sprintf('%.1f×', G_best(kS,kD)), 'HorizontalAlignment', 'center', 'FontSize', 9);
        end
    end
end
nexttile;
h_g = gobjects(nS, 1);
for kS = 1:nS
    h_g(kS) = plot(K_scan, squeeze(G_curve(kS, kD_ds, :)), 'o-', 'MarkerSize', 4); hold on;
end
set(gca, 'XScale', 'log'); grid on; yline(G_need, 'r--', 'G_{need} = 2');
xlabel('正则参数 K'); ylabel('恢复倍数 G = ρ_细 / w_{dc}');
title('Δ = W/4：G 是 K 的函数（不是信息给出的）');
legend(h_g, arrayfun(@(s) sprintf('回波 SNR %s dB', num2str(s)), SNR_list, 'UniformOutput', false), ...
    'Location', 'northwest', 'FontSize', 8);
exportgraphics(gcf, fullfile(out_root, 't15d_兑现区.png'));

%% 6. 抽取与幅宽：幅宽外折叠镜像（无混叠 / 有混叠两区）
W_m = 1.0;                                                          % 宽域实验用窗长 (m)
n_win_m = 2*round(W_m/2/dy_snap)+1; half_m = (n_win_m-1)/2;
w_m = (0.5 - 0.5*cos(2*pi*(0:n_win_m-1).'/(n_win_m-1))); w_m = w_m/sum(w_m);
D_m = [0.25 1.0 2.0];                                               % 三个 Δ：镜像周期 32 / 8 / 4 m
p_m_c = cell(numel(D_m), 1); pk_mirror = NaN(numel(D_m), 4); lvl_mirror = NaN(numel(D_m), 1);
plog(fid, '\n=== 6. 幅宽外折叠镜像（W = %.2f m，宽域 ±20 m）===', W_m);
plog(fid, '  %-8s %-14s %-30s %-12s', 'Δ(m)', '单侧幅宽(m)', '实测镜像位置 (m)', '镜像电平(dB)');
for k = 1:numel(D_m)
    D_k = D_m(k); n_stp = round(D_k/dy_snap);
    c_m = conv(s_az, w_m); kk_m = (half_m+1):n_stp:(N_illum-half_m);
    p_m = bp_grid(c_m(kk_m+half_m), y_ill(kk_m), y_w, R_0, k_c);
    p_m_c{k} = p_m;
    a_m = abs(p_m)/max(abs(p_m));
    loc = find_peaks_above(y_w, a_m, 0.5);                          % 幅度 0.5 以上的峰
    loc = loc(abs(loc) > 0.5);                                      % 去掉中心真目标
    pk_mirror(k, 1:min(4, numel(loc))) = loc(1:min(4, numel(loc)));
    if ~isempty(loc)
        lvl_mirror(k) = 20*log10(max(interp1(y_w, a_m, loc, 'linear', 0)));
    end
    plog(fid, '  %-8.2f %-14.3f %-30s %-12.1f', D_k, swath_of(D_k), ...
        mat2str(round(loc(1:min(4,end)), 3), 3), lvl_mirror(k));
end
plog(fid, '  解析：镜像位于 ±k·λR/(2Δ)（周期 = 幅宽的两倍 2·λR/(4Δ)），幅度与真目标同量级；');
plog(fid, '  目标或像点落到可用幅宽 ±λR/(4Δ) 之外即折回，故幅宽是反卷积的硬边界。');
plog(fid, '  各 Δ 的理论镜像前 4 个位置：');
for k = 1:numel(D_m)
    e_k = (1:4)*mirror_of(D_m(k));
    plog(fid, '    Δ = %.2f m：幅宽 ±%.3f m，镜像 ±%s m', D_m(k), swath_of(D_m(k)), mat2str(round(e_k, 3), 3));
end

for k = 1:numel(D_m)
    per_k = mirror_of(D_m(k));                                      % 镜像周期 λR/(2Δ) (m)
    loc_k = pk_mirror(k, ~isnan(pk_mirror(k,:)));
    if isempty(loc_k); continue; end
    j_k = round(abs(loc_k)/per_k);
    assert(all(abs(abs(loc_k) - j_k*per_k) < 1.5*dy_w) && all(j_k >= 1), ...
        '实测镜像位置应落在 ±k·λR/(2Δ) 上。');
end
assert(all(isnan(pk_mirror(1,:))), 'Δ = 0.25 m（镜像周期 32 m）时 ±20 m 内不应有镜像。');
assert(abs(min(abs(pk_mirror(2,:))) - mirror_of(1.0)) < 1.5*dy_w, ...
    'Δ = 1 m 的最内侧镜像应在 ±λR/(2Δ) = ±8 m。');
assert(abs(min(abs(pk_mirror(3,:))) - mirror_of(2.0)) < 1.5*dy_w, ...
    'Δ = 2 m 的最内侧镜像应在 ±λR/(2Δ) = ±4 m。');
assert(all(lvl_mirror([2 3]) > -6), '折叠镜像的幅度应与真目标同量级（≥ −6 dB）。');
plog(fid, '  ⇒ 镜像幅度 %.1f / %.1f dB（Δ = 1 / 2 m）—— 与真目标同量级；', lvl_mirror(2), lvl_mirror(3));
plog(fid, '    反卷积把折叠分量当带内信号一起放大，故幅宽是反卷积的硬边界。');

% 绘图：折叠镜像
figure('Name', '幅宽外的折叠镜像', 'Color', 'w', 'Position', [80,80,1000,420]);
cmap = lines(numel(D_m));
h_m = gobjects(numel(D_m), 1);
for k = 1:numel(D_m)
    h_m(k) = plot(y_w, 20*log10(abs(p_m_c{k})/max(abs(p_m_c{k})) + 1e-12), ...
        'LineWidth', 1.2, 'Color', cmap(k,:)); hold on;
end
for k = 1:numel(D_m)
    xline(swath_of(D_m(k)), ':', 'Color', cmap(k,:));
    xline(-swath_of(D_m(k)), ':', 'Color', cmap(k,:));
end
grid on; xlim([-20 20]); ylim([-60 5]); xlabel('方位 y (m)'); ylabel('归一化幅度 (dB)');
title('窗和 + 抽取后的细图：幅宽外目标以等幅镜像折回');
leg_m = cell(numel(D_m), 1);                          % 图例文本（逐条构造，避免 arrayfun 尺寸不匹配）
for k = 1:numel(D_m)
    leg_m{k} = sprintf('Δ = %.2f m（幅宽 ±%.1f m）', D_m(k), swath_of(D_m(k)));
end
legend(h_m, leg_m, 'Location', 'southwest', 'FontSize', 8);
exportgraphics(gcf, fullfile(out_root, 't15d_混叠镜像.png'));

%% 7. #13 的 0.04 m 何以是假象：#13 设计点复算 + 假象判据
W13 = 0.16;                                                         % #13 原型窗长 (m)
D13 = [dy_snap 2*dy_snap];                                          % #13 原型抽取步长 (m)：无抽取 / ≈0.04 m
n_win13 = 2*round(W13/2/dy_snap)+1; half13 = (n_win13-1)/2;
w13 = (0.5 - 0.5*cos(2*pi*(0:n_win13-1).'/(n_win13-1))); w13 = w13/sum(w13);
kern13 = kernel_on_grid(w13, K_up, n_g);
w13_win = NaN(numel(D13), 1); w13_dc = NaN(numel(D13), numel(K_scan));
c13_all = NaN(numel(D13), numel(K_scan)); pk13_all = NaN(numel(D13), numel(K_scan));
plog(fid, '\n=== 7. #13 设计点（W = %.2f m，Δ = %.5f / %.5f m）复算 ===', W13, D13(1), D13(2));
for kD = 1:numel(D13)
    n_stp = round(D13(kD)/dy_snap);
    c13 = conv(s_az, w13); kk13 = (half13+1):n_stp:(N_illum-half13);
    p13 = bp_grid(c13(kk13+half13), y_ill(kk13), y_g, R_0, k_c);     % #13 设计点的无噪细图
    w13_win(kD) = psf_width(y_g, p13);
    for kK = 1:numel(K_scan)
        i13 = wiener_deconv(p13, kern13, K_scan(kK));
        w13_dc(kD,kK)   = psf_width(y_g, i13);
        c13_all(kD,kK)  = corr_win(i13, I_focus, y_g, 0.5);
        pk13_all(kD,kK) = peak_offset(y_g, i13);
    end
    plog(fid, '  Δ = %.5f m：窗下界读数 %.5f m（设计 0.3635W = %.5f m）', ...
        D13(kD), w13_win(kD), rho_win(W13));
end
kK_mid   = find(abs(K_scan - 1e-10) < 1e-12, 1);                    % 中档正则
kK_small = find(abs(K_scan - 1e-14) < 1e-12, 1);                    % 小正则（假象区）
plog(fid, '  同一份无噪细图（Δ = %.5f m）：K = 1e-10 → w_dc = %.5f m（复相关 %.3f、峰位 %.4f m）', ...
    D13(2), w13_dc(2,kK_mid), c13_all(2,kK_mid), pk13_all(2,kK_mid));
plog(fid, '                                  K = 1e-14 → w_dc = %.5f m（复相关 %.3f、峰位 %.4f m）', ...
    w13_dc(2,kK_small), c13_all(2,kK_small), pk13_all(2,kK_small));
plog(fid, '  读数随 K 跨越 %.1f×（%.5f ~ %.5f m，同一份数据）—— 分辨率读数是正则参数的函数，不是信息量。', ...
    max(w13_dc(2,:))/min(w13_dc(2,:)), min(w13_dc(2,:)), max(w13_dc(2,:)));
plog(fid, '  全 K 扫描（Δ = %.5f m，读数 w_dc / 复相关）：', D13(2));
for kK = 1:numel(K_scan)
    plog(fid, '    K = %.0e : %.5f m / %.3f', K_scan(kK), w13_dc(2,kK), c13_all(2,kK));
end
plog(fid, '  要做到 0.04 m 需在 f = %.2f cyc/m 处增益 %.1f dB（窗阻带 ≤ −31 dB）：', ...
    1/0.04, -20*log10(max(interp1(fr, Wf_h, 1/0.04), 1e-14)));
plog(fid, '  0.04 m 与 #13 原型的抽取步长 Δ 同量级（读数/网格下限），且需求增益落在窗阻带；');
plog(fid, '  幅宽外折叠镜像幅度可达 0 dB（§6），故任何 −40 dB 量级的未建模分量（噪声 / 折叠 / 相位残余）');
plog(fid, '  都会被 30–60 dB 的反卷积增益抬到 O(1) → 判定为混叠假象（不可信，不进汇报）。');

assert(max(w13_dc(2,:))/min(w13_dc(2,:)) > 3, '同一份细图的读数应随 K 跨越 3 倍以上（读数是自由的）。');
assert(c13_all(2,kK_small) < c13_all(2,kK_mid), '极小正则应把复相关拉低（假象区）。');
assert(-20*log10(max(interp1(fr, Wf_h, 1/0.04), 1e-14)) > 20, '0.04 m 对应的增益需求应落在阻带。');
assert(0.04 < rho_win(W13) && 0.04 > 0.5*dy_snap, '#13 的 0.04 m 应落在窗下界之下、原始格距之上。');

% 绘图：#13 设计点的假象证据
figure('Name', '#13 点的反卷积假象', 'Color', 'w', 'Position', [80,80,1020,420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
semilogx(K_scan, w13_dc(1,:), 'o-', 'LineWidth', 1.4, 'MarkerSize', 4); hold on;
semilogx(K_scan, w13_dc(2,:), 's-', 'LineWidth', 1.4, 'MarkerSize', 4);
yline(w13_win(2), 'k--', '窗下界 \rho_细'); yline(0.04, 'r:', '#13 读数 0.04 m');
yline(0.885*D13(2), 'm:', '抽取 Nyquist 下限 0.885Δ');
set(gca, 'YScale', 'log'); grid on; xlabel('正则参数 K'); ylabel('反卷积读数 w_{dc} (m)');
title('同一条细图：读数由 K 决定（0.015 ~ 0.064 m，4× 自由）');
legend({'\Delta = 0.0156 m（无抽取）', '\Delta = 0.03125 m'}, 'Location', 'southwest', 'FontSize', 8);
nexttile;
semilogx(K_scan, c13_all(2,:), 's-', 'LineWidth', 1.4, 'MarkerSize', 4); hold on; grid on;
plot(K_scan, abs(pk13_all(2,:))/dy_g, '^-', 'LineWidth', 1.2, 'MarkerSize', 4);
yline(0.9, 'k:', '复相关 0.90'); xlabel('正则参数 K'); ylabel('复相关 / 峰位偏移（格数）');
title('假象检验：压窄的同时峰位偏移、相关下降');
legend({'与真值复相关', '峰位偏移（格数）'}, 'Location', 'southwest', 'FontSize', 9);
exportgraphics(gcf, fullfile(out_root, 't15d_反卷积假象.png'));

%% 8. R3 接口：反卷积不改变细支路的相位容差（口径不混写）
Q_pi = [0 0.25 0.5 1.0];                                            % 整段驻留残余二次相位（边缘，π）
w_r3 = NaN(numel(Q_pi), 2); cc_r3 = NaN(numel(Q_pi), 1);            % [反卷积前, 反卷积后] 宽度 + 复相关
ref_q = [];
for q = 1:numel(Q_pi)
    u   = 2*y_ill/L_illum;                                          % 归一化孔径坐标 [-1,1]
    s_q = s_az.*exp(1i*Q_pi(q)*pi*u.^2);                            % 残余二次相位（R3 口径：整段驻留）
    c_q = conv(s_q, w_win);
    kk_q = (half+1):round(0.25/dy_snap):(N_illum-half);
    p_q = bp_grid(c_q(kk_q+half), y_ill(kk_q), y_g, R_0, k_c);      % 两叉细图（W = 1 m，Δ = 0.25 m）
    i_q = wiener_deconv(p_q, kern, 1e-10);                          % 同一正则档反卷积
    w_r3(q,:) = [psf_width(y_g, p_q), psf_width(y_g, i_q)];
    if q == 1
        ref_q = i_q;                                                % Q = 0 参考
    else
        cc_r3(q) = corr_win(i_q, ref_q, y_g, 0.5);
    end
end
plog(fid, '\n=== 8. R3 接口（细图档：残余双程相位 π/2，出处 #22 / 论文 §0.2）===');
plog(fid, '  %-8s %-16s %-16s %-16s', 'Q/π', '反卷积前宽(m)', '反卷积后宽(m)', '与 Q=0 复相关');
for q = 1:numel(Q_pi)
    plog(fid, '  %-8.2f %-16.6f %-16.6f %-16s', Q_pi(q), w_r3(q,1), w_r3(q,2), ...
        tern(q == 1, '—', sprintf('%.4f', cc_r3(q))));
end
plog(fid, '  两叉细图的相干孔径是窗 W（谱限带），对整段驻留的平滑残余不敏感（与 #22 §6 一致）：');
plog(fid, '  Q 从 0 到 π（= R3 = π/2 的 2 倍）时，反卷积后宽度 %.5f → %.5f m（%.2f%%），复相关 %.3f。', ...
    w_r3(1,2), w_r3(end,2), 100*(w_r3(end,2)/w_r3(1,2) - 1), cc_r3(end));
plog(fid, '  ⇒ 反卷积是相位历史之后的线性后处理：既不增加相干孔径，也不改变残余相位的口径。');
plog(fid, '    R3（π/2 双程相位，细图档）只能用相位预算保证；**不得**用反卷积放宽。');

assert(all(abs(diff(w_r3(:,2))) < 0.2*mean(w_r3(:,2))), '细图宽度对整段平滑残余应几乎不敏感。');
assert(cc_r3(end) > 0.5, 'Q = π 时与 Q = 0 的复相关仍应较高（限带不敏感）。');

% 绘图：R3 接口
figure('Name', 'R3 接口：反卷积不改变相位容差', 'Color', 'w', 'Position', [80,80,920,400]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
plot(Q_pi, w_r3(:,1), 'o-', 'LineWidth', 1.4); hold on; grid on;
plot(Q_pi, w_r3(:,2), 's-', 'LineWidth', 1.4);
xlabel('残余二次相位 Q/π（整段驻留边缘）'); ylabel('细图 -3 dB 宽 (m)');
title('两叉细图（W = 1 m）对整段平滑残余不敏感');
legend({'反卷积前', '反卷积后'}, 'Location', 'northwest', 'FontSize', 9);
nexttile;
plot(Q_pi(2:end), cc_r3(2:end), 's-', 'LineWidth', 1.4); hold on; grid on;
yline(0.9, 'k:', '0.90'); xlabel('残余二次相位 Q/π'); ylabel('与 Q = 0 的复相关');
title('反卷积不能「救回」相位残余（R3 不因此放宽）');
exportgraphics(gcf, fullfile(out_root, 't15d_细图容差R3.png'));

%% 9. 导出与结论
sw_scan = swath_of(D_list);                                         % 各 Δ 的单侧可用幅宽 (m)
save(fullfile(out_root, 't15d_反卷积.mat'), 'D_list', 'SNR_list', 'K_scan', 'G_best', 'K_best', ...
    'sl_best', 'cc_best', 'G_curve', 'C_curve', 'SL_curve', 'snr_prof', 'w_focus', 'w_fine', 'w_dc_nl', 'G_nl', ...
    'cc_nl', 'sl_nl', 'res_id', 'f_z1', 'att_z1', 'att_sl1', 'D_m', 'pk_mirror', 'W13', 'D13', ...
    'w13_win', 'w13_dc', 'c13_all', 'Q_pi', 'w_r3', 'cc_r3', 'dy_g', 'sw_scan');
plog(fid, '\n=== 9. 判定 ===');
plog(fid, '【有条件下成立】窗口求和确实可逆（恒等式相对残差 %.1e），但兑现被三件事锁死：', res_id);
plog(fid, '(i) 噪声：设计点 Δ = W/4 上，需回波 SNR ≥ %s dB 才同时满足 G ≥ %.1f、旁瓣 ≤ %.0f dB、复相关 ≥ %.2f；', ...
    num2str(SNR_need), G_need, SL_max, C_need);
plog(fid, '(ii) 幅宽：目标落到 ±λR/(4Δ) 之外以等幅（0 dB）镜像折回，反卷积把镜像一起放大；');
plog(fid, '(iii) 增益：把读数做到窗下界 0.3635W 以下需在窗阻带加 30 dB 以上增益，未建模分量被同等放大。');
plog(fid, '无噪无抽取时可把 %.4f m 恢复到 %.5f m（G = %.1f×、复相关 %.3f、旁瓣 %.1f dB）——「可逆低通」这半边成立；', ...
    w_fine, w_dc_nl, G_nl, cc_nl, sl_nl);
plog(fid, '但 #13 的 0.04 m 落在「读数由 K / 折叠决定」的区（本票同点复算 0.015 ~ 0.064 m 可任意读出），判为混叠假象。');
plog(fid, '接口：反卷积不改 S_data / R_pc，不引入新接缝；也不改 R3（细图档 π/2，出处 #22）。');
plog(fid, '结果：t15d_反卷积.mat；图：t15d_信号链 / t15d_恒等式 / t15d_窗传递函数 /');
plog(fid, '  t15d_反卷积兑现 / t15d_兑现区 / t15d_混叠镜像 / t15d_反卷积假象 / t15d_细图容差R3 (.png)');
fclose(fid);

%% ============================ 局部函数 ============================
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
%AZ_ECHO_1D 单点目标方位一维回波：双程 sinc² 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以零多普勒为基准
end

function p = bp_grid(s_c, y_c, y_g, R_0, k_c)
%BP_GRID 方位后向投影（整段驻留相干匹配滤波）；分块计算以免大矩阵。
y_c = y_c(:); y_g = y_g(:); p = zeros(numel(y_g), 1);
n_ch = 256;                                                % 每块输出点数
for a = 1:n_ch:numel(y_g)
    b = min(a+n_ch-1, numel(y_g));
    E = exp(1i*2*k_c*(sqrt((y_c - y_g(a:b).').^2 + R_0^2) - R_0));
    p(a:b) = (s_c(:).' * E).';
end
end

function kern = kernel_on_grid(w, k_up, n)
%KERNEL_ON_GRID 把 dy_snap 上的求和窗放到细网格 n 上的环形核：偏移 0 落在索引 1。
half = (numel(w)-1)/2;                                     % 窗半长（原始采样点数）
kern = zeros(n, 1);
kern(mod(((-half:half)*k_up)', n) + 1) = w;
end

function [p_dc, Wf] = wiener_deconv(p, kern, K_reg)
%WIENER_DECONV 维纳 / Tikhonov 反卷积：Î(f) = P(f)·conj(W(f)) / (|W(f)|² + K)。
n = numel(p);
Wf = fft(kern, n);
p_dc = ifft(fft(p(:)) .* conj(Wf) ./ (abs(Wf).^2 + K_reg));
end

function [f_lm, i_lm] = local_minima(f, a)
%LOCAL_MINIMA 曲线 a(f) 的局部极小点（含零点），用于找传递函数的零点。
i_lm = find(a(2:end-1) <= a(1:end-2) & a(2:end-1) <= a(3:end)) + 1;
f_lm = f(i_lm);
end

function loc = find_peaks_above(y, a, thr)
%FIND_PEAKS_ABOVE 高于阈值 thr 的局部极大点位置（替代 findpeaks，免工具箱依赖）。
i_pk = find(a(2:end-1) > a(1:end-2) & a(2:end-1) >= a(3:end) & a(2:end-1) > thr) + 1;
loc = y(i_pk);
loc = loc(:);
end

function w3 = psf_width(y, p)
%PSF_WIDTH 剖面 p(y) 的 -3 dB 全宽（dB 域线性插值），口径沿用 design_antialias_azimuth.m。
a = abs(p(:)); a = a/max(a); Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0; w3 = NaN; return; end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
end

function sl = psf_pslr(y, p)
%PSF_PSLR 最高旁瓣电平 (dB)：主瓣走到第一个局部极小（口径同 design_antialias_azimuth.m）。
a = abs(p(:))./max(abs(p(:))); Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last'); ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0; sl = NaN; return; end
jl = il; while jl > 1 && a(jl-1) <= a(jl); jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr); jr = jr + 1; end
if jl >= i0 || jr <= i0
    nm = max(1, round(0.6*psf_width(y, p)/(y(2)-y(1))));
    jl = max(1, i0-nm); jr = min(numel(a), i0+nm);
end
ml = false(size(a)); ml(jl:jr) = true;
sl = 20*log10(max(a(~ml))/a(i0));
end

function c = corr_win(a, b, y, span)
%CORR_WIN 中心 ±span 内的复相关模：|⟨b,a⟩|/(‖a‖‖b‖)。
m = abs(y) <= span + 1e-12;
a = a(m); b = b(m);
c = abs(b'*a)/(norm(a)*norm(b));
end

function off = peak_offset(y, p)
%PEAK_OFFSET 剖面峰值位置相对原点的偏移 (m)。
[~, i0] = max(abs(p(:)));
off = y(i0);
end

function ok = is_ok(i_dc, y, w_win, I_focus, G_need, SL_max, C_need)
%IS_OK 兑现判据：恢复倍数、最高旁瓣、与真值复相关、峰位偏移四条同时满足。
w_dc = psf_width(y, i_dc);
if isnan(w_dc); ok = false; return; end
ok = (w_win/w_dc >= G_need) && (psf_pslr(y, i_dc) <= SL_max) && ...
     (corr_win(i_dc, I_focus, y, 0.5) >= C_need) && (abs(peak_offset(y, i_dc)) <= 2*(y(2)-y(1)));
end

function s = tern(c, a, b)
%TERN 条件选择。
if c; s = a; else; s = b; end
end

function plog(fid, fmt, varargin)
%PLOG 同时写 UTF-8 日志与控制台。
fprintf(fid, [fmt, '\n'], varargin{:});
fprintf(1, [fmt, '\n'], varargin{:});
end
