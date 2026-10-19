%% 原型 #15c：真实杂波下的两叉链路 —— 「窗和旁瓣」与「抽取折叠镜像」分开量
%  wayfinder ticket #15 第 3 条（spec #20 决定 5 第 4 项：判据 = 稳健性）；上游 docs/adr/0001 ~ 0007 不重开。
%  问题：加分布式杂波后，窗口求和的旁瓣与混叠镜像是否仍可接受？
%  本票的做法 = 把两个来源**分开量**（ticket 正文的硬要求）：
%    ① 窗口求和的旁瓣 —— 窗内加权 w(n) 的带内形状决定的聚焦像 PSF；读数 = 幅宽内最高旁瓣；
%    ② 抽取折叠的镜像 —— 按 Δ 抽取后真位置 |y| > λR/(4Δ) 的散射体在幅宽内出现副本；读数 = 幅宽内假峰电平。
%  判据（「可接受」的定义，写死并给出出处）：① 与 ② 都 ≤ −20 dB —— 沿用 src/design_antialias_azimuth.m
%    的目标最高旁瓣线 SL_tgt = −20 dB；可用幅宽沿用其实测闭式 ±λR/(4Δ)。
%  口径（论文 §0.3：一条结论只引一档）：本票读的是**细支路聚焦像**，属 R3（残余双程相位 π/2，ticket #22
%    实测定界）；不引用 R1 / R2，不做计时（#17）与分配表判定（#23）。
%  信号链（一维方位 = AMCS 的 y 轴；沿用 src/proto_two_branch.m 的链与索引口径）：
%    回波 s(y) → 加窗滑动求和 ⊛w（窗长 W）→ 按 Δ 抽取存 C → 细支路 BP（整段驻留相干）→ 两个读数
%  杂波：分布式均匀随机复散射（复高斯 × 照射包络，按无窗全驻留参考像定标到像域杂波-目标比 10 dB）
%    + 一个幅宽外强离散离群点（等幅，专用于量 ②）；K 分布幅度（shape ν = 1）作次口径。
%  运行：D:/MATLAB/bin/matlab -sd "<worktree 根>" -batch "run('src/proto_t15c_clutter.m')"
%  实测输出以 UTF-8 日志 output/simulation_output_matlab_v4/t15c_运行日志.txt 为准（Windows 控制台是 GBK）。

clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
t_sc   = tic;                                                            % 脚本纯计算计时 (s)
s_dir  = fileparts(mfilename('fullpath'));                               % 脚本所在目录
o_dir  = fullfile(s_dir, '..', 'output', 'simulation_output_matlab_v4'); % 输出目录
fid_lg = fopen(fullfile(o_dir, 't15c_运行日志.txt'), 'w', 'n', 'UTF-8'); % UTF-8 日志文件句柄
assert(fid_lg > 0, '日志文件无法打开。');
rng(20261015, 'twister');                                                % 固定随机轮种子

%% 1. 参数、两个来源的口径与信号链关系图
c_0      = 299792458;                       % 真空光速 (m/s)
f_c      = 93.6e9;                          % 载波中心频率 (Hz)
H_p      = 5000;                            % 平台高度 (m)
v_a      = 41.6666667;                      % 平台沿方位向 y 的速度 (m/s)
f_prf    = 66e3;                            % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                              % TDMA 时隙数
f_snap   = f_prf/N_slot;                    % 方位快照率 (Hz) = 2750 Hz（临界采样）
lambda_c = c_0/f_c;                         % 中心波长 (m)
k_c      = 2*pi/lambda_c;                   % 中心波数 (rad/m)
dy_snap  = 0.015625;                        % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p - 3.0];          % 目标 [x 跨航迹, y 方位, z 距离] (m)
R_0      = sqrt(tgt(1)^2 + tgt(3)^2);       % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);         % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;         % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);           % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;    % 全驻留快照数（奇数）
y_ill    = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;    % 平台相对目标的方位位置 (m)
y_t      = 0;                               % 成像目标方位位置 (m)：取零多普勒点，聚焦不额外损失
y_out    = 20;                              % 幅宽外强离散离群点真位置 (m)，专用于量 ②
W_stat   = 3.71;                            % 静态门限（ADR-0001：D_ap² + D_vpc² ≤ Rλ ⇒ W ≤ 3.71 m）
SL_tgt   = -20;                             % 「可接受」线（dB）：沿用 design_antialias_azimuth.m 的目标最高旁瓣
CTR_dB   = 10;                              % 杂波定标：参考像上「目标峰 / 杂波 rms」= 10 dB（像域口径）
D_scan   = [0.125 0.25 0.5 1.0];            % 抽取步长扫描 (m)
ratio_scan = [2 4 6 8];                     % 窗长 / 抽取步长 W/Δ
types    = ["rect" "hann"];                 % 窗型（rect = 无锥削对照，hann = 项目设计点）
w3_lo    = [0.50 0.25];                     % 细图宽下界 / W（按窗型：rect / hann）
w3_hi    = [1.30 0.60];                     % 细图宽上界 / W（按窗型：rect / hann）
y_eval   = (-2:0.02:2).';                   % 跨 Δ 可比的评价窗 (m)（< 最小幅宽 4.0 m）
y_fine   = (-0.05:0.001:0.05).';            % 参考像主瓣细网格 (m)（无窗全驻留 ρ ≈ 0.015 m）
swath_of = @(D) lambda_c*R_0/(4*D);         % 单侧可用幅宽 (m)：|y| 超过则散射体镜像折叠回幅宽内
Sw_scan  = arrayfun(swath_of, D_scan);      % 各 Δ 的可用幅宽 (m)
nD       = numel(D_scan);                   % Δ 扫描点数
nR       = numel(ratio_scan);               % W/Δ 扫描点数
nT       = numel(types);                    % 窗型数
Wm_scan  = ratio_scan(:)*D_scan;            % 各格窗长 W = (W/Δ)·Δ 矩阵 (nR×nD, m)
W_all    = repmat(reshape(Wm_scan, 1, nR, nD), nT, 1, 1);    % 同上，补上窗型维 (nT×nR×nD, m)

assert(mod(N_illum,2) == 1, '驻留点数应为奇数。');
assert(abs(L_illum/dy_snap - (N_illum-1)) < 2, '驻留点数与照射长度不一致。');
assert(y_out > min(Sw_scan) && y_out < max(Sw_scan) && y_out < L_illum/2, ...
    '离群点应在照射区内，且落在 Δ 扫描的幅宽跨区（最宽幅宽内 = 控制组，最窄幅宽外 = 折叠组）。');
logf(fid_lg, '=== ticket #15c：真实杂波下的两叉链路（窗和旁瓣 vs 抽取折叠镜像，分开量）===\n');
logf(fid_lg, 'λ = %.4f mm，R_0 = %.1f m，原始间隔 %.4f mm，全驻留 %.2f m / %d 快照\n', ...
    lambda_c*1e3, R_0, dy_snap*1e3, L_illum, N_illum);
logf(fid_lg, '可用幅宽 ±λR/(4Δ)：');
for kD = 1:numel(D_scan)
    logf(fid_lg, '  Δ=%.3f m → ±%.2f m（压缩 %.0f×）', D_scan(kD), Sw_scan(kD), D_scan(kD)/dy_snap);
end
logf(fid_lg, '\n成像目标 y_t = %.1f m；幅宽外强离群点 y_out = %.1f m；「可接受」线 = ① 与 ② 都 ≤ %d dB\n', ...
    y_t, y_out, SL_tgt);
logf(fid_lg, '静态门限（ADR-0001）：D_ap² + D_vpc² ≤ Rλ ⇒ W ≤ %.2f m（表中 W > %.2f m 的格子属口径外，仍列出作对照）\n', ...
    W_stat, W_stat);

% 绘图：一维信号链关系图（两个读数各在哪一环）
h_fig1 = figure('Name', '15c 信号链与两个读数', 'Color', 'w', 'Position', [60 60 1080 300]);
hold on; axis off; xlim([0 10]); ylim([0 3.2]);
bx = {'回波 s(y)', sprintf('点目标 y_t = 0\n+ 分布式杂波\n+ 幅宽外离群点 y_{out}'), ...
      sprintf('加窗滑动求和 ⊛ w\n窗长 W，窗型 {rect, hann}'), ...
      sprintf('按 Δ 抽取 → 存 C\n采样率降到 1/Δ'), sprintf('细支路 BP\n（整段驻留相干）')};
for b = 1:4
    x0 = 0.35 + (b-1)*2.35;
    rectangle('Position', [x0, 1.35, 1.90, 1.10], 'Curvature', 0.12, ...
        'FaceColor', [0.95 0.96 0.98], 'EdgeColor', [0.40 0.40 0.45]);
    text(x0+0.95, 1.90, bx{b}, 'HorizontalAlignment', 'center', 'FontSize', 9.5);
    if b < 4
        annotation('arrow', [(x0+1.90)/10, (x0+2.35)/10], [0.56, 0.56]);
    end
end
plot(2.55, 0.72, 'o', 'MarkerSize', 7, 'MarkerFaceColor', [0.15 0.35 0.62], 'MarkerEdgeColor', 'none');
text(2.75, 0.72, '① 窗内加权 w(n) 的带内形状 → 窗和旁瓣（带内 PSF，窗型决定）', ...
    'FontSize', 10, 'Color', [0.15 0.35 0.62]);
plot(6.00, 0.72, 'o', 'MarkerSize', 7, 'MarkerFaceColor', [0.72 0.25 0.15], 'MarkerEdgeColor', 'none');
text(6.20, 0.72, '② 抽取 Δ 的折叠几何 → 混叠镜像（幅宽 ±λR/(4Δ) 决定）', ...
    'FontSize', 10, 'Color', [0.72 0.25 0.15]);
text(5.0, 2.90, '本票只调「窗长 W / 窗型 / 抽取步长 Δ」三个旋钮，其余环节不动', ...
    'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', [0.30 0.30 0.30]);
title('信号链：两个读数分开取 —— ① 在窗和（带内），② 在抽取（几何）');

%% 2. 回波合成：点目标 / 幅宽外强离群点 / 分布式杂波（+ K 分布次口径）
env_ill = sinc(D_az*sin(atan2(y_ill, R_0))/lambda_c).^2;        % 照射幅度包络（双程 sinc²，目标处 = 1）
s_tgt   = az_echo_1d(y_ill, y_t,   R_0, k_c, D_az, lambda_c);   % 点目标回波（幅度 1）
s_out   = az_echo_1d(y_ill, y_out, R_0, k_c, D_az, lambda_c);   % 幅宽外强离散离群点（等幅 = 比杂波强 ~40 dB）
u_gau   = (randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);     % 单位功率复高斯（均匀随机复散射）
s_cl0   = u_gau .* env_ill;                                     % 分布式杂波场（未定标）
z_k     = -log(rand(N_illum,1));                                % K 分布功率调制（shape ν = 1，单位均值）
u_k     = (randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2) .* sqrt(z_k);
s_ck0   = u_k .* env_ill;                                       % K 分布杂波场（未定标，次口径）

% 定标（口径写死）：以「无窗、全驻留、无抽取」参考像为基准，让杂波像 rms 比目标峰低 CTR_dB。
% 物理含义 = 该杂波场在**不折叠**的理想链上落到目标邻域（±2 m 窗）的能量水平；同一调制用于全部 (窗型, W/Δ, Δ)，
% 故各格之间的熵/对比度差异只反映处理（窗和 + 抽取），不反映输入变化。
P_ref_t = max(abs(bp_az(s_tgt, y_ill, y_fine, R_0, k_c)));      % 参考目标峰（无量纲）
rms_g   = rms(bp_az(s_cl0, y_ill, y_eval, R_0, k_c));           % 参考杂波像 rms（高斯）
rms_k   = rms(bp_az(s_ck0, y_ill, y_eval, R_0, k_c));           % 参考杂波像 rms（K 分布）
sg_g    = 10^(-CTR_dB/20)*P_ref_t/rms_g;                        % 高斯杂波定标幅度
sg_k    = 10^(-CTR_dB/20)*P_ref_t/rms_k;                        % K 杂波定标幅度
s_cl    = sg_g*s_cl0;                                           % 分布式杂波（已定标）
s_ck    = sg_k*s_ck0;                                           % K 分布杂波（已定标）
s_clu   = s_cl + s_out;                                         % 杂波场 = 分布式 + 强离散离群点（叠回波用）
assert(all(isfinite([s_tgt; s_out; s_cl; s_ck])), '各回波分量应有限。');
assert(abs(rms_k - rms_g) < 0.6*rms_g, 'K 分布与高斯杂波的单视功率应同量级（否则定标不可比）。');
logf(fid_lg, '\n[杂波定标] 分布式杂波幅度 %.3e（相对点目标幅度 1 的逐采样比 %.1f dB）；强离群点幅度 1（等幅目标）\n', ...
    sg_g, 20*log10(sg_g));
logf(fid_lg, '  参考像（无窗全驻留）目标峰 / 杂波像 rms = %.2f dB（= 口径定义值 %.1f dB，线性定标，逐格同值）；K 分布同法定标（幅度 %.3e）\n', ...
    20*log10(P_ref_t/rms(bp_az(s_cl, y_ill, y_eval, R_0, k_c))), CTR_dB, sg_k);

%% 3. 扫（窗型 × W/Δ × Δ）：① 幅宽内最高旁瓣 ② 折叠假峰 ③ 杂波熵/对比度/杂波底
sl_mat  = NaN(nT,nR,nD);    % ① 幅宽内最高旁瓣 (dB，相对目标峰，无杂波链)
msr_mat = NaN(nT,nR,nD);    % ② 幅宽内折叠假峰 (dB，相对目标峰，含离群点链)
pfo_mat = NaN(nT,nR,nD);    % ② 实测假峰位置 (m)
w3_mat  = NaN(nT,nR,nD);    % 细图 −3 dB 宽 (m)
ent_mat = NaN(nT,nR,nD);    % ③ 杂波像熵 (bit，±2 m 公共窗)
p2m_mat = NaN(nT,nR,nD);    % ③ 杂波像峰均比 (dB)
scr_mat = NaN(nT,nR,nD);    % ③ 目标-杂波底比 (dB)
ent0_mat = NaN(nT,nR,nD);   % ③ 无杂波参考（同链）熵 (bit)
p2m0_mat = NaN(nT,nR,nD);   % ③ 无杂波参考峰均比 (dB)
yfo_exp = NaN(1,nD);        % ② 折叠位置解析值 (m)
mfd_exp = NaN(1,nD);        % ② 折叠阶数（0 = 真位置在幅宽内 → 控制组）
for kD = 1:nD
    D_k    = D_scan(kD);
    n_stp  = round(D_k/dy_snap);                     % 抽取步长（采样点数）
    sw     = swath_of(D_k);                          % 单侧可用幅宽 (m)
    P_fd   = 2*sw;                                   % 折叠周期 (m) = λR/(2Δ)，即 2 倍幅宽
    mfd_exp(kD) = round(y_out/P_fd);                 % 折叠阶数 m
    yfo_exp(kD) = y_out - mfd_exp(kD)*P_fd;          % 解析折叠位置 (m)
    y_g    = (-sw:0.02:sw).';                        % 幅宽内测量网格 (m)
    logf(fid_lg, '\n[Δ = %.3f m] 幅宽 ±%.2f m，压缩 %.0f×，折叠周期 %.2f m，m = %d，解析折叠位置 %+.2f m', ...
        D_k, sw, D_k/dy_snap, P_fd, mfd_exp(kD), yfo_exp(kD));
    if mfd_exp(kD) == 0
        logf(fid_lg, '（= 控制组：离群点真位置就在幅宽内，② 不应出现折叠）\n');
    else
        logf(fid_lg, '（离群点真位置在幅宽外 → ② 是折叠项）\n');
    end
    logf(fid_lg, '  %-8s', '窗型');
    for kR = 1:nR
        logf(fid_lg, '%-17s', sprintf('W/Δ=%g (W=%.2fm)', ratio_scan(kR), ratio_scan(kR)*D_k));
    end
    logf(fid_lg, '\n');
    for kT = 1:nT
        logf(fid_lg, '  %-8s', types(kT));
        for kR = 1:nR
            W_k    = ratio_scan(kR)*D_k;                         % 窗长 (m)
            n_win  = max(3, 2*round(W_k/2/dy_snap)+1);           % 窗内采样点数（奇数）
            w_win  = make_window(types(kT), n_win);              % 求和窗（单位直流增益）
            [C_t, y_c] = store_chain(s_tgt, w_win, n_stp, y_ill);          % 无杂波链（量 ①、③ 参考）
            [C_s, ~]   = store_chain(s_tgt + s_out, w_win, n_stp, y_ill);  % 含离群点链（量 ②）
            [C_c, ~]   = store_chain(s_tgt + s_clu, w_win, n_stp, y_ill);  % 含杂波链（量 ③）
            p_t = bp_az(C_t, y_c, y_g, R_0, k_c);                % 幅宽内像（无杂波）
            p_s = bp_az(C_s, y_c, y_g, R_0, k_c);                % 幅宽内像（含离群点）
            [w3, sl, ml] = psf_metrics(y_g, p_t);                % ① 旁瓣 + 细图宽度 + 主瓣区间
            P_main  = max(abs(p_t));                             % 目标峰（同一链，故比值无量纲）
            % 病态格判别：细图主瓣盖住整个幅宽（rect + 大 W/Δ + 大 Δ 时出现，细图宽 ≈ W > 幅宽）
            msr_c = NaN; pfo_c = NaN;
            if ~isnan(w3) && ~(ml(1) == 1 && ml(2) == numel(y_g))
                ex_out = max(2*w3, 0.5);                         % 离群点自身主瓣的排除半宽 (m)
                m_msk  = true(size(y_g));                        % ② 的搜索掩膜
                m_msk(ml(1):ml(2)) = false;                       % 排除目标主瓣
                m_msk(abs(y_g - y_out) < ex_out) = false;        % 排除离群点真位置（幅宽内的情形）
                if any(m_msk)
                    p_s_msk = p_s(m_msk);
                    [P_fold, i_f] = max(abs(p_s_msk));           % ② 假峰（幅宽内）
                    y_msk = y_g(m_msk);
                    msr_c = 20*log10(P_fold/P_main);
                    pfo_c = y_msk(i_f);
                end
            end
            p_ce = bp_az(C_c, y_c, y_eval, R_0, k_c);            % ③ 杂波链在 ±2 m 公共窗的像
            p_te = bp_az(C_t, y_c, y_eval, R_0, k_c);            % ③ 无杂波参考（同链）
            [ent_c, p2m_c] = img_entropy_contrast(y_eval, p_ce);
            [ent_0, p2m_0] = img_entropy_contrast(y_eval, p_te);
            fl = abs(y_eval) > max(2*w3, 0.2);                   % 目标主瓣外的杂波底区
            scr = 20*log10(max(abs(p_ce))/rms(p_ce(fl)));        % ③ 目标-杂波底比 (dB)
            sl_mat(kT,kR,kD)  = sl;
            msr_mat(kT,kR,kD) = msr_c;
            pfo_mat(kT,kR,kD) = pfo_c;
            w3_mat(kT,kR,kD)  = w3;
            ent_mat(kT,kR,kD) = ent_c;   p2m_mat(kT,kR,kD) = p2m_c;
            scr_mat(kT,kR,kD) = scr;     ent0_mat(kT,kR,kD) = ent_0; p2m0_mat(kT,kR,kD) = p2m_0;
            if isnan(msr_c)
                logf(fid_lg, '%-17s', sprintf('%.1f / n.a.', sl));   % 病态格：幅宽装不下细图主瓣
            else
                logf(fid_lg, '%-17s', sprintf('%.1f / %+.1f', sl, msr_c));
            end
        end
        logf(fid_lg, '\n');
    end
    logf(fid_lg, '  （每格 = ① 窗和最高旁瓣 dB / ② 折叠假峰 dB；细图 −3 dB 宽与 ρ_细/W 下行给出）\n');
    logf(fid_lg, '  细图 −3 dB 宽 / W（设计律：hann ≈ 0.36，rect ≈ 1.0）：');
    for kT = 1:nT
        for kR = 1:nR
            logf(fid_lg, '%.2f ', w3_mat(kT,kR,kD)/W_all(kT,kR,kD));
        end
    end
    logf(fid_lg, '\n');
    n_bad = sum(isnan(msr_mat(:,:,kD)), 'all');
    if n_bad > 0
        W_bad = W_all(:,:,kD); W_bad = W_bad(isnan(msr_mat(:,:,kD)));
        logf(fid_lg, '  病态格 %d 个（W = %s m > 静态门限 %.2f m）：细图主瓣/旁瓣结构超出 ±%.2f m 幅宽，①② 都不可读（口径外，仅列出）\n', ...
            n_bad, strjoin(compose('%.1f', unique(W_bad)), '/'), W_stat, sw);
    end
    % 模块自验：病态格只应出现在「W 超静态门限（ADR-0001 口径外）」的格子
    W_here = W_all(:,:,kD);
    assert(all(W_here(isnan(msr_mat(:,:,kD))) > W_stat), ...
        '病态格（细图结构超出幅宽）只应出现在 W > 静态门限 3.71 m 的格子。');
    ok_w  = ~isnan(w3_mat(:,:,kD));
    w3_k  = w3_mat(:,:,kD); W_k = W_all(:,:,kD);
    lo_b  = w3_lo(:).*W_k; hi_b = w3_hi(:).*W_k;                % 按窗型的细图宽下界/上界 (nT×nR)
    assert(all(w3_k(ok_w) > lo_b(ok_w) & w3_k(ok_w) < hi_b(ok_w)), ...
        '细图 −3 dB 宽应与窗长同量级（ρ_细/W：hann ≈ 0.36、rect ≈ 1.0 的设计律）。');
end

%% 4. 两个来源的分界自验与可接受区
% 自验 1：控制组（m = 0，离群点在幅宽内）→ ② 应回到 ① 的量级（读数只量折叠，不含真目标）
kT0 = find(types == "hann"); kd0 = find(mfd_exp == 0);
dv_ctrl = max(abs(squeeze(msr_mat(kT0,:,kd0)) - squeeze(sl_mat(kT0,:,kd0))));
assert(dv_ctrl < 1.5, '控制组：② 应与 ① 同量级（无折叠项）。');
% 自验 2：折叠组（m ≥ 1）→ ② 应远高于 ①（② 由几何决定，不由窗和决定）
kf    = find(mfd_exp >= 1);
msr_f = msr_mat(:,:,kf); sl_f = sl_mat(:,:,kf);
ok_f  = isfinite(msr_f) & isfinite(sl_f);                 % 排除病态格（NaN）
assert(min(msr_f(ok_f) - sl_f(ok_f)) > 10, '折叠组：② 应比 ① 高 10 dB 以上（全强度副本）。');
assert(all(abs(msr_f(ok_f)) < 8), '折叠组：② 应是 −0 dB 量级（全强度副本），不是被窗压低的小旁瓣。');
assert(all(msr_f(ok_f) > SL_tgt), '折叠组：② 全部超过 −20 dB 可接受线（几何问题，窗型/窗长改不了）。');
% 自验 3：② 的窗型无关性（同一 Δ、同一 W/Δ，rect 与 hann 的 ② 之差）
dv_win = squeeze(msr_f(1,:,:)) - squeeze(msr_f(2,:,:));
dv_win = dv_win(isfinite(dv_win));
assert(max(abs(dv_win)) < 2.0, '② 几乎不随窗型变（折叠是全强度副本，不是滤波器衰减问题）。');
% 自验 4：假峰位置 = 解析折叠位置（先出证据表）
logf(fid_lg, '=== ② 假峰位置实测 vs 解析（m；掩膜内 argmax）\n');
logf(fid_lg, '%-8s %-8s %-11s %-13s %-13s %-13s %-13s\n', '窗型', 'Δ(m)', '解析 y_fold', ...
    sprintf('W/Δ=%g', ratio_scan(1)), sprintf('W/Δ=%g', ratio_scan(2)), ...
    sprintf('W/Δ=%g', ratio_scan(3)), sprintf('W/Δ=%g', ratio_scan(4)));
for kT = 1:nT
    for kD = 1:nD
        logf(fid_lg, '%-8s %-8.3f %-11.3f', types(kT), D_scan(kD), yfo_exp(kD));
        for kR = 1:nR
            logf(fid_lg, '%-13.3f', pfo_mat(kT,kR,kD));
        end
        logf(fid_lg, '\n');
    end
end
% 折叠副本集合：同一 Δ 下 y_out − k·λR/(2Δ) 可能有多条落进幅宽（Δ = 1.0 m 时 k = 2 与 3 各一条）
dpf_h = 0; dpf_r = 0;                                    % hann 行 / rect 行的最大位置偏差 (m)
for kD = 1:nD
    if mfd_exp(kD) == 0, continue; end                   % 控制组不判位置（无折叠副本）
    y_cp = y_out - (-6:6).'*2*Sw_scan(kD);               % 全部候选副本位置 (m)
    y_cp = y_cp(abs(y_cp) <= Sw_scan(kD) + 0.06);        % 只留落在幅宽内的
    for kR = 1:nR
        for kT = 1:nT
            if ~isfinite(pfo_mat(kT,kR,kD)) || isnan(w3_mat(kT,kR,kD)), continue; end
            d_k  = min(abs(pfo_mat(kT,kR,kD) - y_cp));   % 到最近副本的距离 (m)
            if kT == kT0
                dpf_h = max(dpf_h, d_k);                 % hann：PSF 形状良好 → 位置应精确
            else
                dpf_r = max(dpf_r, d_k/(0.5*w3_mat(kT,kR,kD)));   % rect：容限 = 半个细图宽
            end
        end
    end
end
assert(dpf_h < 0.06, 'hann 行的实测假峰位置应等于折叠副本位置 y_out − k·λR/(2Δ)（3 个网格步长内）。');
assert(dpf_r <= 1.0, 'rect 行的实测假峰位置应落在折叠副本的半个细图宽内（宽 PSF 的 argmax 漂移）。');
logf(fid_lg, '  实测假峰位置偏差：hann 行最大 %.3f m；rect 行最大 %.2f × 半个细图宽\n', dpf_h, dpf_r);
logf(fid_lg, '\n=== ① 窗和旁瓣（无杂波链，幅宽内最高旁瓣 dB，相对目标峰）===\n');
logf(fid_lg, '%-8s %-9s', '窗型', 'Δ(m)');
for kR = 1:nR
    logf(fid_lg, '%-9s', sprintf('W/Δ=%g', ratio_scan(kR)));
end
logf(fid_lg, '\n');
for kT = 1:nT
    for kD = 1:nD
        logf(fid_lg, '%-8s %-9.3f', types(kT), D_scan(kD));
        for kR = 1:nR
            logf(fid_lg, '%-9s', fmt_dB(sl_mat(kT,kR,kD)));
        end
        logf(fid_lg, '\n');
    end
end

logf(fid_lg, '\n=== ② 抽取折叠镜像（含幅宽外等幅离群点；掩膜 = 目标主瓣外 + 离群点真位置外）===\n');
logf(fid_lg, '%-8s %-9s %-9s', '窗型', 'Δ(m)', '幅宽(m)');
for kR = 1:nR
    logf(fid_lg, '%-9s', sprintf('W/Δ=%g', ratio_scan(kR)));
end
logf(fid_lg, '\n');
for kT = 1:nT
    for kD = 1:nD
        logf(fid_lg, '%-8s %-9.3f %-9.2f', types(kT), D_scan(kD), Sw_scan(kD));
        for kR = 1:nR
            logf(fid_lg, '%-9s', fmt_dB(msr_mat(kT,kR,kD)));
        end
        logf(fid_lg, '  ← 折叠阶 m = %d，解析位置 %+.2f m，实测位置 %+.2f m\n', ...
            mfd_exp(kD), yfo_exp(kD), pfo_mat(kT,1,kD));
    end
end

logf(fid_lg, '\n=== ③ 分布式杂波的熵 / 峰均比 / 目标-杂波底比（±2 m 公共评价窗）===\n');
logf(fid_lg, '%-8s %-8s %-7s %-11s %-11s %-11s %-11s %-13s\n', ...
    '窗型', 'Δ(m)', 'W/Δ', '熵(bit)', '无杂波熵', '峰均比(dB)', '无杂波P2M', '目标-杂波(dB)');
for kT = 1:nT
    for kD = 1:nD
        for kR = 1:nR
            logf(fid_lg, '%-8s %-8.3f %-7g %-11.3f %-11.3f %-11.1f %-11.1f %-13.1f\n', ...
                types(kT), D_scan(kD), ratio_scan(kR), ent_mat(kT,kR,kD), ent0_mat(kT,kR,kD), ...
                p2m_mat(kT,kR,kD), p2m0_mat(kT,kR,kD), scr_mat(kT,kR,kD));
        end
    end
end

% 可接受区：① 与 ② 同时 ≤ SL_tgt
pass_both = (sl_mat <= SL_tgt) & (msr_mat <= SL_tgt);     % 两来源都达标
pass_sl   = (sl_mat <= SL_tgt);                           % 只 ① 达标
logf(fid_lg, '\n=== 可接受区（① 与 ② 同时 ≤ %d dB）===\n', SL_tgt);
logf(fid_lg, '%-8s %-9s %-9s', '窗型', 'Δ(m)', '幅宽(m)');
for kR = 1:nR
    logf(fid_lg, '%-9s', sprintf('W/Δ=%g', ratio_scan(kR)));
end
logf(fid_lg, '\n');
for kT = 1:nT
    for kD = 1:nD
        logf(fid_lg, '%-8s %-9.3f %-9.2f', types(kT), D_scan(kD), Sw_scan(kD));
        for kR = 1:nR
            if ~isfinite(msr_mat(kT,kR,kD))
                s_cell = 'n.a.';                                 % 病态格（幅宽装不下细图主瓣）
            elseif pass_both(kT,kR,kD)
                s_cell = '✓✓';
            elseif pass_sl(kT,kR,kD)
                s_cell = '①✓②✗';
            else
                s_cell = '✗';
            end
            logf(fid_lg, '%-9s', s_cell);
        end
        logf(fid_lg, '\n');
    end
end
logf(fid_lg, '  ① 达标（旁瓣 ≤ −20 dB）的格子数：');
for kT = 1:nT
    logf(fid_lg, '%s %d/%d；', types(kT), sum(sum(pass_sl(kT,:,:))), nR*nD);
end
logf(fid_lg, '\n  ② 达标（假峰 ≤ −20 dB）的格子数：%d/%d（即只有控制组 Δ = %.3f m 那一列）\n', ...
    sum(sum(pass_both(:,:,kd0))), numel(pass_both), D_scan(kd0));

%% 5. 接口检查：② 的强度线性（离群点幅度）× #18 档位梯（窗内低阶相位）
% (a) ② 的强度线性：离群点幅度 ×10 ⇒ 假峰 +20 dB（同一链、同一掩膜，链路线性）
kDa = find(D_scan == 0.5); kRa = find(ratio_scan == 4); kTa = find(types == "hann");
n_stp_a = round(D_scan(kDa)/dy_snap);
n_win_a = max(3, 2*round(ratio_scan(kRa)*D_scan(kDa)/2/dy_snap)+1);
y_ga    = (-swath_of(D_scan(kDa)):0.02:swath_of(D_scan(kDa))).';
w_a     = make_window("hann", n_win_a);
[C_a1,  y_ca] = store_chain(s_tgt,            w_a, n_stp_a, y_ill);
[C_a10, ~   ] = store_chain(s_tgt + 10*s_out, w_a, n_stp_a, y_ill);
p_a1  = bp_az(C_a1,  y_ca, y_ga, R_0, k_c);
p_a10 = bp_az(C_a10, y_ca, y_ga, R_0, k_c);
[~, ~, ml_a] = psf_metrics(y_ga, p_a1);
msk_a = true(size(y_ga)); msk_a(ml_a(1):ml_a(2)) = false;
msk_a(abs(y_ga - y_out) < 0.5) = false;
msr_10 = 20*log10(max(abs(p_a10(msk_a)))/max(abs(p_a1)));
assert(abs(msr_10 - (msr_mat(kTa,kRa,kDa) + 20)) < 1.0, '② 应对离群点幅度线性（×10 ⇒ +20 dB）。');

% (b) #18 档位梯：窗内低阶相位（幅度 ≤ R1 的 π/8 = 0.393 rad，常数 + 线性）加进窗内加权
u_w   = (0:n_win_a-1).' - (n_win_a-1)/2;                 % 窗内位置（采样点）
u_w   = u_w/((n_win_a-1)/2);                             % 归一化 ∈ [−1, 1]
phi_l = 0.393*(0.5 + 0.5*u_w);                           % 窗内低阶相位 (rad)：常数 + 线性，≤ π/8
w_l   = w_a .* exp(1i*phi_l);                            % 档位梯式窗内相位（带内去相位误差）
[C_l,  y_cl ] = store_chain(s_tgt + s_out, w_l, n_stp_a, y_ill);
[C_l0, ~    ] = store_chain(s_tgt,         w_l, n_stp_a, y_ill);
p_l  = bp_az(C_l,  y_cl, y_ga, R_0, k_c);
p_l0 = bp_az(C_l0, y_cl, y_ga, R_0, k_c);
[~, sl_l, ~] = psf_metrics(y_ga, p_l0);
msr_l  = 20*log10(max(abs(p_l(msk_a)))/max(abs(p_l0)));
d_msr  = msr_l - msr_mat(kTa,kRa,kDa);                   % ② 的变化 (dB)
d_sl   = sl_l - sl_mat(kTa,kRa,kDa);                     % ① 的变化 (dB)
d_win_msr = max(abs(dv_win(:)));                         % 换窗型对 ② 的最大影响 (dB)
assert(abs(d_msr) < 0.5, '窗内低阶相位（档位梯口径）不应改变 ② 折叠假峰。');
assert(abs(d_msr) < d_win_msr + 0.5, '档位梯式窗内相位对 ② 的影响不应大于换窗型的影响（两个旋钮都不是 ② 的旋钮）。');
logf(fid_lg, '\n=== 接口检查 ===\n');
logf(fid_lg, '(a) ② 的强度线性：离群点幅度 ×10 ⇒ 假峰 %.1f dB（基准 %+.1f dB，期望 +20 dB；偏差 %+.2f dB）\n', ...
    msr_10, msr_mat(kTa,kRa,kDa), msr_10 - (msr_mat(kTa,kRa,kDa) + 20));
logf(fid_lg, '(b) #18 档位梯口径（窗内 ≤ π/8 的常数 + 线性相位）：② 变化 %+.2f dB，① 变化 %+.2f dB；\n', d_msr, d_sl);
logf(fid_lg, '    对照：换窗型（rect ↔ hann）对 ② 的最大影响 %.2f dB ⇒ 档位梯与窗型都不是 ② 的旋钮。\n', d_win_msr);

% (c) ① 的口径对照：本票为解析无噪；加 30 dB/样点噪声（design_antialias_azimuth.m 的口径）后，
%     窗和的真实旁瓣被噪声底接管 —— 用于解释该脚本 hann 读数（−42 ~ −46 dB）与本票（本脚本无噪读数）之差。
SNR_dB  = 30;
sig_n   = 10^(-SNR_dB/20);
kDn     = find(D_scan == 0.25); kRn = find(ratio_scan == 2);
n_stp_n = round(D_scan(kDn)/dy_snap);
y_gn    = (-swath_of(D_scan(kDn)):0.02:swath_of(D_scan(kDn))).';
sl_noisy = NaN(1,nT);
for kT = 1:nT
    w_n = make_window(types(kT), max(3, 2*round(ratio_scan(kRn)*D_scan(kDn)/2/dy_snap)+1));
    s_n = s_tgt + sig_n*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);   % 每样点 SNR = 30 dB
    [C_n, y_cn] = store_chain(s_n, w_n, n_stp_n, y_ill);
    [~, sl_noisy(kT), ~] = psf_metrics(y_gn, bp_az(C_n, y_cn, y_gn, R_0, k_c));
end
assert(sl_noisy(kT0) > sl_mat(kT0,kRn,kDn) + 20, ...
    '加 30 dB/样点噪声后 hann 的 ① 应被噪声底抬高 20 dB 以上（其真实旁瓣远低于噪声底）。');
logf(fid_lg, '(c) ① 的噪声口径对照（Δ = %.3f m，W/Δ = %g）：无噪本票 rect %.1f dB / hann %.1f dB；\n', ...
    D_scan(kDn), ratio_scan(kRn), sl_mat(1,kRn,kDn), sl_mat(2,kRn,kDn));
logf(fid_lg, '    加 %d dB/样点噪声后 rect %.1f dB / hann %.1f dB ⇒ 设计脚本 hann 的 −42 ~ −46 dB 是噪声底读数，不是窗和真实旁瓣。\n', ...
    SNR_dB, sl_noisy(1), sl_noisy(2));

%% 6. K 分布杂波（次口径：重尾幅度）
kDk = find(D_scan == 0.5); kTk = find(types == "hann");
logf(fid_lg, '\n=== 次口径：K 分布幅度杂波（shape ν = 1，重尾；与复高斯同法定标到同一像域水平）===\n');
logf(fid_lg, '%-8s %-7s %-13s %-13s %-13s %-13s %-13s %-13s\n', 'Δ(m)', 'W/Δ', '熵(bit,高斯)', '熵(bit,K)', ...
    'P2M(高斯)', 'P2M(K)', '目标-杂波(高斯)', '目标-杂波(K)');
for kR = [1 2 4]
    W_k   = ratio_scan(kR)*D_scan(kDk);
    n_win = max(3, 2*round(W_k/2/dy_snap)+1);
    w_win = make_window("hann", n_win);
    [C_k, y_ck] = store_chain(s_tgt + s_ck + s_out, w_win, round(D_scan(kDk)/dy_snap), y_ill);
    p_k = bp_az(C_k, y_ck, y_eval, R_0, k_c);
    [e_k, m_k] = img_entropy_contrast(y_eval, p_k);
    fl_k = abs(y_eval) > 0.5;
    logf(fid_lg, '%-8.3f %-7g %-13.3f %-13.3f %-13.1f %-13.1f %-13.1f %-13.1f\n', D_scan(kDk), ratio_scan(kR), ...
        ent_mat(kTk,kR,kDk), e_k, p2m_mat(kTk,kR,kDk), m_k, scr_mat(kTk,kR,kDk), ...
        20*log10(max(abs(p_k))/rms(p_k(fl_k))));
end

%% 7. 绘图
h_fig2 = figure('Name', '两个来源：窗和旁瓣 vs 抽取折叠镜像', 'Color', 'w', 'Position', [80 80 1020 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
for kT = 1:nT
    plot(repmat(ratio_scan(:),1,nD), squeeze(sl_mat(kT,:,:)), 'o-', 'LineWidth', 1.4); hold on;
end
yline(SL_tgt, 'r--', sprintf('可接受线 %d dB', SL_tgt), 'LineWidth', 1.2); grid on;
set(gca, 'XTick', ratio_scan); xlabel('窗长 / 抽取步长  W/Δ'); ylabel('幅宽内最高旁瓣 (dB)');
title('① 窗和旁瓣：只由窗型决定'); legend(compose('%s', types), 'Location', 'southwest');
nexttile;
hold on;
for kT = 1:nT
    plot(D_scan, squeeze(msr_mat(kT,kRa,:)), 's-', 'LineWidth', 1.5, 'MarkerSize', 7);
end
yline(SL_tgt, 'r--', sprintf('可接受线 %d dB', SL_tgt), 'LineWidth', 1.2);
yline(0, 'k:', '全强度副本 0 dB', 'LineWidth', 1.0); grid on; ylim([-40 5]);
set(gca, 'XTick', D_scan); xlabel('抽取步长 Δ (m)：幅宽 ±λR/(4Δ) 缩小 →'); ylabel('幅宽内折叠假峰 (dB)');
legend(cellstr(compose('%s（W/Δ=4）', types)), 'Location', 'southeast');

h_fig3 = figure('Name', '可接受区：① × ②', 'Color', 'w', 'Position', [80 80 980 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for kT = 1:nT
    nexttile;
    code = double(squeeze(pass_both(kT,:,:))) + double(squeeze(pass_sl(kT,:,:)));
    imagesc(code, [0 2]); colormap(gca, [0.85 0.45 0.35; 0.95 0.85 0.45; 0.45 0.75 0.50]);
    set(gca, 'XTick', 1:nD, 'XTickLabel', compose('%.3f', D_scan), 'YTick', 1:nR, 'YTickLabel', compose('%g', ratio_scan));
    xlabel('抽取步长 Δ (m)'); ylabel('W/Δ');
    for ir = 1:nR
        for id = 1:nD
            text(id, ir, sprintf('%.0f/%.0f', sl_mat(kT,ir,id), msr_mat(kT,ir,id)), ...
                'HorizontalAlignment', 'center', 'FontSize', 8.5);
        end
    end
    title(sprintf('%s：①/② (dB)；绿 = 两者 ≤ %d dB', types(kT), SL_tgt));
end
cb = colorbar; cb.Ticks = [0 1 2]; cb.TickLabels = {'两来源都不达标', '只 ① 达标', '两来源都达标'};

h_fig4 = figure('Name', '分布式杂波：熵与对比度', 'Color', 'w', 'Position', [80 80 1020 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
for kT = 1:nT
    plot(repmat(ratio_scan(:),1,nD), squeeze(ent_mat(kT,:,:)), 'o-', 'LineWidth', 1.4); hold on;
end
grid on; set(gca, 'XTick', ratio_scan); xlabel('窗长 / 抽取步长  W/Δ'); ylabel('杂波像熵 (bit)');
title('③ 杂波像熵（±2 m 公共窗；越低压得越好）'); legend(compose('%s', types), 'Location', 'northwest');
nexttile;
for kT = 1:nT
    plot(repmat(ratio_scan(:),1,nD), squeeze(scr_mat(kT,:,:)), 'o-', 'LineWidth', 1.4); hold on;
end
grid on; set(gca, 'XTick', ratio_scan); xlabel('窗长 / 抽取步长  W/Δ'); ylabel('目标-杂波底比 (dB)');
title('③ 目标-杂波底比（±2 m 公共窗；越高越好）'); legend(compose('%s', types), 'Location', 'southeast');

h_fig5 = figure('Name', '两个来源的剖面证据', 'Color', 'w', 'Position', [80 80 1020 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
kDp = find(D_scan == 0.5); kRp = find(ratio_scan == 4);
n_stp_p = round(D_scan(kDp)/dy_snap); W_p = ratio_scan(kRp)*D_scan(kDp);
y_gp = (-swath_of(D_scan(kDp)):0.02:swath_of(D_scan(kDp))).';
nexttile;
for kT = 1:nT
    w_p = make_window(types(kT), max(3, 2*round(W_p/2/dy_snap)+1));
    [C_p, y_cp] = store_chain(s_tgt + s_out, w_p, n_stp_p, y_ill);
    p_p = bp_az(C_p, y_cp, y_gp, R_0, k_c);
    plot(y_gp, 20*log10(abs(p_p)/max(abs(p_p)) + 1e-12), 'LineWidth', 1.3); hold on;
end
xline(yfo_exp(kDp), 'k--', sprintf('解析折叠位置 %+.2f m', yfo_exp(kDp))); grid on; ylim([-45 3]);
xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('Δ = %.2f m（幅宽 ±%.1f m），W = %.2f m：幅宽内出现全强度副本', D_scan(kDp), Sw_scan(kDp), W_p));
legend(cellstr(types), 'Location', 'southwest');
nexttile;
for kT = 1:nT
    w_p = make_window(types(kT), max(3, 2*round(W_p/2/dy_snap)+1));
    [C_p, y_cp] = store_chain(s_tgt + s_clu, w_p, n_stp_p, y_ill);
    p_p = bp_az(C_p, y_cp, y_eval, R_0, k_c);
    plot(y_eval, 20*log10(abs(p_p)/max(abs(p_p)) + 1e-12), 'LineWidth', 1.3); hold on;
end
grid on; ylim([-45 3]); xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
title(sprintf('Δ = %.2f m, W = %.2f m：分布式杂波的底（目标在 0 m）', D_scan(kDp), W_p));
legend(compose('%s', types), 'Location', 'southwest');

%% 8. 保存与结论
save(fullfile(o_dir, 't15c_真实杂波结果.mat'), 'D_scan', 'ratio_scan', 'types', 'Sw_scan', 'yfo_exp', 'mfd_exp', ...
    'sl_mat', 'msr_mat', 'pfo_mat', 'w3_mat', 'ent_mat', 'p2m_mat', 'scr_mat', 'ent0_mat', 'p2m0_mat', ...
    'P_ref_t', 'sg_g', 'sg_k', 'msr_10', 'd_msr', 'd_sl', 'd_win_msr', 'dv_ctrl', 'CTR_dB', 'SL_tgt');
logf(fid_lg, '\n=== 结论（两个来源分开）===\n');
logf(fid_lg, '① 窗和旁瓣（达标线 ≤ -20 dB）：rect = %.1f ~ %.1f dB、hann = %.1f ~ %.1f dB ⇒ 两窗型全达标\n', ...
    min(sl_mat(1,:,:),[],'all'), max(sl_mat(1,:,:),[],'all'), min(sl_mat(2,:,:),[],'all'), max(sl_mat(2,:,:),[],'all'));
logf(fid_lg, '   注：① 全达标 ≠ 可接受；可接受要求 ① 与 ② 同时 ≤ -20 dB，联合达标仅控制组（Δ = %.3f m）。\n', D_scan(kd0));
logf(fid_lg, '   ⇒ 「窗和本身的旁瓣」只由**窗型**决定（带内 PSF 形状），与 Δ、W/Δ、杂波无关。\n');
logf(fid_lg, '② 抽取折叠镜像：幅宽外等幅离群点在幅宽内出现**全强度副本**（实测 %+.1f ~ %+.1f dB；\n', ...
    min(msr_mat(:,:,kf),[],'all'), max(msr_mat(:,:,kf),[],'all'));
logf(fid_lg, '   窗型差最大 %.2f dB、档位梯式窗内相位差 %+.2f dB）⇒ 它是**几何**问题（幅宽 ±λR/(4Δ) 装不装得下场景），\n', ...
    d_win_msr, d_msr);
logf(fid_lg, '   不是滤波器问题：窗型、窗长、窗内相位校正都改不了它。\n');
logf(fid_lg, '   控制组（Δ = %.3f m，离群点在幅宽内）实测 ② = ①（差 ≤ %.2f dB）⇒ 读数只量折叠项，不混真目标。\n', ...
    D_scan(kd0), dv_ctrl);
logf(fid_lg, '③ 分布式杂波（±2 m 公共窗）：hann + W/Δ ≥ 4 的目标-杂波底比 %.1f ~ %.1f dB；\n', ...
    min(scr_mat(2,2:4,:),[],'all'), max(scr_mat(2,2:4,:),[],'all'));
logf(fid_lg, '   hann + W/Δ = 2：%.1f ~ %.1f dB；rect（全格）：%.1f ~ %.1f dB。\n', ...
    min(scr_mat(2,1,:),[],'all'), max(scr_mat(2,1,:),[],'all'), ...
    min(scr_mat(1,:,:),[],'all'), max(scr_mat(1,:,:),[],'all'));
logf(fid_lg, '   ⇒ 窗和抗混叠（W/Δ ≥ 4 的带外抑制）对**分布式**杂波的折叠分量有效（带外功率被 |W|² 压低），对**离散强点**无效。\n');
logf(fid_lg, '判定：**有条件下成立** —— 条件是把场景方位幅宽装进 ±λR/(4Δ)（几何条件 Δ ≤ λR/(4·|y|_max)）：\n');
logf(fid_lg, '   ±4 / ±8 / ±16 / ±20 m 场景分别要求 Δ ≤ %.3f / %.3f / %.3f / %.3f m（压缩 ≤ %.1f× / %.1f× / %.1f× / %.1f×）。\n', ...
    lambda_c*R_0/16, lambda_c*R_0/32, lambda_c*R_0/64, lambda_c*R_0/80, ...
    (lambda_c*R_0/16)/dy_snap, (lambda_c*R_0/32)/dy_snap, (lambda_c*R_0/64)/dy_snap, (lambda_c*R_0/80)/dy_snap);
logf(fid_lg, '#18 档位梯接口：档位梯修的是**窗内**位姿相位（带内保相位）；本票实测把 ≤ π/8 的窗内低阶相位加进窗内加权后，\n');
logf(fid_lg, '  ② 变化 %+.2f dB、① 变化 %+.2f dB ⇒ **档位梯管不了抽取折叠**（折叠不是相位保不保，是幅宽够不够）。\n', d_msr, d_sl);
logf(fid_lg, '口径：全部读数属细支路聚焦像 = R3（π/2，ticket #22）；未引用 R1 / R2，未做计时（#17）或分配表判定（#23）。\n');
logf(fid_lg, '用时 %.1f s（含启动）；图 = t15c_*.png；数据 = t15c_真实杂波结果.mat（不入库）\n', toc(t_sc));

fig_names = {'t15c_信号链关系图.png', 't15c_两个来源.png', 't15c_可接受区.png', 't15c_杂波熵对比.png', 't15c_剖面证据.png'};
fig_h     = [h_fig1 h_fig2 h_fig3 h_fig4 h_fig5];                        % 图句柄（与命名表同序）
for kF = 1:numel(fig_names)
    exportgraphics(fig_h(kF), fullfile(o_dir, fig_names{kF}));
end
fclose(fid_lg);

%% 局部函数
function s = az_echo_1d(y, y_0, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标方位一维回波：双程 sinc² 包络 + 球面波相位（目标处归一为 1）。
% 沿用 src/design_antialias_azimuth.m 的实现，仅把目标方位位置 y_0 显式化（本票要放幅宽外离群点）。
th  = atan2(y - y_0, R_0);                                  % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                       % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt((y - y_0).^2 + R_0^2) - R_0));
end

function w = make_window(name, n)
% MAKE_WINDOW 求和窗（列向量，n×1）；窗型口径沿用 src/design_antialias_azimuth.m。
switch name
    case "rect", w = ones(n,1);
    case "hann", w = hann(n);
    otherwise,   error('未知窗型：%s', name);
end
end

function [C, y_c] = store_chain(s, w_win, n_stp, y_ill)
% STORE_CHAIN 机上一步：加窗滑动求和 → 按 Δ 抽取 → 存下的复数数据 C（y_c 为其方位位置）。
% 索引口径与 src/proto_two_branch.m 一致：窗口中心对齐 y_ill(kk)。
w_n   = w_win(:)/sum(w_win);                                % 单位直流增益
n_win = numel(w_n); half = (n_win-1)/2;
cfull = conv(s(:), w_n);                                    % 加窗滑动求和（全速率）
kk    = (half+1):n_stp:(numel(s)-half);                     % 窗口中心索引（按 Δ 抽取）
C     = cfull(kk + half);                                   % 存下的数据
y_c   = y_ill(kk);                                          % 存点的方位位置 (m)
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
% BP_AZ 方位后向投影（精确匹配滤波）：整段驻留相干，输出 y_g 上的剖面。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function [w3, sl, ml] = psf_metrics(y, p)
% PSF_METRICS 剖面 p(y) 的 −3 dB 宽度、最高旁瓣电平与主瓣索引区间。
% 口径沿用 src/design_antialias_azimuth.m：主瓣从两侧 −3 dB 点向外走到第一个局部极小。
a = abs(p(:)); a = a/max(a); Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a); dy = abs(y(2)-y(1));
il = find(Adb(1:i0) <= -3, 1, 'last');
ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0
    w3 = NaN; sl = NaN; ml = [1 numel(a)]; return;
end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
jl = il; while jl > 1 && a(jl-1) <= a(jl), jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr), jr = jr + 1; end
if jl >= i0 || jr <= i0
    nm = max(1, round(0.6*w3/dy)); jl = max(1, i0-nm); jr = min(numel(a), i0+nm);
end
ml = [jl jr];
if jl == 1 && jr == numel(a)
    sl = -300;
else
    m = true(size(a)); m(jl:jr) = false; sl = max(Adb(m));
end
end

function [E_b, P2M_dB] = img_entropy_contrast(y, p)
% IMG_ENTROPY_CONTRAST 像 |p(y)|² 的归一化熵 (bit) 与峰均比 (dB)。评价窗固定（±2 m / 0.02 m）故跨 Δ 可比。
I2 = abs(p(:)).^2;
pn = I2/sum(I2);
E_b = -sum(pn .* log2(pn + 1e-300));
P2M_dB = 10*log10(max(I2)/mean(I2));
end

function s = fmt_dB(x)
% FMT_DB 表格格子：不可读印 n.a.，否则一位小数。
% n.a. 含两种情形：① 病态格（细图结构超出幅宽）；② 幅宽内量不到旁瓣（psf_metrics 的 −300 哨兵）。
if isnan(x) || x <= -299
    s = 'n.a.';
else
    s = sprintf('%.1f', x);
end
end

function logf(fid, fmt, varargin)
% LOGF 同时写控制台与 UTF-8 日志（Windows 控制台是 GBK，报告以日志文件为准）。
fprintf(fmt, varargin{:});
fprintf(fid, fmt, varargin{:});
end
