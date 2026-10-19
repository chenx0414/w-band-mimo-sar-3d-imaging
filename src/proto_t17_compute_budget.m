%% 原型 #17：主任好处①「大大降低运算量」的可证伪断言与机上/地面算力拆分
%  wayfinder ticket #17（spec #20 决定 5 第 1 项）；上游 docs/adr/0001 ~ 0007 不重开。
%  问题（ADR-0004 §3）：机上只加每窗 O(1) 参数的低阶相位校正、主算力（全五参数匹配滤波）
%    留地面细支路 —— 这条主任好处①「大大降低运算量」要落成可证伪的解析式 + 机上/地面实测。
%  判据 = 计时 / 算力（#18 = 保真度、#23 = 残差门限；三者不互相顶替）。
%  取数：output/simulation_output_matlab_v4/inject/<case_id>.mat（ADR-0005 §4 算例契约，不新造算例）。
%  口径：λ/16 = 0.200 mm 双程路差、π/8 双程相位（ADR-0001），不新开口径。
%  长度说明：实际代码 > 100 行，因本票需同时容纳「五口径解析式 + 机上/地面两处独立实测 +
%    四条可证伪断言的回归自检」，各段职责清晰且均须实跑留证，故不删减验证（matlab-patterns
%    「最小实现与长度」）。
%
%  复乘加（CMAC）计数口径（本票唯一单位，见 §1）
%    1 CMAC = 1 次复数乘 + 1 次复数累加 = 4 实乘 + 4 实加 = 8 实浮点运算。
%    · 相位应用 y = x·e^{iφ}（无累加）按 1 CMAC 计（少 2 实加 = 25%，不影响量级与比值）。
%    · 校正必须施加在窗内每个**原始样本**上（否则窗和自相消），故「低阶」不降信号路复乘加：B1 = P。
%    · 「低阶」省的是**每窗校正系数的确定次数**（O(1)/窗）；相位求值次数与 B1 相同，两桶**单列**报。
%    · 抽取 = 取样，不计 CMAC。
%
%  五口径信号路复乘加（CMAC，每距离门；总计 ×N_g）
%    B0  基线（无预求和）  —— 全速率 N_m 快照、机上全五参数逐样本补偿：N_m·N_v
%    B1  机上全五参数补偿  —— 窗和 + 全速率补偿：N_m·N_v + N_st·n_w·N_v
%    P   方案（预求和 + 低阶窗口校正）—— 低阶仍逐原始样本施加，故信号路复乘加与 B1 同：= B1
%    G   地面细支路（整段驻留全五参数匹配滤波）—— N_px·N_m·N_v（逐输出体素对 (m,v) 求和）
%    G'  地面（两叉实际：对**下传的压缩数据**求和）—— N_px·N_st·N_v
%
%  运行：cd('<项目根>/src'); proto_t17_compute_budget

clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
t_script = tic;                                        % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
dir_inj = fullfile(out_root, 'inject');
cid = 'mob_gam1deg_f1Hz';                              % 既有算例 id（姿态机动档，ADR-0005 §4）

%% 1. 取数、口径常量与系统模型图
S_c = load(fullfile(dir_inj, [cid '.mat']), 'g', 'R_pc', 'S');   % 算例契约：g + 逐通道真值 R_pc + S_data
g = S_c.g;                                             % 算例几何参数（ADR-0005 §4 算例契约）
lam = g.lambda_c;                                      % 中心波长 (m)
k_c = g.k_c;                                           % 中心波数 (rad/m)
N_m = g.N_illum;                                       % 全驻留慢时刻（快照）数
N_v = numel(g.x_v);                                    % 虚拟通道数 (576)
N_g = numel(g.dR_gate);                                % 距离门数 (48)
N_x = numel(g.x_3);                                    % 跨航迹输出点数 (133)
N_y = numel(g.y_3);                                    % 方位输出点数 (121)
N_px = N_x*N_y*N_g;                                    % 地面细图输出体素数 (x×y×z)
dy_snap = g.dy_snap;                                   % 沿航迹采样间隔 (m) = 15.625 mm
v_a = g.v_a;                                           % 平台速度 (m/s)
W_design = g.L_e;                                      % 设计窗长 (m) = √(Rλ) ≈ 4.00
q_coef = 4;                                            % 低阶窗口校正实系数个数（#18 实测：3–4，取 4）
assert(N_v == 576 && N_g == 48, '算例契约维度与 ADR-0005 §4 不符。');
assert(abs(W_design/dy_snap - 256) < 1, '设计点窗长与 dy_snap 不整除，核对算例。');

% 回归断言（独立参照 1）：inject_pose 关闭 ⇒ 逐位等于解析无误差逐通道几何（ADR-0005 §1 §2）
[R_off, ~] = inject_pose(g, struct('on', false));      % 无误差逐通道双程斜距 (N_m×N_v)
R_ana = 2*sqrt((g.x_v(:).' - g.tgt(1)).^2 + (g.y_ill(:) - g.tgt(2)).^2 + g.tgt(3)^2);
assert(isequal(R_off, R_ana), 'inject_pose 关闭时未返回无误差逐通道几何。');
assert(isequal(size(S_c.S.S), [N_m, N_g]), 'S_data 维度与算例契约不符。');
assert(abs(W_design/v_a - g.T_win) < 1e-9, 'T_win = W/v_a 不成立。');
fprintf('=== ticket #17：机上/地面算力拆分（判据 = 计时/算力） ===\n');
fprintf('算例 %s：N_m=%d 快照，N_v=%d 通道，N_g=%d 门，N_px=%d 体素\n', cid, N_m, N_v, N_g, N_px);
fprintf('设计点 W = L_e = %.4f m（n_w = %d 点），T_win = %.2f ms\n', W_design, ...
    2*round((W_design/2)/dy_snap)+1, 1e3*g.T_win);
fprintf('[回归1] inject_pose(off) 逐位 = 解析无误差几何：PASS\n');

% 绘图：AMCS 三维系统模型（机上预求和窗口 W × 地面整段驻留匹配滤波）
p_tgt = g.tgt(1:3); K_zoom = 3;                        % 目标横向偏移放大倍数（示意）
figure('Name', 'AMCS 三维系统模型（#17 机上/地面算力拆分）', 'Color', 'w', 'Position', [80 80 900 620]);
hold on;
patch([-60 60 60 -60], [-g.L_illum/2 -g.L_illum/2 g.L_illum/2 g.L_illum/2], g.H_p*[1 1 1 1], ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none');
plot3([0 0], [-g.L_illum/2 g.L_illum/2], [0 0], '-', 'Color', [0.10 0.35 0.70], 'LineWidth', 1.8);
quiver3(0, g.L_illum/5, 0, 0, g.L_illum/9, 0, 0, 'Color', [0.10 0.35 0.70], 'LineWidth', 2, 'MaxHeadSize', 0.8);
Lico = 10;                                             % 飞机图标长度 (m，放大显示)
Vj = [-1 0 0; 1 0 0; -0.2 1.4 0; -0.2 -1.4 0; -1.6 0 0; -1.6 0.7 0; -1.6 -0.7 0]*Lico;
patch('Vertices', Vj, 'Faces', [1 2 3; 1 2 4; 5 6 7], 'FaceColor', [0.20 0.35 0.50], 'EdgeColor', [0.1 0.15 0.2]);
plot3(p_tgt(1)*K_zoom, p_tgt(2)*K_zoom, p_tgt(3), 'p', 'MarkerSize', 16, 'MarkerFaceColor', [0.90 0.25 0.15], 'MarkerEdgeColor', 'k');
plot3([0 p_tgt(1)*K_zoom], [0 p_tgt(2)*K_zoom], [0 p_tgt(3)], '-', 'Color', [0.85 0.25 0.15], 'LineWidth', 1.6);
plot3([0 0], [0 0], [0 g.H_p], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3([0 0], p_tgt(2)*K_zoom + [-W_design/2 W_design/2], [0 0], '-', 'Color', [0.60 0.20 0.65], 'LineWidth', 5.0);
plot3([0 0], [-g.L_illum/2 g.L_illum/2], [0 0], '-', 'Color', [0.10 0.55 0.35], 'LineWidth', 1.6);
text(0, g.L_illum/4, 700, '航向 v_a'); text(p_tgt(1)*K_zoom+8, p_tgt(2)*K_zoom, p_tgt(3), '目标（横向放大）');
text(0, g.L_illum/8, g.H_p/2, sprintf('H_p = %.1f km', g.H_p/1e3));
text(0, p_tgt(2)*K_zoom, 250, '机上：窗和 W + 低阶校正');
text(0, -g.L_illum/3, 250, sprintf('地面：整段驻留 %.2f m 全五参数匹配滤波', g.L_illum));
xlabel('x：跨航迹 / 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)'); zlabel('z：距离向 / 斜距 (m)');
title('AMCS 系统模型：机上「O(W)/点 + O(1)/窗」对地面「整段驻留 × 576 通道」'); view(35, 44); grid on; box on;
axis([-30 30 -g.L_illum/2 g.L_illum/2 0 g.H_p]); set(gca, 'ZDir', 'reverse');
set(gca, 'Toolbar', []);
exportgraphics(gcf, fullfile(out_root, 't17_系统模型.png'));

%% 2. 解析式：五个口径的复乘加次数 + 可证伪自检
% 窗 / 抽取（与 proto_two_branch.m 同约定）：n_w = 2·round((W/2)/dy)+1；n_Δ = Δ/dy；
%   N_st = floor((N_m − n_w)/n_Δ) + 1（只保留完全落在驻留内的窗，与 show-me 读数逐位一致）。
% 解析式（每门；P = B1，因低阶校正仍逐原始样本施加，否则窗和自相消）：
%   B0 = N_m·N_v
%   B1 = P = (N_m + N_st·n_w)·N_v       （全速率逐样本校正 + 窗和）
%   G  = N_px·N_m·N_v ； G' = N_px·N_st·N_v
W_scan = [0.5 1 2 4];                                  % 窗长扫描 (m)
D_scan = W_scan/4;                                     % 抗混叠设计抽取步长 (m)，Δ = W/4
W_pts = [W_design, W_scan]; D_pts = [2.0, D_scan];     % 设计点 Δ = 2 m + 设计律 Δ = W/4

% 自检（独立参照 2：show-me「两叉架构_三口径对比」的下传点数列）
%   下行读数：W=0.5/Δ=0.125→4228，W=1/Δ=0.25→2112，W=2/Δ=0.5→1054，W=4/Δ=1.0→525
Nst_ref = [4228 2112 1054 525];                        % show-me 下传点数（独立来源）
for kk = 1:numel(W_scan)
    n_w = 2*round((W_scan(kk)/2)/dy_snap) + 1;
    n_d = round(D_scan(kk)/dy_snap);
    N_st = floor((N_m - n_w)/n_d) + 1;
    assert(N_st == Nst_ref(kk), 'W=%.2f：下传点数 %d 与 show-me %d 不一致。', W_scan(kk), N_st, Nst_ref(kk));
end
fprintf('[回归2] 下传点数公式与 show-me 读数 4228/2112/1054/525 逐点一致：PASS\n');

fprintf('\n=== 2. 解析式（复乘加总计；B0/B1=P 每门 ×N_g = %d）===\n', N_g);
fprintf('%-8s %6s %7s %9s %10s %11s %12s %11s %8s %8s %10s\n', ...
    'W(m)', 'Δ(m)', 'n_w', 'N_st', 'B0总', 'B1=P总', 'G总', 'G''总', 'G/P', 'G''/P', 'G/(P+G'')');
cnt_tbl = cell(0, 13);                                 % W_pts × {W,Δ,n_w,N_st,n_Δ,B0,B1=P,G,G',G/P,G'/P,G/(P+G')}
for kk = 1:numel(W_pts)
    W_k = W_pts(kk); D_k = D_pts(kk);
    n_w = 2*round((W_k/2)/dy_snap) + 1;                % 窗内点数
    n_d = round(D_k/dy_snap);                          % 抽取步长（点数）= n_Δ
    N_st = floor((N_m - n_w)/n_d) + 1;                 % 下传点数（窗中心）
    C_B0 = N_m*N_v;                                    % 基线：全速率全五参数补偿
    C_B1 = (N_m + N_st*n_w)*N_v;                       % B1 = P：全速率逐样本校正 + 窗和
    C_P = C_B1;                                        % 低阶校正仍逐原始样本施加 → 与 B1 同
    C_G = N_px*N_m*N_v;                                % 地面整段驻留全五参数匹配滤波
    C_Gd = N_px*N_st*N_v;                              % 地面（两叉实际：对压缩数据求和）
    fprintf('%-8.2f %6.2f %7d %9d %10.3e %11.3e %12.3e %11.3e %8.0f %8.1f %10.0f\n', ...
        W_k, D_k, n_w, N_st, C_B0*N_g, C_B1*N_g, C_G, C_Gd, ...
        C_G/(C_P*N_g), C_Gd/(C_P*N_g), C_G/(C_P*N_g + C_Gd));
    cnt_tbl(end+1, :) = {W_k, D_k, n_w, N_st, n_d, C_B0*N_g, C_B1*N_g, C_P*N_g, C_G, C_Gd, ...
        C_G/(C_P*N_g), C_Gd/(C_P*N_g), C_G/(C_P*N_g + C_Gd)}; %#ok<SAGROW>
end

% 自检（独立参照 3：手算术）
%   B0 逐门 = 33855 × 576 = 1.950e7；B1=P、P/B0、G/P、G'/P、G/(P+G') 由手算闭式给出。
n_w_d = 2*round((W_design/2)/dy_snap) + 1;             % = 257（手算 4.00182/0.015625 ≈ 256.1）
n_d_d = round(2.0/dy_snap);                            % Δ = 2 m → n_Δ = 128
N_st_d = floor((N_m - n_w_d)/n_d_d) + 1;               % = 263（手算 floor(33598/128)+1）
assert(n_w_d == 257 && n_d_d == 128 && N_st_d == 263, '设计点 (n_w,n_Δ,N_st) 与手算不符。');
assert(33855*576 == 19500480, 'B0 手算基准不符。');
fprintf('\n[断言 A] 设计点 n_w=257、n_Δ=128、N_st=263，B0/门 = 33855×576 = 19500480：PASS\n');

% 可证伪断言（解析式本体；比例由手算闭式给出，非代码自证）
B0_d = N_m*N_v*N_g; B1_d = (N_m + N_st_d*n_w_d)*N_v*N_g; P_d = B1_d; G_d = N_px*N_m*N_v; Gd_d = N_px*N_st_d*N_v;
r_B1P = B1_d/P_d; r_PB0 = P_d/B0_d; r_GP = G_d/P_d; r_GdP = Gd_d/P_d; r_Gtot = G_d/(P_d + Gd_d);
fprintf('[断言 B] 设计点比值：B1/P = %.3f（=1），P/B0 = %.3f（闭式 1+n_w/n_Δ = %.3f），G/P = %.0f，G''/P = %.1f，G/(P+G'') = %.0f\n', ...
    r_B1P, r_PB0, 1 + n_w_d/n_d_d, r_GP, r_GdP, r_Gtot);
assert(r_B1P == 1, 'B1 = P（信号路复乘加）不成立。');
assert(abs(r_PB0 - 3) < 0.05, 'P/B0 ≈ 3.0 不成立（%.3f）。', r_PB0);
assert(abs(r_GP - 5370) < 5, '设计点 G/P = 5370 不符（%.0f）。', r_GP);
assert(abs(r_GdP - 41.7) < 0.2, '设计点 G''/P = 41.7 不符（%.2f）。', r_GdP);
assert(abs(r_Gtot - 126) < 1, '设计点 G/(P+G'') ≈ 126 不符（%.0f）。', r_Gtot);

% 非复乘加桶（两桶分列，不混）：
%   桶 1「相位求值次数」：B1 逐 (m,v) 求几何相位；P 也逐 (m,v)（低阶 = 每样本的多项式求值）→ 比值 1。
%   桶 2「每窗校正系数确定次数」：B1 无（几何逐样本求值）；P 每窗定 q 个系数 = N_st·q → 比值 N_m·N_v/(N_st·q)。
n_phase = N_m*N_v;                                     % 相位求值次数/门（B1 与 P 相同）
n_coef = N_st_d*q_coef;                                % P 每窗系数确定次数/门 = 263×4 = 1052
fprintf('[断言 C] 非复乘加（单列，两桶）：相位求值 B1 = P = %.3e 次/门（比值 1.0）；每窗系数确定 B1 = —（逐样本几何）、P = %d 次/门，比值 %.2e\n', ...
    n_phase, n_coef, n_phase/n_coef);
assert(n_phase/n_coef > 1.8e4 && n_phase/n_coef < 1.9e4, '系数确定比值 1.85e4 不符。');

%% 3. 机上实测 M1：presum（conv + decimate）+ 低阶窗口校正（fit + apply）
%  真数据：S_data.S（N_m×N_g）逐门 conv；误差场 e = R_pc − R_pc0（N_m×N_v）逐窗最小二乘。
R_pc0 = R_ana;                                         % 无误差逐通道双程斜距（解析）
e_err = double(S_c.R_pc) - R_pc0;                      % 误差场 e (m)，N_m×N_v
repr = 5;                                              % 重复次数（取最快一次，剔除系统负载抖动）
t_presum = zeros(repr, 1); t_fit = zeros(repr, 1);     % 预求和 / 低阶拟合：各 repr 次墙钟计时 (s)
n_w_m = n_w_d; n_d_m = n_d_d; N_st_m = N_st_d;         % 实测用设计点
h_w = hann_local(n_w_m); h_w = h_w/sum(h_w);           % 归一化 Hann 窗（n_w×1）
for r = 1:repr
    t0 = tic;
    C_dl = zeros(N_st_m, N_g);                         % 下传数据（逐门）（示意，结果即压缩数据）
    for ig = 1:N_g
        cfull = conv(S_c.S.S(:, ig), h_w);             % 加窗滑动求和（全速率 conv）
        kk = (floor(n_w_m/2)+1):n_d_m:(N_m - floor(n_w_m/2));
        C_dl(:, ig) = cfull(kk + floor(n_w_m/2));
    end
    t_presum(r) = toc(t0);
end
n_win_fit = 8;                                         % 拟合实测取 8 个窗（代表块，随后按窗数外推）
half = (n_w_m-1)/2;                                    % 窗半宽（点数）
centers = (1+half):n_w_m:(half + n_win_fit*n_w_m);     % 前 n_win_fit 个窗中心
tau = (g.y_ill(:) - mean(g.y_ill))/v_a;                % 沿航迹相对时间 (s)
xi = g.x_v(:).' - mean(g.x_v);                         % 跨航迹相对位置 (m)
for r = 1:repr
    t0 = tic;
    for cc = centers
        mm = cc + (-half:half);
        A = [ones(n_w_m*N_v, 1), reshape(tau(mm)*ones(1, N_v), [], 1), ...
             reshape(ones(n_w_m, 1)*xi, [], 1), reshape(tau(mm)*ones(1, N_v).*(ones(n_w_m, 1)*xi), [], 1)];
        cf = A \ reshape(e_err(mm, :), [], 1);         % 每窗 q=4 实系数最小二乘
        eh = reshape(A*cf, n_w_m, N_v);                % 低阶拟合场（应用）
    end
    t_fit(r) = toc(t0);
end
t_presum_med = min(t_presum); t_fit_med = min(t_fit);  % 取最快一次（剔除负载抖动）
c_presum_gate = N_st_m*n_w_m;                          % 解析：单门窗和复乘加数
c_fit_win = 2*q_coef*n_w_m*N_v + q_coef^3;             % 解析：单窗最小二乘（A^T A + 应用）+ 求解
fprintf('\n=== 3. 机上实测 M1（真 S_data，设计点）===\n');
fprintf('presum（%d 门 conv+decimate，%.3f s）：解析 %d 门 × N_st·n_w = %d CMAC → 速率 %.2e CMAC/s\n', ...
    N_g, t_presum_med, N_g, c_presum_gate, N_g*c_presum_gate/t_presum_med);
fprintf('低阶校正（%d 窗 fit+apply，%.3f s/窗）：解析 2q·n_w·N_v+q^3 = %d CMAC → 速率 %.2e CMAC/s\n', ...
    n_win_fit, t_fit_med/n_win_fit, c_fit_win, c_fit_win/(t_fit_med/n_win_fit));
% 外推到全通道（×N_v）与全窗（×N_st·N_g）：机上 M1 总量
t_M1_full = t_presum_med*N_v + t_fit_med*(N_st_m*N_g/n_win_fit);      % 外推机上总时 (s)
fprintf('机上 M1 外推（×N_v 通道 + 全 %d 窗）：presum+fit ≈ %.1f s（纯计算）\n', N_st_m*N_g, t_M1_full);
% 数值回归：conv 窗和 vs 直接滑动求和（独立参照 4：两种算法）
ig_t = round(((g.tgt(3)-g.R_ref) - g.dR_gate(1))/g.dR_bin) + 1;
cc0 = floor(N_m/2); mm0 = cc0 + (-half:half);
s_direct = sum(h_w .* S_c.S.S(mm0, ig_t));
cfull0 = conv(S_c.S.S(:, ig_t), h_w); s_conv = cfull0(cc0 + half);
dev_conv = abs(s_direct - s_conv)/abs(s_direct);
assert(dev_conv < 1e-9, 'conv 窗和与直接滑动求和不一致（dev=%.2e）。', dev_conv);
fprintf('[回归4] conv 窗和 vs 直接滑动求和相对偏差 %.2e < 1e-9：PASS\n', dev_conv);

%% 4. 地面实测 M2：整段驻留全五参数匹配滤波（代表核 → 按解析式外推）
%  代表核 = 单个输出体素对 (N_sub × N_v) 的相干求和；外推到 N_px 个体素 × N_m 快照。
%  两个速率：A 含相位求值（现实核）；B 相位预置后只量复乘加（纯 CMAC 速率，用于与解析式对齐）。
N_sub = 4096;                                          % 代表核快照数（外推前分块）
rng(17, 'twister');
D_sub = (randn(N_sub, N_v) + 1i*randn(N_sub, N_v))/sqrt(2);      % 代表复数据块（N_sub×N_v）
phi_sub = k_c*R_pc0(1:N_sub, :);                       % 代表相位块（真几何双程相位）
E_sub = exp(1i*phi_sub);                               % 预置相位（纯复乘加核用）
t_m2A = zeros(repr, 1); t_m2B = zeros(repr, 1);        % 核 A/B：各 repr 次墙钟计时 (s)
for r = 1:repr
    t0 = tic; p_A = sum(D_sub.*exp(1i*phi_sub), 'all'); t_m2A(r) = toc(t0);   % 现实核（含相位求值）
    t0 = tic; p_B = sum(D_sub.*E_sub, 'all');           t_m2B(r) = toc(t0);   % 纯复乘加核
end
t_m2A_med = min(t_m2A); t_m2B_med = min(t_m2B);        % 取最快一次（剔除负载抖动）
c_kernel = N_sub*N_v;                                  % 代表核复乘加数
rate_A = c_kernel/t_m2A_med; rate_B = c_kernel/t_m2B_med;   % 现实核 / 纯复乘加核速率 (CMAC/s)
t_G_A = G_d/rate_A; t_G_B = G_d/rate_B;                % 按解析式外推地面总时 (s)
fprintf('\n=== 4. 地面实测 M2（代表核 %d×%d → 外推 N_px = %d 体素）===\n', N_sub, N_v, N_px);
fprintf('核 A（含相位求值，%.4f s）：%d CMAC → %.2e CMAC/s；核 B（纯复乘加，%.4f s）→ %.2e CMAC/s\n', ...
    t_m2A_med, c_kernel, rate_A, t_m2B_med, rate_B);
fprintf('外推地面 G = N_px·N_m·N_v = %.3e CMAC：现实核 %.3e s（%.2f 天），纯复乘加核 %.3e s（%.2f 天）\n', ...
    G_d, t_G_A, t_G_A/86400, t_G_B, t_G_B/86400);
fprintf('机上/地面实测对比：解析 G/P = %.0f（对无预求和基线）、G''/P = %.1f（对两叉实际地面）；实测转速比（现实核）G:M1 = %.0f\n', ...
    r_GP, r_GdP, t_G_A/t_M1_full);
%  两个比值口径不同：解析按统一 CMAC 速率；实测 M1 用 conv（本尺寸走 FFT）/ 地面现实核含逐样本相位求值。
%  方向与大小以本节实跑读数为准，不作超出读数的断言；机上与地面各自分列。
assert(t_G_A > 1e3 && rate_A < rate_B, '地面外推或核 A/B 速率关系异常。');

%% 5. 省下传量 vs 省算力（ticket todo 4：两类资源的事，必须分开写；但共享因子 n_Δ）
%  两者共享同一个因子 n_Δ，却是两种资源，且都**不是**总系统收益：
%   · 省下传量（链路带宽）：下传点数 N_m → N_st，因子 1/n_Δ。
%   · 省算力（地面处理吞吐）：地面匹配滤波在 N_st 个样本上做（非 N_m），即 G → G' = G/n_Δ。同因子、不同资源。
%   · 主算力在地面（机上 vs 地面分工）：机上 P 对地面 G（无预求和基线）或 G'（两叉实际）。不叫「省算力」。
%   · 总系统：T_base = G 对 T_2b = P + G'，比值 ≈ n_Δ。
fprintf('\n=== 5. 省下传量 vs 省算力（同因子 n_Δ、两类资源）===\n');
%  等积线 = 下传点数 × 细图实测分辨率；ρ 取 show-me「两叉架构_三口径对比」§3 的实测读数
%  （W = 0.5 / 1 / 2 / 4 m → 0.1747 / 0.3492 / 0.6983 / 1.4001 m），独立来源，非本脚本自算。
rho_meas = [0.1747 0.3492 0.6983 1.4001];              % show-me 实测细图 −3 dB 宽 (m)
fprintf('%-8s %6s %9s %10s %12s %12s %8s %8s %10s\n', ...
    'W(m)', 'Δ(m)', 'N_st', '压缩比', '点数×ρ(m·点)', 'ρ_实测(m)', 'G/P', 'G''/P', 'G/(P+G'')');
sep_tbl = cell(0, 9);                                  % W_scan × {W,Δ,N_st,压缩比,点数×ρ,ρ,G/P,G'/P,G/(P+G')}
for kk = 1:numel(W_scan)
    N_st_k = cnt_tbl{kk+1, 4};                          % 复用 §2 下传点数（Duplicated Code 规避）
    GP_k   = cnt_tbl{kk+1, 11};                         % 复用 §2 G/P
    GdP_k  = cnt_tbl{kk+1, 12};                         % 复用 §2 G'/P
    Gtot_k = cnt_tbl{kk+1, 13};                         % 复用 §2 G/(P+G')
    rho_k  = rho_meas(kk);                              % 独立来源：show-me 实测分辨率
    prod_k = N_st_k*rho_k;                              % 等积线读数 (m·点)
    cmp_k  = N_m/N_st_k;                                % 下传压缩比
    fprintf('%-8.2f %6.2f %9d %10.1f %12.1f %12.4f %8.0f %8.1f %10.0f\n', ...
        W_scan(kk), D_scan(kk), N_st_k, cmp_k, prod_k, rho_k, GP_k, GdP_k, Gtot_k);
    sep_tbl(end+1, :) = {W_scan(kk), D_scan(kk), N_st_k, cmp_k, prod_k, rho_k, GP_k, GdP_k, Gtot_k}; %#ok<SAGROW>
end
prod_arr = cell2mat(sep_tbl(:, 5));                     % 等积线读数 (m·点)
assert(all(abs(prod_arr - 737)/737 < 0.02), '等积线（点数×实测分辨率）偏离 737 m·点 超 2%%。');
fprintf('[断言 D] 等积线 = N_st×ρ_实测 ∈ [%.1f, %.1f] m·点（≈737，散布 %.2f%%）。\n', ...
    min(prod_arr), max(prod_arr), 100*(max(prod_arr) - min(prod_arr))/mean(prod_arr));
fprintf('  · 省下传量（链路带宽）：下传点数 N_m=%d → N_st=%d，因子 1/n_Δ = 1/%d；等积线不移动。\n', N_m, N_st_d, n_d_d);
fprintf('  · 省算力（地面处理吞吐）：地面匹配滤波由 N_m 个样本降到 N_st → G → G'' = G/n_Δ = %.3e。同一因子、另一类资源。\n', Gd_d);
fprintf('  · 主算力在地面（分工）：G/P = %.0f（对无预求和基线）、G''/P = %.1f（对两叉实际地面）。\n', r_GP, r_GdP);
fprintf('  · 总系统：T_base = G = %.3e 对 T_2b = P + G'' = %.3e，比值 %.0f ≈ n_Δ。\n', G_d, P_d + Gd_d, r_Gtot);
fprintf('  [注意] 两者共享因子 n_Δ，但分属链路带宽与地面处理吞吐，须分开写、不得互相顶替；也**不是**数值独立。\n');

% 绘图：算力拆分（对数柱） + 每窗/每快照分解
figure('Name', '#17 机上/地面算力拆分', 'Color', 'w', 'Position', [80 80 900 430]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
lbl = {'B0 基线', 'B1 全参数', 'P 方案', 'G 地面', 'G'' 数据口径'};
val = [cnt_tbl{1, 6}, cnt_tbl{1, 7}, cnt_tbl{1, 8}, cnt_tbl{1, 9}, cnt_tbl{1, 10}];
b = bar(log10(val)); b.FaceColor = 'flat';
b.CData = [0.35 0.45 0.60; 0.85 0.55 0.10; 0.20 0.55 0.35; 0.80 0.20 0.15; 0.60 0.30 0.60];
set(gca, 'XTick', 1:numel(lbl), 'XTickLabel', lbl, 'XTickLabelRotation', 20);
ylabel('log_{10} 复乘加（总计，CMAC）'); grid on;
title(sprintf('设计点 W=%.2f m / Δ=%.1f m', W_design, D_pts(1)));
for ii = 1:numel(val); text(ii, log10(val(ii)), sprintf('%.1e', val(ii)), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 8); end
nexttile;
nc_val = [double(n_phase), double(n_phase), double(n_coef)];    % 相位求值 B1 / 相位求值 P / 系数确定 P（次/门）
b2 = bar(log10(nc_val)); b2.FaceColor = 'flat';
b2.CData = [0.35 0.45 0.60; 0.20 0.55 0.35; 0.85 0.55 0.10];
set(gca, 'XTick', 1:3, 'XTickLabel', {'相位求值 B1', '相位求值 P', '系数确定 P'}, 'XTickLabelRotation', 15);
ylabel('log_{10} 次数（每门，非 CMAC）'); grid on;
title(sprintf('非复乘加桶：相位求值 B1=P；系数确定降 %.1e×', n_phase/n_coef));
for ii = 1:numel(nc_val); text(ii, log10(nc_val(ii)), sprintf('%.2e', nc_val(ii)), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 8); end
set(gca, 'Toolbar', []);
exportgraphics(gcf, fullfile(out_root, 't17_算力拆分.png'));

%% 6. 导出
save(fullfile(out_root, 't17_算力拆分.mat'), 'cnt_tbl', 'sep_tbl', 'G_d', 'Gd_d', 'r_GP', 'r_GdP', 'r_Gtot', 'r_B1P', 'r_PB0', ...
    'n_phase', 'n_coef', 'rho_meas', 'n_d_d', 't_presum_med', 't_fit_med', 't_M1_full', 't_m2A_med', 't_m2B_med', ...
    'rate_A', 'rate_B', 't_G_A', 't_G_B', 'Nst_ref', 'W_pts', 'D_pts', 'N_m', 'N_v', 'N_g', 'N_px', 'q_coef');
fprintf('\n总耗时 %.1f s。结果：%s\n', toc(t_script), fullfile(out_root, 't17_算力拆分.mat'));

%% ============================ 局部函数 ============================
function w = hann_local(n)
%HANN_LOCAL 对称 Hann 窗 (n×1)。
if n <= 1; w = ones(n, 1); else; w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1)); end
end
