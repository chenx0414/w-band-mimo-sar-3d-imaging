%% 第 5 版（MVP）：两叉架构的「三口径」公平对比
% ── 系统模型（文字）────────────────────────────────────────────────────────
%   回波 s(y_ill) ──[机上：加窗滑动求和 W，再按 Δ 抽取]──> C(y_n)  下传 N_st 点
%                    ├─ 支路 A 粗图：C 再求和到 ~L_e          （实时、低分辨）
%                    └─ 支路 B 细图：C 的全域匹配滤波 BP/ω-k  （地面、高分辨）
%   地面统一用 ω-k，避免算法差异混入数据量差异。
% ── 对比口径（为什么必须分三个）──────────────────────────────────────────────
%   A 等孔径：普通子孔径 L_A = 2*lambda*R_0/W（Hann 幅度裙带使有效多普勒带宽加倍）
%   B 等数据：普通子孔径 L_B = N_st*dy_snap（同样多的下传快照）
%   C 等驻留：覆盖整个驻留所需下传量——两叉 N_st  vs  普通 N_illum
%   参考基线（方案口径）：中心 12 m 子孔径 + Hann + ω-k
% ───────────────────────────────────────────────────────────────────────────
clear; clc; close all;
rng(0);                                            % 固定噪声实现，保证结果可复现

%% 1. 参数
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
B_r      = 150e6;                          % LFM 调频带宽 (Hz)，带宽口径已钉死
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿航迹速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                   % 方位快照率 (Hz)
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
x_t      = -5.0;                           % 目标跨航迹位置 (m)
R_0      = sqrt(x_t^2 + (H_p-3.0)^2);      % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效虚拟口径 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留快照数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 (m)
L_sar    = 12.0;                           % 方案口径处理孔径 (m)
N_s      = round(L_sar/dy_snap)+1;         % 12 m 内快照数 = 769
SNR_dB   = 30;                             % 归一化回波信噪比 (dB)
rho_spec = [1.000, 6.6672, c_0/(2*B_r)];   % 三轴指标上限 [方位 跨航迹 距离] (m)
W_scan   = [0.5 1 2 4];                    % 求和窗扫描 (m)
D_scan   = W_scan/4;                       % 抽取步长 = W/4（抗混叠设计推荐值）
y_g      = (-20:0.002:20).';               % 剖面测量网格 (m)，1 mm 级
assert(mod(N_illum,2) == 1, '驻留快照数应为奇数。');
fprintf('λ = %.4f mm | R_0 = %.3f m | L_e = %.3f m | 驻留 %.2f m / %d 快照\n', ...
    lambda_c*1e3, R_0, L_e, L_illum, N_illum);

%% 2. 方位回波（单点目标：双程 sinc^2 包络 + 球面波相位 + 噪声）
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;            % 平台相对目标方位位置 (m)
s_az  = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c) ...
      + 10^(-SNR_dB/20)*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);
assert(all(isfinite(s_az)), '方位回波应有限。');
ci = (N_illum+1)/2;                                           % 驻留中心索引

%% 3. 两叉架构：扫 W（Δ = W/4），量粗图 / 细图 / 下传量
nW   = numel(W_scan);
N_st = zeros(nW,1); phi_e = zeros(nW,1); w_co = NaN(nW,1);
w_fi = NaN(nW,1); psl_fi = NaN(nW,1); swath = zeros(nW,1);
t_on = zeros(nW,1); t_fi = zeros(nW,1); C_c = cell(nW,1); y_cc = cell(nW,1);
for k = 1:nW
    W_k = W_scan(k); D_k = D_scan(k);
    n_win = 2*round(W_k/2/dy_snap) + 1;            % 求和窗点数（奇数）
    half  = (n_win-1)/2;
    n_stp = round(D_k/dy_snap);                    % 抽取步长（点数）

    t0 = tic;
    cfull = conv(s_az, hann_win(n_win));           % 机上：加窗滑动求和
    kk = (half+1):n_stp:(N_illum-half);            % 抽取后的保留索引
    C  = cfull(kk + half);                         % 下传数据：N_st 点，铺满整驻留
    t_on(k) = toc(t0);
    y_c = y_ill(kk); N_st(k) = numel(C); C_c{k} = C; y_cc{k} = y_c;
    phi_e(k) = pi*W_k^2/(2*R_0*lambda_c);          % 窗边缘双程相位残差 (rad)

    % 支路 A：再求和到 ~L_e -> 粗图
    L_rs = max(0, L_e - W_k);                      % 再求和长度 (m)
    n_rs = max(1, 2*round(L_rs/2/D_k) + 1);
    hr = (n_rs-1)/2; cs = [0; cumsum(C)];
    kr = (hr+1):(N_st(k)-hr);
    w_co(k) = psf_width(y_c(kr), cs(kr+hr+1) - cs(kr-hr));

    % 支路 B：全域匹配滤波 -> 细图（地面 ω-k，与所有基线同算法）
    tf = tic; [yf, pf] = omegak_az(C, y_c, R_0, k_c, 8); t_fi(k) = toc(tf);
    w_fi(k) = psf_width(y_g, interp1(yf, pf, y_g, 'linear', 0));
    % 旁瓣：抽取使 |y| > lambda*R/(4Δ) 折叠镜像（固有），故只在可用幅宽内统计
    swath(k) = min(lambda_c*R_0/(4*D_k), 30);      % 可用幅宽 = lambda*R/(4*Delta) (m)
    [~, psl_fi(k)] = psf_metrics((-swath(k):0.02:swath(k)).', ...
        bp_az(C, y_c, (-swath(k):0.02:swath(k)).', R_0, k_c));
end

%% 4. 基线：口径 A（等孔径）、口径 B（等数据）、方案 12 m
L_A = 2*lambda_c*R_0./W_scan;                      % A 等孔径长度 (m)
L_B = N_st*dy_snap;                                % B 等数据长度 (m)
w_A = NaN(nW,1); w_B = NaN(nW,1); P_A = cell(nW,1); P_B = cell(nW,1);
for k = 1:nW
    [w_A(k), P_A{k}] = subap_psf(L_A(k), ci, s_az, y_ill, R_0, k_c, dy_snap, y_g);
    [w_B(k), P_B{k}] = subap_psf(L_B(k), ci, s_az, y_ill, R_0, k_c, dy_snap, y_g);
end
[w_12, P_12] = subap_psf(L_sar, ci, s_az, y_ill, R_0, k_c, dy_snap, y_g);
% ω-k 自检：12 m 子孔径上 BP 与 ω-k 应给同一宽度
w_12_bp = subap_width_bp(L_sar, ci, s_az, y_ill, R_0, k_c, dy_snap, y_g);
assert(abs(w_12_bp - w_12)/w_12 < 0.05, 'BP 与 ω-k 应等价。');

%% 5. 三口径汇总
fprintf('\n=== 口径 A / B：公平基线 vs 两叉（地面统一 ω-k）===\n');
fprintf('%-6s %-7s %-7s %-9s %-9s %-9s %-9s %-9s %-9s\n', ...
    'W(m)','Δ(m)','下传','等孔径A','等数据B','两叉细图','粗图','PSLR','相位');
for k = 1:nW
    fprintf('%-6.2f %-7.3f %-7d %-9.4f %-9.4f %-9.4f %-9.3f %-9.1f pi/%-6.0f\n', ...
        W_scan(k), D_scan(k), N_st(k), w_A(k), w_B(k), w_fi(k), w_co(k), ...
        psl_fi(k), pi/phi_e(k));
end
fprintf('参考基线：中心 12 m 子孔径 + Hann + ω-k = %.4f m（BP 自检 %.4f m）\n', w_12, w_12_bp);

fprintf('\n=== 口径 C：覆盖整个驻留（%.2f m）所需下传量 ===\n', L_illum);
for k = 1:nW
    fprintf('  两叉 W=%.2f m：%5d 点（压 %4.1fx）| 普通方案需 %d 点（1x）；分辨率 %.4f m\n', ...
        W_scan(k), N_st(k), N_illum/N_st(k), N_illum, w_fi(k));
end

fprintf('\n=== 三轴指标符合性（方案）===\n');
ok_s = {'不满足','满足'};
% 跨航迹：576 个 MIMO 虚拟相位中心的阵列响应（Hann 加权）
d_rx = 0.060; x_rx = (0:23).'*d_rx;
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060  1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435  1.455  1.470  1.485  1.500].';
x_v  = (x_tx + x_rx.')/2; x_v = x_v(:);
w_x  = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));
x_o  = linspace(-22, 22, 133).';
v_x  = x_t/R_0;                                    % 目标跨航迹方向余弦
A_x  = zeros(numel(x_o),1);
for ix = 1:numel(x_o)
    A_x(ix) = (w_x.'*exp(1i*2*k_c*x_v*(x_o(ix)/R_0 - v_x)))/sum(w_x);
end
got   = [w_fi(1), psf_width(x_o, A_x), c_0/(2*B_r)];   % [方位(两叉W=0.5) 跨航迹 距离]
names = {'方位向 y', '跨航迹向 x', '距离向 z'};
for a = 1:3
    fprintf('  %-10s 指标 ≤ %-9.4f m，实际 %-9.4f m，余量 %6.2f 倍  [%s]\n', ...
        names{a}, rho_spec(a), got(a), rho_spec(a)/got(a), ok_s{1 + (got(a) <= rho_spec(a))});
end
fprintf('  注：距离向 150 MHz 恰好等于 1 m 上限（方案原文用 160 MHz 得 0.9375 m）。\n');

%% 6. 绘图与保存
figure('Name', '两叉 vs 等口径基线（ω-k）', 'Color', 'w', 'Position', [80 80 900 380]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
cmap = lines(nW);
nexttile; hold on;
for k = 1:nW
    [yf, pf] = omegak_az(C_c{k}, y_cc{k}, R_0, k_c, 8);
    plot(yf, 20*log10(abs(pf)./max(abs(pf)) + 1e-12), '-', 'Color', cmap(k,:), 'LineWidth', 1.2);
end
ylim([-50 2]); xlim([-2 2]); yline(-3, 'k:'); grid on;
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title('两叉细图 PSF'); legend(compose('W=%.2f m', W_scan), 'Location', 'southwest');
nexttile;
plot(w_fi, N_illum./N_st, 'o-', 'LineWidth', 1.6, 'MarkerFaceColor', [0.10 0.35 0.70]); hold on;
plot(w_12, 1, 'p', 'MarkerSize', 14, 'MarkerFaceColor', [0.85 0.25 0.15], 'MarkerEdgeColor', 'k');
yline(rho_spec(1), 'r--', '指标 1 m'); grid on; set(gca, 'YScale', 'log');
xlabel('方位分辨率 (m)'); ylabel('分辨率/数据量');
title('Pareto：细图 vs 压缩比');
legend('两叉', '12 m 基线', 'Location', 'northeast');

out_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'output', 'simulation_output_matlab_v5');
if ~isfolder(out_dir), mkdir(out_dir); end
exportgraphics(gcf, fullfile(out_dir, '第五版_三口径对比.png'));   % 视觉检查用
save(fullfile(out_dir, '第五版_两叉架构与三口径对比.mat'), ...
    'W_scan', 'D_scan', 'N_st', 'w_A', 'w_B', 'w_fi', 'w_co', 'psl_fi', 'w_12', ...
    'phi_e', 'swath', 'L_illum', 'N_illum', 'lambda_c', 'R_0', 'L_e');
fid = fopen(fullfile(out_dir, '第五版_三口径对比摘要.txt'), 'w');
fprintf(fid, '第 5 版（MVP）：两叉架构的三口径公平对比\n');
fprintf(fid, 'lambda = %.4f mm，R_0 = %.3f m，L_e = %.3f m，驻留 %.2f m / %d 快照，SNR %d dB\n', ...
    lambda_c*1e3, R_0, L_e, L_illum, N_illum, SNR_dB);
fprintf(fid, '参考基线：中心 12 m 子孔径 + Hann + ω-k = %.4f m\n', w_12);
fprintf(fid, '\n口径          W(m)   Δ(m)   下传   L_A(m)   L_B(m)  两叉细图  等孔径A  等数据B\n');
for k = 1:nW
    fprintf(fid, '  %-10s %-6.2f %-7.3f %-6d %-8.1f %-8.1f %-9.4f %-9.4f %-9.4f\n', ...
        sprintf('case %d', k), W_scan(k), D_scan(k), N_st(k), L_A(k), L_B(k), ...
        w_fi(k), w_A(k), w_B(k));
end
fprintf(fid, '\n口径 C：覆盖整个驻留所需下传量 = 两叉 %d 点 vs 普通 %d 点（%.1fx）\n', ...
    N_st(2), N_illum, N_illum/N_st(2));
fprintf(fid, '三轴：方位 %.4f m（≤%.4f）| 跨航迹 %.4f m（≤%.4f）| 距离 %.4f m（≤%.4f）\n', ...
    got(1), rho_spec(1), got(2), rho_spec(2), got(3), rho_spec(3));
fclose(fid);

% 导出 show-me 报告用数据（可追溯到本次实跑）
sd = fullfile(fileparts(mfilename('fullpath')), '..', 'output', 'show-me', 'data');
if ~isfolder(sd), mkdir(sd); end
db   = @(p) 20*log10(abs(p)./max(abs(p), [], 1) + 1e-12);   % 注意用 ./ 与按列 max
y_x  = (-3:0.004:3).';                            % 报告只需 ±2 m，抽稀到 4 mm 步长
i_x  = interp1(y_g, (1:numel(y_g))', y_x, 'nearest');
P_fi = zeros(numel(y_x), nW);
for k = 1:nW
    [yfk, pfk] = omegak_az(C_c{k}, y_cc{k}, R_0, k_c, 8);
    P_fi(:,k) = interp1(yfk, pfk, y_x, 'linear', 0);
end
writematrix([y_x, db(P_fi), db(P_12(i_x))], fullfile(sd, 'v5_psf.csv'));
writematrix([W_scan(:), D_scan(:), N_st, L_A(:), L_B(:), w_fi, w_A, w_B, w_co, psl_fi, swath, phi_e], ...
    fullfile(sd, 'v5_scan.csv'));
fid = fopen(fullfile(sd, 'v5_meta.json'), 'w');
fprintf(fid, ['{"w_12":%.6f,"N_illum":%d,"L_illum":%.4f,"L_e":%.6f,' ...
              '"lambda":%.8f,"R0":%.4f,"rho_spec":%.4f,"N_st1":%d,' ...
              '"L_sar":%.4f,"dy":%.8f,"N_s12":%d}\n'], ...
    w_12, N_illum, L_illum, L_e, lambda_c, R_0, rho_spec(1), N_st(1), ...
    L_sar, dy_snap, N_s);
fclose(fid);

fprintf('\n结果已保存到 %s\n', out_dir);

%% 局部函数
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标方位一维回波：双程 sinc^2 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以目标零多普勒为基准
end

function w = hann_win(n)
% HANN_WIN 对称 Hann 窗，n x 1。
w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
% BP_AZ 方位后向投影（精确匹配滤波），输出 y_g 上的剖面。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function [y, p] = omegak_az(s_c, y_c, R_0, k_c, os)
% OMEGAK_AZ 方位 ω-k（距离徙动算法的一维形式）：
%   回波谱相位 Φ(k) = -k*y_t - R_0*sqrt((2k_c)^2 - k^2)，
%   乘 exp(+1i*R_0*sqrt((2k_c)^2 - k^2)) 即聚焦，再 IFFT 回空域。
%   os 为输出插值倍数（频谱补零）。
N = numel(s_c); d = y_c(2) - y_c(1); kr0 = 2*k_c;
n = (-floor(N/2):ceil(N/2)-1).';                   % fftshift 后的频率序号（奇偶通用）
k = 2*pi*n/(N*d);                                  % 方位波数轴 (rad/m)
S = fftshift(fft(s_c(:))) .* exp(-1i*k*y_c(1));    % 数组起点不在 0 的线性相位修正
H = exp(1i*R_0*sqrt(max(kr0^2 - k.^2, 0)));        % 聚焦相位
Isp = ifftshift(S .* H);
Nf = os*N; h = ceil(N/2);                          % 频谱补零 -> 空域插值
Ip = [Isp(1:h); zeros(Nf-N,1); Isp(h+1:N)];
p = fftshift(ifft(Ip)) * (Nf/N);
y = ((-Nf/2):(Nf/2-1)).' * (d*N/Nf);
end

function [w3, P] = subap_psf(L, ci, s_az, y_ill, R_0, k_c, dy, y_g)
% SUBAP_PSF 中心 L 长普通子孔径（Hann）+ ω-k 的 -3 dB 宽度与剖面。
n = 2*floor(L/2/dy) + 1;
ii = (ci-floor(n/2)):(ci+floor(n/2));
[yo, po] = omegak_az(s_az(ii).*hann_win(numel(ii)), y_ill(ii), R_0, k_c, 8);
P = interp1(yo, po, y_g, 'linear', 0);
w3 = psf_width(y_g, P);
end

function w3 = subap_width_bp(L, ci, s_az, y_ill, R_0, k_c, dy, y_g)
% SUBAP_WIDTH_BP 同上，但用 BP（ω-k 自检用）。
n = 2*floor(L/2/dy) + 1;
ii = (ci-floor(n/2)):(ci+floor(n/2));
w3 = psf_width(y_g, bp_az(s_az(ii).*hann_win(numel(ii)), y_ill(ii), y_g, R_0, k_c));
end

function w3 = psf_width(y, p)
% PSF_WIDTH 剖面 p(y) 的 -3 dB 全宽（dB 域线性插值）。未闭合时返回 NaN。
a = abs(p(:))./max(abs(p(:))); Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
end

function [w3, pslr, islr] = psf_metrics(y, p)
% PSF_METRICS -3 dB 宽度、峰值旁瓣比与积分旁瓣比。
% 主瓣边界：从两侧 -3 dB 点再向外走到第一个局部极小（与抗混叠专项同口径）。
a = abs(p(:))./max(abs(p(:))); pslr = NaN; islr = NaN;
[~, i0] = max(a); dy = abs(y(2)-y(1));
il = find(20*log10(a(1:i0)) <= -3, 1, 'last');
ir = find(20*log10(a(i0:end)) <= -3, 1, 'first') + i0 - 1;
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
if all(ml), pslr = -300; islr = -300; return; end
pslr = 20*log10(max(a(~ml))/a(i0));
islr = 10*log10(sum(a(~ml).^2)/sum(a(ml).^2));
end
