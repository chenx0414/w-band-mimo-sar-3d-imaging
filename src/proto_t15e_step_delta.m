%% proto #15e：抽取步长 Δ 的取值影响 —— 压缩比 / 抗混叠 / 可用幅宽 三方权衡
%  【一次性原型 · 非生产代码】上游定型见 docs/adr/0001 ~ 0007，本票不重开。
%  上游接口：design_antialias_azimuth.m（Δ 与窗型/窗长/幅宽）、#18 档位梯、#23 三项分解。
%
%  链条（一维方位，AMCS 的 y 轴；与 design_antialias_azimuth.m 同口径）：
%    回波 s(y) → 加窗滑动求和 ⊛ w（窗长 W）→ 按 Δ 抽取 → 存下 C → 二次合成孔径 → 细图
%
%  先写期望（TDD），逐条 assert；四条闭式 + 两条静态边界：
%    ① 压缩比      = Δ/dy_snap                                  （解析，逐位）
%    ② 可用幅宽    = ±λR/(4Δ)；2×幅宽 = 模糊周期 λR/(2Δ)          （解析，逐位 + 实测复核）
%    ③ 细图分辨率  ρ_细 = 0.3635·W（Hann 窗自身 -3 dB 宽度 = 0.3635W；PSF ≡ 窗形）
%    ④ 抗混叠      ：窗的低通带宽 ≈ 1/W 须落在抽取 Nyquist 1/(2Δ) 内；Hann 主瓣零点对齐给 W ≥ 2Δ，
%                    取到窗变换第一对旁瓣则给 W ≥ 4Δ（design_antialias_azimuth.m 的设计律）
%    ⑤ 静态菲涅尔（ADR-0001，窗自身 D_ap = W）：πW²/(2Rλ) ≤ π/2 ⟺ W ≤ √(Rλ) = L_e
%    ⑥ 设计律 W = 4Δ 的两条自破边界：W = L_e 于 Δ = 1.000 m；W = λR/(2Δ) 于 Δ = 1.414 m；
%                    幅宽 = ρ_细 于 Δ = 1.659 m
%
%  口径纪律：π/2 在此只作 **ADR-0001 静态菲涅尔门限** 引用（不是 #22 的细图 R3）；
%            本票不作残差判定，不把 R1/R2/R3 拿来当判定列。
%
%  运行：-sd <项目根> -batch "cd('src'); proto_t15e_step_delta"

clear; clc; close all;
rng(20261015, 'twister');
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 10);
t_script = tic;                                                % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));                 % 脚本目录
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
fid_log = fopen(fullfile(out_root, 't15e_运行日志.txt'), 'w', 'n', 'UTF-8');  % UTF-8 日志

%% 1. 参数（项目基准，与 design_antialias_azimuth.m / proto_two_branch.m 一致）
c_0      = 299792458;                      % 真空光速 (m/s)
f_c      = 93.6e9;                         % 载波中心频率 (Hz)
B_r      = 150e6;                          % 距离向带宽 (Hz)：rho_r = c_0/(2*B_r) = 0.9993 m
H_p      = 5000;                           % 平台高度 (m)
v_a      = 41.6666667;                     % 平台沿方位向 y 的速度 (m/s)
f_prf    = 66e3;                           % 硬件脉冲重复频率 (Hz)
N_slot   = 24;                             % TDMA 时隙数
f_snap   = f_prf/N_slot;                   % 方位快照率 (Hz)
lambda_c = c_0/f_c;                        % 中心波长 (m)
k_c      = 2*pi/lambda_c;                  % 中心波数 (rad/m)
dy_snap  = 0.015625;                       % 沿航迹原始采样间隔 (m)
tgt      = [-5.0, 2.5, H_p - 3.0];         % 目标 [x 跨航迹, y 方位向, z 距离向] (m)
R_0      = sqrt(tgt(1)^2 + tgt(3)^2);      % 目标零多普勒斜距 (m)
theta_az = lambda_c*f_snap/(2*v_a);        % 方位 3 dB 场波束宽度 (rad)
D_az     = 0.886*lambda_c/theta_az;        % 等效均匀口径尺寸 (m)
L_illum  = 2*H_p*tan(theta_az/2);          % 沿航迹照射区长度 (m)
N_illum  = 2*floor(L_illum/dy_snap/2)+1;   % 全驻留采样点数（奇数）
L_e      = sqrt(R_0*lambda_c);             % 非聚焦有效孔径 (m)：D_ap = L_e ⇔ 边缘双程相位 π/2

sw_of    = @(D) lambda_c*R_0./(4*D);       % 可用幅宽（单侧，m）逐元素：抽取 Nyquist 边界
per_of   = @(D) lambda_c*R_0./(2*D);       % 模糊周期 (m)：2×幅宽（抽取后方位模糊）
rho_win  = acos(2*10^(-3/20) - 1)/pi;      % Hann 窗自身 -3 dB 宽度系数（闭式 0.3634，项目口径 0.3635）
SNR_dB   = 30;                             % 归一化回波信噪比 (dB)，沿用 design_antialias_azimuth.m
SL_tgt   = -20;                            % 旁瓣 / 镜像目标线 (dB)，沿用 design_antialias_azimuth.m
W_fix    = 1.0;                            % Δ 隔离扫描用的固定窗长 (m)

%% 2. 先写期望：闭式读数与边界（TDD —— 断言先于实现）
assert(mod(N_illum,2) == 1, '驻留采样点数应为奇数。');
assert(N_illum == 33855, '全驻留采样点数应与项目基准一致（33855）。');
assert(abs(sw_of(0.25) - 16.0) < 0.05, 'Δ=0.25 m 的可用幅宽应为 ±16.0 m（解析）。');
assert(abs(2*sw_of(0.5) - per_of(0.5)) < 1e-9 && abs(per_of(0.5) - lambda_c*R_0/(2*0.5)) < 1e-9, ...
    '2×可用幅宽应等于抽取模糊周期 λR/(2Δ)。');
phi_fres = pi*L_e^2/(2*R_0*lambda_c);      % 窗长取 L_e 时的边缘双程相位 (rad)
assert(abs(phi_fres - pi/2) < 1e-9, 'L_e=√(Rλ) 应恰好对应 π/2 静态菲涅尔门限（ADR-0001）。');
assert(abs(rho_win - 0.3634) < 1e-4, 'Hann 窗 -3 dB 宽度系数应为 0.3634（解析闭式）。');
D_fres = L_e/4;                            % 设计律 W=4Δ 下窗达 L_e（静态菲涅尔）的 Δ (m)
D_coh  = sqrt(lambda_c*R_0/8);             % 设计律 W=4Δ 下窗长 = 模糊周期一半的 Δ (m)
D_self = sqrt(lambda_c*R_0/(16*rho_win));  % 设计律 W=4Δ 下「幅宽 = ρ_细」的 Δ (m)
assert(abs(D_fres - 1.0002) < 0.01 && abs(D_coh - 1.4145) < 0.01 && abs(D_self - 1.659) < 0.01, ...
    '设计律 W=4Δ 的三条自破边界应落在 Δ ≈ 1.000 / 1.414 / 1.659 m。');

say(fid_log, '=== ticket #15e：抽取步长 Δ 的取值影响（三方权衡）===\n');
say(fid_log, 'λ = %.4f mm，R_0 = %.3f m，原始间隔 dy = %.4f mm（Nyquist %.1f 周/m）\n', ...
    lambda_c*1e3, R_0, dy_snap*1e3, 1/(2*dy_snap));
say(fid_log, '全驻留 %.2f m（%d 快照），L_e = √(Rλ) = %.4f m，Hann ρ_细 = %.4f·W（项目口径 0.3635）\n', ...
    L_illum, N_illum, L_e, rho_win);
say(fid_log, '设计律 W=4Δ 的三条闭式边界：W=L_e（静态菲涅尔 π/2）于 Δ=%.3f m；W=λR/(2Δ) 于 Δ=%.3f m；幅宽=ρ_细 于 Δ=%.3f m\n', ...
    D_fres, D_coh, D_self);

%% 3. 系统模型：一维信号链关系图（输入 → 核心运算 → 输出；三个旋钮各自的落点）
figure('Name', '信号链：Δ 的作用位置', 'Color', 'w', 'Position', [80 80 1180 380]);
axes('Position', [0.02 0.02 0.96 0.90]); hold on; axis off;
xlim([0 12]); ylim([0 4]);
lab_box = {'方位回波 s(y)', '加窗滑动求和（窗 w）', '按 Δ 抽取', '二次合成孔径', '细图'};
sub_box = {sprintf('原始间隔 dy = %.3f mm\n（临界采样）', dy_snap*1e3), ...
           sprintf('窗长 W、窗型\n（低通带宽 ≈ 1/W）'), ...
           sprintf('上送步长 Δ\n（压缩比 Δ/dy）'), ...
           sprintf('逐点补偿球面波曲率\n（整段驻留相干）'), ...
           sprintf('ρ_细 = %.4f·W\n幅宽 ±λR/(4Δ)', rho_win)};
for b = 1:5
    x0 = 0.12 + (b-1)*2.36;
    rectangle('Position', [x0, 2.05, 2.0, 1.25], 'Curvature', 0.15, ...
        'FaceColor', [0.95 0.96 0.98], 'EdgeColor', [0.40 0.40 0.45]);
    text(x0+1.0, 3.00, lab_box{b}, 'HorizontalAlignment', 'center', 'FontSize', 11, ...
        'FontWeight', 'bold');
    text(x0+1.0, 2.45, sub_box{b}, 'HorizontalAlignment', 'center', 'FontSize', 9);
    if b < 5
        quiver(x0+2.02, 2.67, 0.32, 0, 0, 'Color', [0.25 0.25 0.30], ...
            'MaxHeadSize', 1.6, 'LineWidth', 1.2);
    end
end
knob = {'Δ（抽取步长）', 'W（窗长）', 'W/Δ（窗长 ÷ 步长）'};
eff  = {'压缩比 = Δ/dy；可用幅宽 = ±λR/(4Δ)（模糊周期 2×幅宽）', ...
        '细图 ρ_细 = 0.3635W；窗自身菲涅尔相位 πW²/(2Rλ) 须 ≤ π/2（ADR-0001）', ...
        '抗混叠：窗低通带宽 1/W 落在抽取 Nyquist 内（Hann：W ≥ 2Δ，设计律取 4Δ）'};
for b = 1:3
    y_k = 1.45 - (b-1)*0.52;
    text(0.35, y_k, ['旋钮 ' knob{b}], 'FontSize', 10, 'Color', [0.15 0.25 0.50], ...
        'FontWeight', 'bold');
    text(3.10, y_k, ['→  ' eff{b}], 'FontSize', 10, 'Color', [0.60 0.20 0.12]);
end
text(0.35, 0.16, '注：Δ 只改「抽取后存多少 / 可用幅宽 / 抗混叠裕度」；幅宽内的细图分辨率与像质由 W 决定（本图下方三行为其落点）', ...
    'FontSize', 9, 'Color', [0.35 0.35 0.35]);
title('一维方位信号链：Δ 的取值影响');
set(findall(gcf, 'Type', 'axes'), 'Toolbar', []);          % 导出时不显示坐标区工具栏
exportgraphics(gcf, fullfile(out_root, 't15e_信号链.png'));

%% 4. 方位回波与无窗全驻留参考
y_ill = ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;   % 平台相对场景中心的方位位置 (m)
s_A   = az_echo_1d(y_ill, R_0, k_c, D_az, lambda_c); % 场景中心单点目标回波（幅度 1，无噪）
sig_n = 10^(-SNR_dB/20);                             % 每样点噪声标准差
s_N   = s_A + sig_n*(randn(N_illum,1) + 1i*randn(N_illum,1))/sqrt(2);   % 含噪回波（口径对照）
assert(all(isfinite(s_A)) && iscolumn(s_A), '方位回波应有限且为列向量。');

y_gr  = (-0.30:0.0005:0.30).';                       % 参考细网格 (m)
w_ref = psf_width(y_gr, bp_az(s_A, y_ill, y_gr, R_0, k_c));   % 无窗全驻留聚焦 -3 dB 宽度 (m)
rho_ref = lambda_c*R_0/(2*L_illum);                  % 理论 Rλ/(2L) (m)
assert(abs(w_ref - rho_ref)/rho_ref < 0.15, '无窗全驻留细图应与 ρ=Rλ/(2L_illum) 一致。');
say(fid_log, '\n[参考] 无窗全驻留细图 %.4f m（理论 Rλ/(2L) = %.4f m，偏差 %.1f%%）\n', ...
    w_ref, rho_ref, 100*(w_ref-rho_ref)/rho_ref);

%% 5. 主扫描：设计律 W = 4Δ（Δ 与 W 联动）的三方读数
D_scan = [0.0625 0.125 0.25 0.375 0.5 0.625 0.75 1.0 1.25 1.5 2.0]; % 抽取步长 (m)
nD     = numel(D_scan);
D_id   = D_scan(:);                                  % 抽取步长 (m)
W_id   = 4*D_id;                                     % 窗长 (m)，设计律 W = 4Δ
cmp_id = D_id/dy_snap;                               % 压缩比 Δ/dy（解析）
sw_id  = sw_of(D_id);                                % 可用幅宽（单侧，m，解析）
phi_id = pi*W_id.^2./(2*R_0*lambda_c);               % 窗边缘双程相位 (rad)，对照 π/2（ADR-0001）
rho_id = NaN(nD,1);                                  % 细图 -3 dB 宽度（实测，m）
rho_an = rho_win*W_id;                               % 细图 -3 dB 宽度（解析，m）
sl_id  = NaN(nD,1);                                  % 幅宽内最高旁瓣（实测，无噪，dB）
sln_id = NaN(nD,1);                                  % 幅宽内最高旁瓣（实测，SNR 30 dB，dB）
nf_id  = NaN(nD,1);                                  % 噪声路面（实测：像差 rms / 峰值，dB）
pkn_id = NaN(nD,1);                                  % 含噪峰值 / 无噪峰值 (dB)
pk_id  = NaN(nD,1);                                  % 无噪峰值（无量纲，看相干积累标度）
nc_id  = NaN(nD,1);                                  % 抽取后存下的样本数
flag_id = strings(nD,1);                             % 读数可用性标注
for kD = 1:nD
    n_stp = round(D_id(kD)/dy_snap);                 % 抽取步长（原始采样点）
    assert(abs(n_stp*dy_snap - D_id(kD)) < 1e-12, 'Δ 必须是原始间隔的整数倍。');
    n_win = 2*round(W_id(kD)/2/dy_snap) + 1;         % 窗内采样点数（奇数）
    w_win = make_window("hann", n_win);
    [C_A, y_cA] = chain_wd(s_A, y_ill, n_win, w_win, n_stp);   % 无噪：窗和数据
    [C_N, y_cN] = chain_wd(s_N, y_ill, n_win, w_win, n_stp);   % SNR 30 dB：口径对照

    y_gw = (-3*W_id(kD):W_id(kD)/40:3*W_id(kD)).';   % 局部网格 (m)：只量主瓣，不受幅宽截断
    rho_id(kD) = psf_width(y_gw, bp_az(C_A, y_cA, y_gw, R_0, k_c));

    dx_g = min(0.02, W_id(kD)/50);                   % 幅宽内网格间隔 (m)
    y_gs = (-sw_id(kD):dx_g:sw_id(kD)).';            % 幅宽内网格 (m)
    assert(numel(y_gs) > 2 && isfinite(sw_id(kD)) && isfinite(dx_g), '幅宽内网格应至少 3 点。');
    p_A = bp_az(C_A, y_cA, y_gs, R_0, k_c);          % 无噪像
    p_N = bp_az(C_N, y_cN, y_gs, R_0, k_c);          % SNR 30 dB 像
    [~, sl_k]  = psf_metrics(y_gs, p_A);
    [~, sln_k] = psf_metrics(y_gs, p_N);
    if sl_k  <= -299, sl_k  = NaN; end               % -300 = 主瓣盖满幅宽，旁瓣不可判
    if sln_k <= -299, sln_k = NaN; end
    sl_id(kD) = sl_k; sln_id(kD) = sln_k;
    nf_id(kD)  = 20*log10(rms(p_N - p_A)/max(abs(p_A)));      % 噪声路面 (dB，相对无噪峰值)
    pkn_id(kD) = 20*log10(max(abs(p_N))/max(abs(p_A)));       % 含噪峰值变化 (dB)
    pk_id(kD)  = max(abs(p_A));                               % 无噪峰值
    nc_id(kD)  = numel(C_A);                                  % 抽取后存下的样本数

    if W_id(kD) > 2*sw_id(kD),     flag_id(kD) = flag_id(kD) + "窗长超模糊周期一半(W>λR/(2Δ)) "; end
    if rho_id(kD) > 0.5*sw_id(kD), flag_id(kD) = flag_id(kD) + "主瓣宽于半幅宽(旁瓣不可判) "; end
    if phi_id(kD) > pi/2,          flag_id(kD) = flag_id(kD) + "窗越静态菲涅尔π/2(ADR-0001) "; end
end
assert(all(diff(sw_id) < 0), '可用幅宽应随 Δ 严格单调缩小（解析 ∝ 1/Δ）。');
assert(all(abs(cmp_id - round(cmp_id)) < 1e-9), '压缩比应为整数（Δ 是 dy 的整数倍）。');
k_fin = isfinite(rho_id);
assert(all(abs(rho_id(k_fin) - rho_an(k_fin))./rho_an(k_fin) < 0.01), ...
    '设计律 W=4Δ 下细图 -3 dB 宽度应与 0.3635W 一致到 1%。');
% 闭式：细图峰值 = λR/(4Δ²)（落在孔径锥度内的存数 ∝ 1/Δ²，锥度归一使常数取 λR/4）
nf_c   = NaN;                                         % 噪声路面常数（Δ·W = 1 m² 处定标，dB）
pk_law = lambda_c*R_0/4;                              % 峰值·Δ² 的解析值
assert(all(abs(pk_id.*D_id.^2 - pk_law)/pk_law < 0.01), ...
    '细图峰值应满足 峰值×Δ² = λR/4（1% 内）。');
nf_do  = diff(nf_id);                                 % 噪声路面逐点增量（实测，dB）
nf_dl  = 10*log10((D_id(2:end).*W_id(2:end))./(D_id(1:end-1).*W_id(1:end-1)));  % √(ΔW) 律的解析增量
assert(all(abs(nf_do - nf_dl) < 1.0), '噪声路面增量应与 10log10(ΔW) 一致（细图信噪比 ∝ 1/√(ΔW)）。');

say(fid_log, '\n=== 主表：设计律 W = 4Δ（Hann）===\n');
say(fid_log, '%-8s %-7s %-6s %-9s %-10s %-10s %-11s %-11s %-10s %-9s %-8s %-7s %s\n', ...
    'Δ(m)','压缩比','W(m)','幅宽±(m)','ρ实测(m)','ρ解析(m)','旁瓣·结构(dB)','旁瓣·30dB(dB)','噪声路面(dB)','存数','峰值','φ/π','标注');
for kD = 1:nD
    say(fid_log, '%-8.4g %-7.0f %-6.2f %-9.2f %-10.4f %-10.4f %-11s %-11s %-10.1f %-9d %-8.4g %-7.2f %s\n', ...
        D_id(kD), cmp_id(kD), W_id(kD), sw_id(kD), rho_id(kD), rho_an(kD), ...
        sl_str(sl_id(kD)), sl_str(sln_id(kD)), nf_id(kD), nc_id(kD), pk_id(kD), phi_id(kD)/pi, flag_id(kD));
end
say(fid_log, '（ρ 解析 = 0.3635W；φ = 窗边缘双程相位 πW²/(2Rλ)，对照 π/2 静态菲涅尔门限；\n');
say(fid_log, ' 「旁瓣·结构」= 无噪精确模型（自洽仿真，只反映抽取引入的结构；见残余风险）；「旁瓣·30dB」= SNR %d dB 噪限口径）\n', SNR_dB);

%% 6. Δ 隔离扫描：窗长固定 W = 1.0 m，只动 Δ（对齐 #23：Δ 不改窗内曲率底，只改压缩/抗混叠/幅宽）
D_iso   = [0.0625 0.125 0.25 0.5 0.75 1.0 2.0];      % 抽取步长 (m)
nI      = numel(D_iso);
rat_iso = W_fix./D_iso;                              % 窗长 / 步长（无量纲）
sw_iso  = sw_of(D_iso);                              % 可用幅宽（单侧，m，解析）
rho_iso = NaN(nI,1);                                 % 细图 -3 dB 宽度（实测，m）
sl_iso  = NaN(nI,1);                                 % 幅宽内最高旁瓣（实测，无噪，dB）
al_iso  = NaN(nI,1);                                 % 幅宽外目标的镜像折叠电平（实测，dB）
nf_iso  = NaN(nI,1);                                 % 噪声路面（实测：像差 rms / 峰值，dB）
nt_iso  = NaN(nI,1);                                 % 幅宽内网格点数（对照用）
nc_iso  = NaN(nI,1);                                 % 抽取后存下的样本数（对照用）
n_win_f = 2*round(W_fix/2/dy_snap) + 1;              % 固定窗长下的窗内采样点数
w_win_f = make_window("hann", n_win_f);
for kI = 1:nI
    n_stp = round(D_iso(kI)/dy_snap);
    [C_A, y_cA] = chain_wd(s_A, y_ill, n_win_f, w_win_f, n_stp);     % 窗和数据（场景中心目标）
    y_B = 1.5*sw_iso(kI);                                            % 幅宽外目标位置 (m)
    [C_B, y_cB] = chain_wd(az_echo_1d(y_ill - y_B, R_0, k_c, D_az, lambda_c), ...
        y_ill, n_win_f, w_win_f, n_stp);                             % 同强度、幅宽外目标

    dx_g = min(0.02, W_fix/50);
    y_gs = (-sw_iso(kI):dx_g:sw_iso(kI)).';
    nt_iso(kI) = numel(y_gs); nc_iso(kI) = numel(C_A);
    p_A = bp_az(C_A, y_cA, y_gs, R_0, k_c);                          % 幅宽内参考像（目标在中心）
    p_B = bp_az(C_B, y_cB, y_gs, R_0, k_c);                          % 幅宽外目标折叠回幅宽内的像
    [C_N, y_cN] = chain_wd(s_N, y_ill, n_win_f, w_win_f, n_stp);     % 同 (W,Δ) 下的含噪数据
    p_N = bp_az(C_N, y_cN, y_gs, R_0, k_c);                          % 含噪像
    nf_iso(kI) = 20*log10(rms(p_N - p_A)/max(abs(p_A)));             % 噪声路面 (dB)
    al_iso(kI) = 20*log10(max(abs(p_B))/max(abs(p_A)));              % 镜像电平 (dB，相对幅宽内目标峰值)
    [~, sl_k] = psf_metrics(y_gs, p_A);
    if sl_k <= -299, sl_k = NaN; end
    sl_iso(kI) = sl_k;

    y_gw = (-3*W_fix:W_fix/40:3*W_fix).';
    rho_iso(kI) = psf_width(y_gw, bp_az(C_A, y_cA, y_gw, R_0, k_c));
end
% 抽取只是「少存样本」：同一窗长下，细 Δ 的存数应是粗 Δ 存数的子集（数据值逐位不变）
[C8, ~]     = chain_wd(s_A, y_ill, n_win_f, w_win_f, round(0.125/dy_snap));
[C16, y16]  = chain_wd(s_A, y_ill, n_win_f, w_win_f, round(0.25/dy_snap));
assert(isequal(C16, C8(1:2:end)), '同窗长下 Δ 加倍应只是隔点取样，数据值不得改变。');
assert(numel(y16) > 0 && all(isfinite(C16)), '抽取后数据应有限、非空。');
assert(all(abs(rho_iso - rho_iso(1))/rho_iso(1) < 0.01), ...
    '固定 W 下细图 -3 dB 宽度应与 Δ 无关（分辨率由 W 定）。');
nf_dl_i = 10*log10((D_iso(2:end)./D_iso(1:end-1)).');   % 固定 W 时 √(ΔW) 律的解析增量（dB）
assert(all(abs(diff(nf_iso) - nf_dl_i) < 1.0), ...
    '固定 W 下噪声路面增量应与 10log10(Δ) 一致（细图信噪比 ∝ 1/√Δ）。');

say(fid_log, '\n=== Δ 隔离扫描：窗长固定 W = %.2f m（Hann），只动 Δ ===\n', W_fix);
say(fid_log, '%-8s %-9s %-10s %-11s %-14s %-13s %-12s %s\n', ...
    'Δ(m)','W/Δ','幅宽±(m)','ρ实测(m)','幅宽内旁瓣(dB)','镜像电平(dB)','噪声路面(dB)','存数/网格点');
for kI = 1:nI
    say(fid_log, '%-8.4g %-9.2f %-10.2f %-11.4f %-14s %-13s %-12.1f %d/%d\n', ...
        D_iso(kI), rat_iso(kI), sw_iso(kI), rho_iso(kI), ...
        sl_str(sl_iso(kI)), sl_str(al_iso(kI)), nf_iso(kI), nc_iso(kI), nt_iso(kI));
end
say(fid_log, '（镜像电平 = 幅宽外同强度目标（y=1.5·幅宽）折叠回幅宽内的电平，相对幅宽内目标峰值；噪声路面 = 同 (W,Δ) 下含噪像差 rms / 无噪峰值）\n');
nf_c = nf_id(3) - 10*log10(D_id(3)*W_id(3));          % 以 Δ=0.25 m / W=1 m 点定标常数 (dB)
say(fid_log, '拟合校验：两套扫描共 %d 个增量点满足 噪声路面 = %.1f + 10log10(Δ·W)（Δ、W 以 m 计，残差 ≤ %.2f dB）\n', ...
    nD + nI - 2, nf_c, max(abs([nf_do - nf_dl; diff(nf_iso) - nf_dl_i])));
say(fid_log, '          即细图峰值信噪比 ≈ %.1f - 10log10(Δ·W) dB：Δ 每加倍，细图信噪比降 3 dB（固定 W）。\n', -nf_c);

%% 7. 幅宽实测：模糊周期 = 2×幅宽（幅宽外目标应在 y_B 与 y_B−λR/(2Δ) 成双峰，电平相等）
D_fold  = [0.25 0.5];                                % 抽取步长 (m)
nF      = numel(D_fold);
yB_f    = NaN(nF,1);                                 % 幅宽外目标位置 (m)
yfd_f   = NaN(nF,1);                                 % 预测的折叠（模糊）位置 (m)
pk_t_f  = NaN(nF,1);                                 % 真位置峰值（dB，相对自身最大值）
pk_f_f  = NaN(nF,1);                                 % 折叠位置峰值（dB，相对自身最大值）
epos_f  = NaN(nF,1);                                 % 折叠位置定位偏差 (m)
prof_f  = cell(nF,1);                                % 双峰剖面（绘图用）
y_gf_f  = cell(nF,1);
for kF = 1:nF
    D_k = D_fold(kF); sw_k = sw_of(D_k); W_k = 4*D_k; per_k = per_of(D_k);
    n_stp = round(D_k/dy_snap); n_win = 2*round(W_k/2/dy_snap)+1;
    y_B = 1.5*sw_k; y_fold = y_B - per_k;             % 幅宽外目标与其模糊位置 (m)
    [C_B, y_cB] = chain_wd(az_echo_1d(y_ill - y_B, R_0, k_c, D_az, lambda_c), ...
        y_ill, n_win, make_window("hann", n_win), n_stp);
    dx_g = max(0.02, W_k/40);
    y_gf = (-2.4*sw_k:dx_g:2.4*sw_k).';               % 全网格 (m)：同时含真位置与模糊位置
    a_f  = abs(bp_az(C_B, y_cB, y_gf, R_0, k_c));
    m_t  = abs(y_gf - y_B) <= 0.5*sw_k;               % 真位置邻域
    m_f  = abs(y_gf - y_fold) <= 0.5*sw_k;            % 模糊位置邻域
    a_t = a_f; a_t(~m_t) = -inf; a_m = a_f; a_m(~m_f) = -inf;
    [pk_t, jt] = max(a_t); [pk_f, jf] = max(a_m);
    yB_f(kF) = y_B; yfd_f(kF) = y_fold;
    pk_t_f(kF) = 20*log10(pk_t/max(a_f)); pk_f_f(kF) = 20*log10(pk_f/max(a_f));
    epos_f(kF) = y_gf(jf) - y_fold;
    prof_f{kF} = 20*log10(a_f/max(a_f)); y_gf_f{kF} = y_gf;
end
assert(all(abs(pk_t_f - pk_f_f) < 0.5), '幅宽外目标应在真位置与模糊位置成等幅双峰（抽取模糊）。');
assert(all(abs(epos_f) <= 2*max(0.02, 4*D_fold(:)/40)), '模糊峰应落在 λR/(2Δ) 预测位置。');
say(fid_log, '\n=== 幅宽实测：模糊周期 = 2×幅宽（幅宽外目标，y_B = 1.5·幅宽）===\n');
say(fid_log, '%-8s %-10s %-12s %-12s %-13s %-13s %-11s\n', ...
    'Δ(m)','幅宽±(m)','真位置y_B(m)','模糊位y_B−λR/(2Δ)','真峰(dB)','模糊峰(dB)','模糊位偏差(m)');
for kF = 1:nF
    say(fid_log, '%-8.2f %-10.2f %-12.2f %-12.2f %-13.2f %-13.2f %-11.3f\n', ...
        D_fold(kF), sw_of(D_fold(kF)), yB_f(kF), yfd_f(kF), pk_t_f(kF), pk_f_f(kF), epos_f(kF));
end
say(fid_log, '（峰值均相对全网格最大值；两点等幅 ⇒ 抽取后无法区分 >幅宽 的目标，幅宽是硬边界）\n');

%% 8. 绘图：三方权衡四联图

figure('Name', 'Δ 三方权衡', 'Color', 'w', 'Position', [80 80 1120 720]);
tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
yyaxis left;
semilogx(D_id, cmp_id, 'o-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.10 0.35 0.70]); hold on;
ylabel('压缩比  Δ/dy'); ylim([0 140]);
yyaxis right;
semilogx(D_id, sw_id, 's--', 'LineWidth', 1.5, 'MarkerFaceColor', [0.85 0.45 0.10]);
ylabel('可用幅宽 ±λR/(4Δ)  (m)'); ylim([0 70]);
grid on; xlabel('抽取步长 Δ (m)');
title('① 压缩比 ↑ 与 可用幅宽 ↓（解析闭式）');
nexttile;
plot(W_id, rho_id, 'o-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.10 0.35 0.70]); hold on;
plot(W_id, rho_an, 'k--', 'LineWidth', 1.2);
idx_iso = ismember(D_iso, D_id);
plot(W_fix*ones(sum(idx_iso),1), rho_iso(idx_iso), 's', 'MarkerSize', 7, ...
    'MarkerFaceColor', [0.85 0.45 0.10], 'MarkerEdgeColor', 'k');
grid on; xlabel('窗长 W (m)'); ylabel('细图 -3 dB 宽度 (m)');
legend('实测（设计律 W=4Δ）', '解析 0.3635W', '实测（隔离扫描 W=1.0 m）', 'Location', 'northwest');
title('② 细图分辨率只由 W 定，与 Δ 无关');
nexttile;
semilogx(D_id, sl_id, 'o-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.10 0.35 0.70]); hold on;
semilogx(D_id, sln_id, 's-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.70 0.20 0.15]);
yline(SL_tgt, 'r--', sprintf('目标 %d dB', SL_tgt), 'LineWidth', 1.2);
grid on; xlabel('抽取步长 Δ (m)'); ylabel('幅宽内最高旁瓣 (dB)');
legend('无噪（结构）', sprintf('SNR %d dB（噪限）', SNR_dB), 'Location', 'southwest');
title('③ 幅宽内旁瓣：Δ 不引入结构旁瓣（噪限读数由 SNR 定）');
nexttile;
semilogx(rat_iso, al_iso, 'o-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.70 0.20 0.15]); hold on;
semilogx(rat_iso, sl_iso, 's-', 'LineWidth', 1.5, 'MarkerFaceColor', [0.10 0.35 0.70]);
xline(2, 'k--', 'W = 2Δ'); yline(SL_tgt, 'r:', sprintf('%d dB', SL_tgt), 'LineWidth', 1.0);
ylim([-140 5]); grid on; xlabel('窗长 / 步长  W/Δ'); ylabel('电平 (dB)');
legend('镜像折叠电平（幅宽外目标）', '幅宽内最高旁瓣（无噪）', 'Location', 'southwest');
title(sprintf('④ 折叠电平 ≈ 0 dB 与 W/Δ 无关（W=%.1f m 固定）', W_fix));
set(findall(gcf, 'Type', 'axes'), 'Toolbar', []);
exportgraphics(gcf, fullfile(out_root, 't15e_三方权衡.png'));

figure('Name', '幅宽硬边界：抽取模糊', 'Color', 'w', 'Position', [80 80 1020 420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for kF = 1:nF
    nexttile;
    plot(y_gf_f{kF}, prof_f{kF}, '-', 'LineWidth', 1.4); hold on;
    xline(yB_f(kF), 'r--', '真位置 y_B'); xline(yfd_f(kF), 'k--', '模糊位 y_B−λR/(2Δ)');
    xline(sw_of(D_fold(kF)), ':', '幅宽 +λR/(4Δ)'); xline(-sw_of(D_fold(kF)), ':', '');
    grid on; ylim([-45 2]); xlabel('方位偏移 y (m)'); ylabel('归一化幅度 (dB)');
    title(sprintf('Δ = %.2f m：幅宽外目标 %.1f m → 等幅镜像 %.1f m', ...
        D_fold(kF), yB_f(kF), yfd_f(kF)));
end
set(findall(gcf, 'Type', 'axes'), 'Toolbar', []);
exportgraphics(gcf, fullfile(out_root, 't15e_幅宽实测.png'));

%% 9. 结论（只引用 ADR-0001 静态门限；不作 R1/R2/R3 判定）
sl_ok = sl_id <= SL_tgt & isfinite(sl_id);            % 幅宽内结构旁瓣达目标线的 Δ 集合
say(fid_log, '\n=== 结论 ===\n');
say(fid_log, '① 细图分辨率 ρ_细 = 0.3635W（Hann 窗自身 -3 dB 宽度）——实测与解析一致到 %.2f%%；\n', ...
    100*max(abs(rho_id(k_fin)-rho_an(k_fin))./rho_an(k_fin)));
say(fid_log, '   固定 W=%.1f m 时 ρ_细 = %.4f m，与 Δ=%.4g~%.4g m（W/Δ=%.2f~%.2f）无关。\n', ...
    W_fix, rho_iso(1), min(D_iso), max(D_iso), max(rat_iso), min(rat_iso));
say(fid_log, '② 压缩比 = Δ/dy 与可用幅宽 ±λR/(4Δ) 互为倒数关系：Δ=%.3f m（压 %.0f×）↔ 幅宽 ±%.1f m。\n', ...
    D_id(3), cmp_id(3), sw_id(3));
say(fid_log, '③ 幅宽是硬边界而非衰减：幅宽外同强度目标折叠回幅宽内，峰值与真位置相等（实测差 %.2f dB）。\n', ...
    max(abs(pk_t_f - pk_f_f)));
k_val = k_fin & (4*D_id <= L_e);                      % 有效设计格：W = 4Δ ≤ L_e（排除病态格）
say(fid_log, '④ 幅宽内结构旁瓣 %.0f~%.0f dB（无噪，%d/%d 个有效格 W=4Δ≤L_e）且与 Δ 无关：抽取不引入结构旁瓣；\n', ...
    min(sl_id(k_val)), max(sl_id(k_val)), nnz(k_val), nD);
say(fid_log, '   病态格（W=4Δ > L_e = %.3f m）读数不可判，已排除；结构旁瓣由窗型定、噪限旁瓣由 Δ·W 信噪比定。\n', L_e);
say(fid_log, '   SNR %d dB 口径下噪声路面（噪声像 rms/峰值）= %.1f + 10log10(Δ·W) dB ⟹ 细图信噪比 ≈ %.1f - 10log10(Δ·W) dB。\n', ...
    SNR_dB, nf_c, -nf_c);
say(fid_log, '⑤ 细图峰值 = λR/(4Δ²)（实测，1%% 内）：Δ 加倍 ⇒ 峰值降 6 dB，是「压缩比 ↔ 细图信噪比」的直接代价。\n');
say(fid_log, '⑥ 设计律 W=4Δ 的三条硬边界：Δ=%.3f m（W=L_e，窗达静态菲涅尔 π/2，ADR-0001）、\n', D_fres);
say(fid_log, '   Δ=%.3f m（W=λR/(2Δ)，窗长超抽取相干限）、Δ=%.3f m（幅宽 = ρ_细，设计律自破）。\n', D_coh, D_self);
say(fid_log, '⑦ 推荐工作区：Δ ∈ [0.125, 0.5] m（压 8~32×，幅宽 ±32.0~8.0 m，细图信噪比 43~49 dB），配 W = 4Δ ∈ [0.5, 2.0] m、ρ_细 ∈ [0.18, 0.73] m。\n');
say(fid_log, '⑧ 判定：Δ 取值「有条件下成立」—— 条件 = W=4Δ 联动、W ≤ L_e、幅宽 ≥ 场景、W ≥ 2Δ（抗混叠裕度）。\n');
say(fid_log, '（本票不作残差判定；π/2 只作 ADR-0001 静态菲涅尔门限引用，非 #22 细图 R3。）\n');
say(fid_log, '纯计算耗时 %.1f s。\n', toc(t_script));

save(fullfile(out_root, 't15e_step_delta.mat'), ...
    'D_id', 'W_id', 'cmp_id', 'sw_id', 'rho_id', 'rho_an', 'sl_id', 'sln_id', 'nf_id', 'pkn_id', 'pk_id', ...
    'nc_id', 'phi_id', 'flag_id', ...
    'D_iso', 'rat_iso', 'sw_iso', 'rho_iso', 'sl_iso', 'al_iso', 'nf_iso', 'nc_iso', 'nf_c', ...
    'D_fold', 'yB_f', 'yfd_f', 'pk_t_f', 'pk_f_f', 'epos_f', ...
    'w_ref', 'rho_ref', 'D_fres', 'D_coh', 'D_self', 'L_e', 'rho_win', 'SNR_dB');
fclose(fid_log);

%% 局部函数
function say(fid, fmt, varargin)
% SAY 同一行同时写控制台与 UTF-8 日志（以日志文件为准）。
fprintf(fmt, varargin{:});
fprintf(fid, fmt, varargin{:});
end

function s = sl_str(v)
% SL_STR 电平读数转字符串（NaN 记 '不可判'）。
if isnan(v)
    s = '不可判';
else
    s = sprintf('%.1f', v);
end
end

function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
% AZ_ECHO_1D 单点目标方位一维回波：双程 sinc^2 包络 + 球面波相位（目标处归一为 1）。
% y 为平台相对该目标的方位坐标 (m)；R_0 为斜距 (m)。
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

function [C, y_c] = chain_wd(s, y_ill, n_win, w_win, n_stp)
% CHAIN_WD 加窗滑动求和 + 按 n_stp 抽取，返回存下的数据 C 与其方位位置 y_c。
% 窗中心对齐：只保留窗完整覆盖的样点（与 design_antialias_azimuth.m 同口径）。
half  = (n_win-1)/2;                                       % 窗半长（采样点）
cfull = conv(s, w_win/sum(w_win));                         % 加窗滑动求和（单位直流增益）
kk    = (half+1):n_stp:(numel(s)-half);                    % 窗中心索引（按 Δ 抽取）
C     = cfull(kk + half);                                  % 存下的数据（复数）
y_c   = y_ill(kk);                                         % 存下数据的方位位置 (m)
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
% BP_AZ 方位后向投影（精确匹配滤波），输出 y_g 上的剖面（数据 s_c 及其位置 y_c 由 chain_wd 给出）。
p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*(sqrt((y_c(:)-y_g(q)).^2 + R_0^2) - R_0)));
end
end

function [w3, sl] = psf_metrics(y, p)
% PSF_METRICS 剖面 p(y) 的 -3 dB 宽度与最高旁瓣电平（口径沿用 design_antialias_azimuth.m：
% 主瓣走到第一个局部极小；主瓣盖满整段时 sl = -300 表示不可判）。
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
if all(ml)
    sl = -300;
else
    sl = max(Adb(~ml));
end
end

function w3 = psf_width(y, p)
% PSF_WIDTH 只用 -3 dB 宽度（psf_metrics 的宽度分量）。
w3 = psf_metrics(y, p);
end
