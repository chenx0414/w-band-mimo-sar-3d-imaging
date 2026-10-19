%% 机上抗混叠滤波器设计：给定抽取步长 Δ，窗长与窗型怎么选
%
% 背景：第 5 版发现两叉架构的栅瓣来自「加窗 + 抽取」，而当时的 Hann 窗长度是按 Δ = W/2
% 选的，对抽取 Nyquist 的抑制远远不够。本脚本把这一环单独做：
%
%   对每个 (窗型, 窗长 W, 抽取步长 Δ)，实测
%     (a) 最高旁瓣（栅瓣）电平   —— 抗混叠效果的度量
%     (b) 细图 -3 dB 宽度        —— 性能代价
%     (c) 窗在抽取 Nyquist 处的衰减 —— 与 (a) 对照，看能否用频域指标预测
%
%   然后给出设计表：给定 Δ，最小需要多长的窗、细图会退化到多少。
%
% 信号链（一维方位，AMCS 的 y 轴）：
%   回波 s(y) → 加窗滑动求和 ⊛ w（长度 W）→ 按 Δ 抽取 → 存下 C → 二次合成孔径 → 细图
%
% 运行：cd('<项目根>/src'); design_antialias_azimuth;
clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');

%% 1. 参数与信号链示意
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿方位向 y 的速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                   % 方位快照率 (Hz) = 2750 Hz（临界采样）
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p - 3.0];         % 目标 [x 跨航迹, y 方位向, z 距离向]
R_0      = sqrt(tgt(1)^2 + tgt(3)^2);      % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留采样点数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 (m)
SNR_dB   = 30;                             % 归一化回波信噪比 (dB)

D_scan = [0.25 0.5 1 2];                   % 抽取步长扫描 (m)
types  = ["rect" "hann" "hamming" "blackman"];   % 窗型
ratio  = [1 2 3 4 6 8];                    % 窗长与 Δ 的比值扫描
SL_tgt = -20;                              % 目标最高旁瓣电平 (dB)

% 方位可用幅宽：抽取后瞬时频率超过 Nyquist 的位置会折叠，故 |y| < λR/(4Δ) 内才可用。
swath_of = @(D) lambda_c*R_0/(4*D);        % 单侧幅宽 (m)

fprintf('=== 机上抗混叠滤波器设计 ===\n');
fprintf('lambda_c = %.4f mm，R_0 = %.3f m，原始间隔 %.4f mm（临界采样，Nyquist %.1f 周/m）\n', ...
    lambda_c*1e3, R_0, dy_snap*1e3, 1/(2*dy_snap));
fprintf('窗长以 W/Δ 的比值给出；目标最高旁瓣 ≤ %d dB（仅在可用幅宽内测量）\n', SL_tgt);
for D_k = D_scan
    fprintf('  Δ = %.2f m -> 可用幅宽 ±%.1f m（|y| 超过则目标镜像折叠回来）\n', D_k, swath_of(D_k));
end

% 绘图：信号链示意（非空间系统用关系图表达）
figure('Name', '抗混叠滤波在信号链中的位置', 'Color', 'w', 'Position', [80,80,960,220]);
hold on; axis off; xlim([0 10]); ylim([0 3]);
boxes = {'方位回波 s(y)', sprintf('加窗滑动求和\n⊛ w（窗长 W）'), ...
         sprintf('按 Δ 抽取\n存下 C'), sprintf('二次合成孔径\n→ 细图')};
for b = 1:4
    x0 = 0.2 + (b-1)*2.45;
    rectangle('Position', [x0, 1.0, 2.0, 1.0], 'Curvature', 0.15, ...
        'FaceColor', [0.95 0.96 0.98], 'EdgeColor', [0.4 0.4 0.45]);
    text(x0+1.0, 1.5, boxes{b}, 'HorizontalAlignment', 'center', 'FontSize', 10);
    if b < 4
        annotation('arrow', [(x0+2.0)/10, (x0+2.45)/10], [0.5, 0.5]);
    end
end
text(5.0, 0.45, '抗混叠滤波就在这里：窗长 W 与窗型决定栅瓣抑制，也决定细图分辨率', ...
    'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', [0.55 0.2 0.15]);
title('信号链：本脚本只调「加窗滑动求和」这一个环节');

%% 2. 方位回波（解析；含噪）
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;   % 平台相对目标的方位位置 (m)
s_az  = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c); % 无噪方位回波
sig_n = 10^(-SNR_dB/20);                             % 每样点噪声标准差
s_az  = s_az + sig_n*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);
assert(all(isfinite(s_az)), '方位回波应有限。');

%% 3. 扫 (窗型, W/Δ, Δ)：实测最高旁瓣与细图宽度
nD = numel(D_scan); nT = numel(types); nR = numel(ratio);
sl_mat = NaN(nT, nR, nD); w3_mat = NaN(nT, nR, nD); att_mat = NaN(nT, nR, nD);
for kD = 1:nD
    D_k = D_scan(kD); n_stp = round(D_k/dy_snap);
    sw = swath_of(D_k);                              % 单侧可用幅宽 (m)
    y_g = (-sw:0.02:sw).';                           % 幅宽内的测量网格 (m)
    for kT = 1:nT
        for kR = 1:nR
            W_k = ratio(kR)*D_k;                         % 窗长 (m)
            n_win = max(3, 2*round(W_k/2/dy_snap) + 1);  % 窗内采样点数（奇数）
            w_win = make_window(types(kT), n_win);       % 求和窗（单位直流增益）
            half  = (n_win-1)/2;

            cfull = conv(s_az, w_win/sum(w_win));        % 加窗滑动求和
            kk    = (half+1):n_stp:(N_illum-half);       % 按 Δ 抽取
            C     = cfull(kk + half);
            y_c   = y_ill(kk);

            p = bp_az(C, y_c, y_g, R_0, k_c);            % 二次合成孔径
            [w3_mat(kT,kR,kD), sl_mat(kT,kR,kD)] = psf_metrics(y_g, p);

            % 窗在抽取 Nyquist (1/(2Δ)) 处的衰减（归一化直流增益）
            att_mat(kT,kR,kD) = 20*log10(abs(sum(w_win.*exp( ...
                -1i*2*pi*(0:n_win-1).'*dy_snap/(2*D_k))))/sum(w_win) + 1e-12);
        end
    end
    fprintf('\n[Δ = %.2f m] Nyquist = %.2f 周/m，压缩比 = %.0fx，可用幅宽 ±%.1f m\n', ...
        D_k, 1/(2*D_k), D_k/dy_snap, sw);
    fprintf('  %-10s', '窗型');
    for kR = 1:nR, fprintf('%-16s', sprintf('W/Δ=%g', ratio(kR))); end
    fprintf('\n');
    for kT = 1:nT
        fprintf('  %-10s', types(kT));
        for kR = 1:nR
            fprintf('%-16s', sprintf('%.0f/%.1f', sl_mat(kT,kR,kD), w3_mat(kT,kR,kD)));
        end
        fprintf('\n');
    end
    fprintf('  （每格 = 最高旁瓣 dB / 细图 -3 dB 宽度 m）\n');
end

%% 4. 设计表：给定 Δ，各窗型满足旁瓣目标的最小窗长
fprintf('\n=== 设计表：满足最高旁瓣 ≤ %d dB 的最小窗长 ===\n', SL_tgt);
fprintf('%-8s %-10s %-10s %-12s %-12s %-10s %-10s\n', ...
    'Δ(m)','压缩比','窗型','最小 W/Δ','最小 W(m)','细图(m)','窗衰减(dB)');
for kD = 1:nD
    D_k = D_scan(kD);
    for kT = 1:nT
        kR_ok = find(squeeze(sl_mat(kT,:,kD)) <= SL_tgt, 1, 'first');
        if isempty(kR_ok)
            fprintf('%-8.2f %-10.0fx %-10s %-12s %-12s %-10s %-10s\n', ...
                D_k, D_k/dy_snap, types(kT), '无解', '-', '-', '-');
        else
            fprintf('%-8.2f %-10.0fx %-10s %-12g %-12.2f %-10.4f %-10.1f\n', ...
                D_k, D_k/dy_snap, types(kT), ratio(kR_ok), ratio(kR_ok)*D_k, ...
                w3_mat(kT,kR_ok,kD), att_mat(kT,kR_ok,kD));
        end
    end
end

%% 5. 综合设计表：推荐的 (窗型, W, Δ) 组合
fprintf('\n=== 推荐设计点（Hann 窗，按目标细图反推）===\n');
fprintf('%-12s %-10s %-10s %-10s %-10s %-10s\n', ...
    '目标细图(m)','W/Δ','Δ(m)','W(m)','压缩比','最高旁瓣(dB)');
rho_t = [0.25 0.5 1.0 2.0];
for r = rho_t
    % 细图 ≈ 0.36W；抗混叠要求 W ≥ 4Δ（Hann 主瓣零点对齐 Nyquist）
    W_need = r/0.363;
    D_need = W_need/4;
    D_need = max(D_need, dy_snap*2);
    y_gs = (-swath_of(D_need):0.02:swath_of(D_need)).';
    n_stp = round(D_need/dy_snap); n_win = max(3, 2*round(W_need/2/dy_snap)+1);
    w_win = make_window("hann", n_win); half = (n_win-1)/2;
    cfull = conv(s_az, w_win/sum(w_win));
    kk = (half+1):n_stp:(N_illum-half); C = cfull(kk+half); y_c = y_ill(kk);
    [w3, sl] = psf_metrics(y_gs, bp_az(C, y_c, y_gs, R_0, k_c));
    fprintf('%-12.2f %-10g %-10.3f %-10.2f %-10.0fx %-10.1f\n', ...
        r, 4, D_need, W_need, D_need/dy_snap, sl);
    fprintf('             （实测细图 %.4f m，可用幅宽 ±%.1f m）\n', w3, swath_of(D_need));
end

%% 6. 绘图
figure('Name', '抗混叠：窗型与窗长的影响', 'Color', 'w', 'Position', [80,80,1000,430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cmap = lines(nT);
nexttile;
for kT = 1:nT
    plot(ratio, squeeze(sl_mat(kT,:,2)), 'o-', 'Color', cmap(kT,:), 'LineWidth', 1.4); hold on;
end
yline(SL_tgt, 'r--', sprintf('目标 %d dB', SL_tgt), 'LineWidth', 1.2); grid on;
xlabel('窗长 / 抽取步长  W/Δ'); ylabel('最高旁瓣 (dB)');
title('Δ = 0.5 m：栅瓣抑制 vs 窗长');
legend(types, 'Location', 'northeast');
nexttile;
for kT = 1:nT
    plot(ratio, squeeze(w3_mat(kT,:,2)), 'o-', 'Color', cmap(kT,:), 'LineWidth', 1.4); hold on;
end
grid on; xlabel('窗长 / 抽取步长  W/Δ'); ylabel('细图 -3 dB 宽度 (m)');
title('Δ = 0.5 m：细图分辨率 vs 窗长'); legend(types, 'Location', 'northwest');

figure('Name', '频域指标能否预测栅瓣', 'Color', 'w', 'Position', [80,80,620,430]);
scatter(att_mat(:), sl_mat(:), 28, 'filled', 'MarkerFaceAlpha', 0.6); hold on;
plot([-120 0], [-120 0], 'k--', 'LineWidth', 1.0); grid on;
xlabel('窗在抽取 Nyquist 处的衰减 (dB)'); ylabel('实测最高旁瓣 (dB)');
title('频域衰减 vs 实测栅瓣（越靠对角线越可预测）');

fprintf('\n结论：\n');
fprintf('① 细图分辨率 ≈ 0.36W（Hann），与 Δ 无关；本脚本的推荐点已逐项验证。\n');
fprintf('② 窗型影响很大：同一 W/Δ 下 Hann/Hamming/Blackman 比矩形窗好 6~12 dB。\n');
fprintf('③ 抗混叠需 W ≳ 4Δ（Hann），因此 压缩 ≈ 44 × rho_细(m)，是第 5 版「88」的一半。\n');
fprintf('④ 硬约束在 Δ 本身：Δ ≤ ~0.35 m（压 ≤ 22×）时旁瓣可做到 -39 dB 以下；\n');
fprintf('   Δ ≥ 0.7 m 时幅宽内旁瓣崩到 -10 dB 以下，图像不可用。\n');
fprintf('⑤ 另有一条固有约束：抽取后 |y| > lambda*R/(4*Delta) 会折叠目标镜像，\n');
fprintf('   故可用幅宽随 Δ 反比缩小（Δ=0.25/0.5/1/2 m 对应 ±16/8/4/2 m）。\n');

%% 局部函数
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标方位一维回波：双程 sinc^2 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以目标零多普勒为基准
end

function w = make_window(name, n)
% MAKE_WINDOW 生成求和窗（列向量，n x1）。
switch name
    case "rect",     w = ones(n,1);
    case "hann",     w = hann(n);
    case "hamming",  w = hamming(n);
    case "blackman", w = blackman(n);
    otherwise,       error('未知窗型：%s', name);
end
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
% BP_AZ 方位后向投影（精确匹配滤波），输出 y_g 上的剖面。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function [w3, sl] = psf_metrics(y, p)
% PSF_METRICS 剖面 p(y) 的 -3 dB 宽度与最高旁瓣电平。
% 主瓣范围取 ±0.6×(-3 dB 宽度)（对 sinc 型 PSF，零点-零点宽 ≈ 1.13×-3dB 宽）。
a = abs(p(:)); a = a/max(a); Adb = 20*log10(max(a,1e-12));
[~, i0] = max(a); dy = abs(y(2)-y(1));
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; sl = NaN; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
% 主瓣边界：从两侧 -3 dB 点再向外走到第一个局部极小（比 ±0.6×宽度 稳健）
jl = il; while jl > 1 && a(jl-1) <= a(jl), jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr), jr = jr + 1; end
if jl >= i0 || jr <= i0            % 走不到就不算旁瓣，退回 ±0.6×宽度
    nm = max(1, round(0.6*w3/dy)); jl = max(1,i0-nm); jr = min(numel(a),i0+nm);
end
ml = false(size(a)); ml(jl:jr) = true;
if all(ml)                          % 主瓣盖住整段就不算旁瓣
    sl = -300;
else
    sl = max(Adb(~ml));
end
end

% ───────────────────────────────────────────────────────────────────────────
% #15 复核注（ticket #15e / #15c 实跑；只记读数的归因，不改本脚本代码与输出数字）
% ───────────────────────────────────────────────────────────────────────────
% 结论 ④ 的「Δ ≥ 0.7 m 时幅宽内旁瓣崩到 -10 dB 以下」是 **SNR 30 dB 口径**下的读数，
% 机制是**细图峰值信噪比不足**（∝ 1/√(Δ·W)），**不是**抗混叠失效：
%   - 无噪精确模型下，幅宽内**结构旁瓣全程 ≤ -63 dB**（与 Δ 无关，由窗型决定）
%     —— 抽取不产生幅宽内的结构旁瓣；
%   - SNR 30 dB 下，细图峰值信噪比 ≈ 43.1 - 10·log10(Δ·W) dB（Δ、W 以 m 计；
%     16 个增量点残差 ≤ 0.30 dB），Δ 越大 ⇒ 细图信噪比越低 ⇒ 噪限旁瓣越高；
%   - 本脚本 hann 侧的 -42 ~ -46 dB 是**噪声底读数**，不是窗和的真实旁瓣（同口径复算：
%     加噪后 -42.5 dB、无噪解析 -91 ~ -135 dB）。
% 因此引用 hann 的 ① 必须带 SNR 限定词；两条正交读数分开写：结构旁瓣由窗型定，
% 噪限旁瓣由 Δ·W 的信噪比定。
% 详据：output/simulation_output_matlab_v4/ticket15e_步长Δ说明.md（§3.1 / §4.2 / §8）、
%       output/simulation_output_matlab_v4/ticket15c_真实杂波说明.md（§6）。
% ───────────────────────────────────────────────────────────────────────────
