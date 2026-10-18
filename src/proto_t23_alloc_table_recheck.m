%% 原型 #23：指标分配表逐格仿真复核（对齐 ADR-0007 判定列）
%  wayfinder ticket #23（spec #20 决定 5）；上游 docs/adr/0001 ~ 0007 不重开。
%  问题（ADR-0007 §1 交下来的判定列复核；§9 只是产出形式）：分配表里的每一个（档位 × 上送率）格子，
%    残差 Δq_res = ε + q̇_max·Δt/2 经 S_q^eff 投到双程相位后，是否落在 R1（π/8）门限内？
%  判据 = 「残差是否落门限（R1）」；不引用 R2 / R3，不做计时（#17）与保真度（#18）。
%  取数：output/simulation_output_matlab_v4/inject/<case_id>.mat 的 g（ADR-0005 §4 算例契约）；
%    复用 src/inject_pose.m，把每格残差作静态位姿偏置注入（q_f = 0、q_ph = π/2 ⇒ q ≡ A）。
%  投影（ADR-0006 §2）：γ → 去阵列公共项后的跨航迹斜坡最坏投影；
%    x_c / y_c / z_c → 阵列公共项（逐通道均值）。主表取 ADR-0006 §1 的评估点 y_ill(m0) = 0，
%    另出一列驻留包络（max 覆盖全部 m）作口径旁证。
%  规模说明：本票需覆盖 28 格（姿态 16 + 位置 12）判定 + 4 格振动旁证 + S_q^num 复现，
%    非绘图计算超过 100 行；为保正确性与可读性，逐格循环显式展开（而非向量化折叠），不做压缩。
%
%  运行：cd('<项目根>/src'); proto_t23_alloc_table_recheck

clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
t_script = tic;                                                    % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
dir_inj = fullfile(out_root, 'inject');

%% 1. 参数、口径常量与「慢数据链 → 残差 → R1」关系图
cid_gam = 'mob_gam1deg_f1Hz';                                      % 姿态块算例 id（γ 主导）
cid_pos = 'mob_pos05m_f1Hz';                                       % 位置块算例 id（位置主导）
case_gam = load(fullfile(dir_inj, [cid_gam '.mat']), 'g');         % 姿态算例契约：几何 g
case_pos = load(fullfile(dir_inj, [cid_pos '.mat']), 'g');         % 位置算例契约：几何 g
g = case_gam.g;                                                    % 静态位姿偏置注入共用几何
assert(isequal(case_pos.g.x_v, g.x_v) && isequal(case_pos.g.y_ill, g.y_ill) && isequal(case_pos.g.tgt, g.tgt), ...
    '两本算例几何不一致，不能共用同一评估点。');
lambda_c = g.lambda_c;                                             % 中心波长 (m)
[~, m0] = min(abs(g.y_ill));                                       % ADR-0006 §1 评估点：y_ill ≈ 0 的沿航迹点
phi_R1 = pi/8;                                                     % R1 双程相位门限 (rad)
dR_R1 = lambda_c/16;                                               % R1 双程路差门限 (m)
prm_off = struct('on', false);                                     % 无误差注入参数（回归断言用）

% 姿态块解析轴：档位 ε_γ + 机动档运动包络（A = 1°、f = 1 Hz ⇒ γ̇ = 2πfA）
idx_gam = 5;                                                       % 五参数列序 [x_c y_c z_c α γ]
gam_dot = 2*pi*1*1;                                                % 机动档速率上界 γ̇_max (°/s)
gam_dot_vib = 2*pi*100*0.05;                                       % 振动档速率上界 γ̇_max (°/s)
eps_gam = [0.0025 0.05 0.3 1];                                     % 姿态档位 ε_γ (°)：导航 / 战术 / 工业 / 消费
tier_name = {'导航级', '战术级', '工业级', '消费级'};              % 姿态档位名
% 位置块解析轴：RTK ε_pos + 机动档运动包络（A = 0.5 m、f = 1 Hz ⇒ q̇ = 2πfA）
idx_pos = [1 2 3];                                                 % 位置三分量列序 [x_c y_c z_c]
pos_name = {'x_c', 'y_c', 'z_c'};                                  % 位置分量名
eps_pos = 0.03;                                                    % 位置档位 ε (m)
pos_dot = 2*pi*1*0.5;                                              % 位置速率上界 q̇_max (m/s)

f_up_set = [1 10 100 1000];                                        % 上送率扫描点 (Hz)，ADR-0003 §5
S_adr = [1.4975 2.58e-3 1.02e-3 2.0];                              % ADR-0006 §1 的 S_q 列 [γ x_c y_c z_c]
bud_gam = dR_R1/S_adr(1);                                          % 姿态残差预算 (rad)
bud_pos = dR_R1./S_adr(2:4);                                       % 位置残差预算 (m) [x_c y_c z_c]
fprintf('=== ticket #23：指标分配表逐格仿真复核（R1 = π/8 门限）===\n');
fprintf('λ = %.4f mm，评估点 m0 = %d（y_ill = %.4f m），R1 双程路差 λ/16 = %.4f mm\n', ...
    lambda_c*1e3, m0, g.y_ill(m0), dR_R1*1e3);
fprintf('姿态预算 ε_max = %.5f°（S_γ^eff = %.4f）；位置预算 x/y/z = %.2f / %.1f / %.4f mm\n', ...
    rad2deg(bud_gam), S_adr(1), bud_pos(1)*1e3, bud_pos(2)*1e3, bud_pos(3)*1e3);
assert(abs(g.y_ill(m0)) < g.dy_snap, '评估点 m0 不在零多普勒附近。');

% 绘图：慢数据链 → 残差 → R1 关系图（非空间问题，用方框链表达）
figure('Name', '慢数据链 → 残差 → R1 关系图', 'Color', 'w', 'Position', [60 60 980 470]);
hold on; axis off; xlim([0 100]); ylim([0 100]);
dbox(0.5, 54, 15, 20, {'运动包络', '速率上界 dq/dt', 'A、f 取 §4'}, [0.90 0.95 0.90]);
dbox(16.5, 54, 15, 20, {'零阶保持', 'Δq_zoh =', '(dq/dt)·Δt/2'}, [0.88 0.93 0.98]);
dbox(32.5, 54, 15, 20, {'残差', 'Δq_res = ε +', '(dq/dt)·Δt/2'}, [0.99 0.93 0.85]);
dbox(48.5, 54, 15, 20, {'S_q^eff 最坏投影', '（ADR-0006 §2）'}, [0.99 0.93 0.85]);
dbox(64.5, 54, 16, 20, {'双程相位', 'Δφ = (2π/λ)·', 'S_q^eff·Δq_res'}, [0.95 0.88 0.92]);
dbox(81.5, 54, 18, 20, {'判定 Δφ ≤ π/8', '（R1）', '→ 合格 / 超限'}, [0.90 0.90 0.95]);
dbox(32.5, 83, 15, 13, {'器件精度 ε', '（POS 档位）'}, [0.90 0.95 0.90]);
dbox(0.5, 6, 99, 26, {'实跑复核路径：inject/<case_id>.mat 的 g → inject_pose（静态偏置 q_amp(k) = Δq_res，q_f = 0，q_ph = π/2）', ...
    '→ ΔR(m,v) → γ 取 max_{m,v}|ΔR − mean_v(ΔR)|；x_c / y_c / z_c 取 max_m|mean_v(ΔR)|', ...
    '→ Δφ（实跑），与 π/8 门限比'}, [0.94 0.94 0.94]);
arrows = [15.5 64 16.5 64; 31.5 64 32.5 64; 47.5 64 48.5 64; 63.5 64 64.5 64; 80.5 64 81.5 64; 40 83 40 74.5]; % 方框间箭头 [x0 y0 x1 y1]（数据坐标 0–100）
for ia = 1:size(arrows, 1)
    quiver(arrows(ia,1), arrows(ia,2), arrows(ia,3)-arrows(ia,1), arrows(ia,4)-arrows(ia,2), 0, ...
        'Color', [0.25 0.25 0.25], 'MaxHeadSize', 0.8, 'LineWidth', 1.2, 'HandleVisibility', 'off');
end
text(50, 42, '每格 = 一个（档位 ε，上送率 f_up）格子；R1 门限贯穿全表（ADR-0007 §4）', ...
    'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', [0.25 0.25 0.25]);
title('慢数据链的残差预算链与实跑复核路径（R1 = π/8）');
exportgraphics(gcf, fullfile(out_root, 't23_系统模型.png'));

%% 2. 回归断言与 S_q^num 复现（ADR-0006 §1）
R0 = inject_pose(g, prm_off);                                      % 无误差逐通道双程斜距 (N_m × N_v)
R_an = 2*sqrt((g.x_v(:).' - g.tgt(1)).^2 + (g.y_ill(:) - g.tgt(2)).^2 + g.tgt(3)^2);  % 解析无误差几何
assert(isequal(R0, R_an), 'inject_pose(on=false) 未返回解析无误差几何。');
fprintf('\n[回归] inject_pose(on=false) 逐位等于解析几何：PASS（%d × %d 通道）\n', size(R0, 1), size(R0, 2));

dq_s = [1e-3 1e-3 1e-3 1e-4 1e-4];                                 % 有限差分步长 (位置 m；姿态 rad)
S_dev = zeros(1, 5); S_max = zeros(1, 5);                          % 偏离均值投影、含公共项最大投影
for idx_q = 1:5
    dR = pose_offset_dR(g, R0, idx_q, dq_s(idx_q));                % 第 idx_q 参数静态偏置的逐通道路差变化
    S_dev(idx_q) = max(abs(dR(m0,:) - mean(dR(m0,:))))/dq_s(idx_q);  % 去阵列公共项的最坏投影
    S_max(idx_q) = max(abs(dR(m0,:)))/dq_s(idx_q);                 % 含公共项的最大投影（ADR-0006 §1 列头）
end
S_num = [S_dev(5) S_max(1) S_max(2) S_max(3)];                     % 与 ADR-0006 §1 同口径 [γ x_c y_c z_c]
param_name = {'gamma', 'x_c', 'y_c', 'z_c'};                       % 与 S_adr 同序的路径参数名
rep_mode = {'偏离均值', '最大投影', '最大投影', '最大投影'};       % 各项复现所选口径
rel_dev = (S_num - S_adr)./S_adr;                                  % 与 ADR 值的相对偏差
fprintf('\n=== S_q^num 复现（评估点 m0；对照 ADR-0006 §1 的 S_q 列）===\n');
fprintf('%-6s %13s %13s %13s %10s %11s\n', '参数', 'S_q^ADR', '偏离均值投影', '最大投影', '复现口径', '相对偏差');
for idx_q = 1:4
    idx5 = [5 1 2 3];                                              % 映射到五参数列序 [x_c y_c z_c α γ]
    fprintf('%-6s %13.6g %13.6g %13.6g %10s %10.2f%%\n', ...
        param_name{idx_q}, S_adr(idx_q), S_dev(idx5(idx_q)), S_max(idx5(idx_q)), rep_mode{idx_q}, 100*rel_dev(idx_q));
end
fprintf('注：γ 取「偏离阵列均值」口径；位置三项取含公共项的最大投影（ADR-0006 §1 列头）——\n');
fprintf('    x_c 的横向结构不可忽略（偏离均值 %.3e 远小于最大投影 %.3e），故 ADR 值 2.58e-3 是最大投影口径。\n', ...
    S_dev(1), S_max(1));
fprintf('    y_c 的 %.2f%% 是 ADR 值 %.3g（解析/取整单点）与实跑精确几何有限差分 %.4e 之差，非评估点依赖。\n', ...
    100*rel_dev(3), S_adr(3), S_num(3));
assert(all(abs(rel_dev) <= [1e-3 1e-2 5e-2 1e-3]), 'S_q^num 与 ADR-0006 §1 偏离超容限。');

%% 3. 姿态块逐格复核（4 档位 × 4 上送率，机动档 A = 1°、f = 1 Hz）
adr_gam = logical([0 0 0 1; 0 0 0 0; 0 0 0 0; 0 0 0 0]);           % ADR-0007 表 1 判定列（行 = 档位，列 = f_up）
fprintf('\n=== 姿态块（γ 主导；S_γ^eff = %.4f；预算 %.5f°）===\n', S_adr(1), rad2deg(bud_gam));
fprintf('%-8s %7s %10s %12s %12s %10s %5s %12s %5s %5s %12s %14s\n', ...
    '档位', 'f_up', 'ε(°)', 'gamdot*dt/2', 'Δq_res(°)', '预算(°)', 'ADR', 'Δφ/π8(m0)', '实跑', '一致', 'Δφ/π8(包络)', '实跑残差(°)');
ratio_gam = zeros(numel(eps_gam), numel(f_up_set));                % 实跑 Δφ 与 π/8 的比
ver_gam = false(size(ratio_gam));                                  % 实跑判定（Δφ ≤ π/8）
num_gam = false(size(ratio_gam));                                  % 解析判定（Δq_res ≤ 预算，复算对照）
env_gam = zeros(size(ratio_gam));                                  % 驻留包络旁证（max 覆盖全 m）
dq_gam_meas = zeros(size(ratio_gam));                              % 实跑残差（等效 Δq，°）= Δφ·λ/(2π)/S_γ^num
for idx_tier = 1:numel(eps_gam)
    for idx_up = 1:numel(f_up_set)
        q_zoh = gam_dot/f_up_set(idx_up)/2;                        % 零阶保持半间隔贡献 (°)
        q_res = eps_gam(idx_tier) + q_zoh;                         % 该格残差 Δq_res (°)
        [dphi_m0, dphi_env] = cell_dphi(g, R0, idx_gam, deg2rad(q_res), 'ramp', lambda_c, m0);
        ratio_gam(idx_tier, idx_up) = dphi_m0/phi_R1;
        env_gam(idx_tier, idx_up) = dphi_env/phi_R1;
        ver_gam(idx_tier, idx_up) = dphi_m0 <= phi_R1;             % 实跑判定
        num_gam(idx_tier, idx_up) = q_res <= rad2deg(bud_gam);     % 解析判定（复算对照）
        dq_gam_meas(idx_tier, idx_up) = rad2deg(dphi_m0*lambda_c/(2*pi)/S_num(1));  % 实跑残差（等效 Δq，°）
        fprintf('%-8s %7d %10.5f %12.5f %12.5f %10.5f %5s %12.3f %5s %5s %12.3f %14.5f\n', ...
            tier_name{idx_tier}, f_up_set(idx_up), eps_gam(idx_tier), q_zoh, q_res, rad2deg(bud_gam), ...
            mark_str(adr_gam(idx_tier,idx_up)), ratio_gam(idx_tier,idx_up), mark_str(ver_gam(idx_tier,idx_up)), ...
            match_str(ver_gam(idx_tier,idx_up) == adr_gam(idx_tier,idx_up)), env_gam(idx_tier,idx_up), ...
            dq_gam_meas(idx_tier,idx_up));
    end
end
assert(isequal(ver_gam, num_gam), '解析判定与实跑判定在姿态块不自洽。');
assert(isequal(ver_gam, adr_gam), '姿态块实跑判定与 ADR-0007 表 1 不一致。');
fprintf('导航级机动档达标需 f_up ≥ %.0f Hz；振动档（A = 0.05°、f = 100 Hz，gamdot = %.1f °/s）ZOH 项单独需 f_up ≥ %.0f Hz。\n', ...
    gam_dot/(2*(rad2deg(bud_gam) - eps_gam(1))), gam_dot_vib, gam_dot_vib/(2*rad2deg(bud_gam)));

% 振动档旁证：以最紧的导航级为例，4 个上送率全超限（更大 ε 只会更差 ⇒ 全表 ✗）
fprintf('\n--- 振动档旁证（A = 0.05°、f = 100 Hz，ε = 导航级 %.4f°）---\n', eps_gam(1));
fprintf('%-8s %7s %12s %12s %5s\n', '档位', 'f_up', 'gamdot*dt/2', 'Δq_res(°)', '实跑');
for idx_up = 1:numel(f_up_set)
    q_zoh = gam_dot_vib/f_up_set(idx_up)/2;
    q_res = eps_gam(1) + q_zoh;
    dphi_m0 = cell_dphi(g, R0, idx_gam, deg2rad(q_res), 'ramp', lambda_c, m0);
    fprintf('%-8s %7d %12.5f %12.5f %5s（Δφ/π8 = %.1f）\n', ...
        '导航级(振)', f_up_set(idx_up), q_zoh, q_res, mark_str(dphi_m0 <= phi_R1), dphi_m0/phi_R1);
    assert(dphi_m0 > phi_R1, '振动档旁证在扫描范围内出现达标格，与 ADR-0007 表 1 注记矛盾。');
end

%% 4. 位置块逐格复核（3 分量 × 4 上送率，RTK ε = 0.03 m、q̇ = 3.1416 m/s）
adr_pos = logical([0 0 1 1; 0 1 1 1; 0 0 0 0]);                    % ADR-0007 表 2 判定列（行 = 分量，列 = f_up）
fprintf('\n=== 位置块（RTK ε = %.2f m；qdot = %.4f m/s）===\n', eps_pos, pos_dot);
fprintf('%-6s %7s %10s %12s %12s %12s %5s %12s %5s %5s %12s %14s\n', ...
    '分量', 'f_up', 'ε(m)', 'qdot*dt/2', 'Δq_res(m)', '预算(m)', 'ADR', 'Δφ/π8(m0)', '实跑', '一致', 'Δφ/π8(包络)', '实跑残差(m)');
ratio_pos = zeros(numel(idx_pos), numel(f_up_set));                % 实跑 Δφ 与 π/8 的比
ver_pos = false(size(ratio_pos));                                  % 实跑判定（Δφ ≤ π/8）
num_pos = false(size(ratio_pos));                                  % 解析判定（Δq_res ≤ 预算，复算对照）
env_pos = zeros(size(ratio_pos));                                  % 驻留包络旁证（max 覆盖全 m）
dq_pos_meas = zeros(size(ratio_pos));                              % 实跑残差（等效 Δq，m）
for idx_comp = 1:numel(idx_pos)
    for idx_up = 1:numel(f_up_set)
        q_zoh = pos_dot/f_up_set(idx_up)/2;                        % 零阶保持半间隔贡献 (m)
        q_res = eps_pos + q_zoh;                                   % 该格残差 Δq_res (m)
        [dphi_m0, dphi_env] = cell_dphi(g, R0, idx_pos(idx_comp), q_res, 'common', lambda_c, m0);
        ratio_pos(idx_comp, idx_up) = dphi_m0/phi_R1;
        env_pos(idx_comp, idx_up) = dphi_env/phi_R1;
        ver_pos(idx_comp, idx_up) = dphi_m0 <= phi_R1;
        num_pos(idx_comp, idx_up) = q_res <= bud_pos(idx_comp);
        dq_pos_meas(idx_comp, idx_up) = dphi_m0*lambda_c/(2*pi)/S_num(1+idx_comp);  % 实跑残差（等效 Δq，m）
        fprintf('%-6s %7d %10.4f %12.6f %12.6f %12.6f %5s %12.3f %5s %5s %12.3f %14.6f\n', ...
            pos_name{idx_comp}, f_up_set(idx_up), eps_pos, q_zoh, q_res, bud_pos(idx_comp), ...
            mark_str(adr_pos(idx_comp,idx_up)), ratio_pos(idx_comp,idx_up), mark_str(ver_pos(idx_comp,idx_up)), ...
            match_str(ver_pos(idx_comp,idx_up) == adr_pos(idx_comp,idx_up)), env_pos(idx_comp,idx_up), ...
            dq_pos_meas(idx_comp,idx_up));
    end
end
assert(isequal(ver_pos, num_pos), '解析判定与实跑判定在位置块不自洽。');
assert(isequal(ver_pos, adr_pos), '位置块实跑判定与 ADR-0007 表 2 不一致。');
fprintf('z_c 预算 %.4f mm，最小残差 %.3f mm（差 %.0f×）→ 表 2 单列「须窗口校正」成立。\n', ...
    bud_pos(3)*1e3, (eps_pos + pos_dot/1000/2)*1e3, (eps_pos + pos_dot/1000/2)/bud_pos(3));

%% 5. 对齐统计、结果图与导出
n_cell = numel(ver_gam) + numel(ver_pos);                          % 姿态块 + 位置块格数（不含振动旁证）
n_hit = sum(ver_gam(:) == adr_gam(:)) + sum(ver_pos(:) == adr_pos(:));  % 与 ADR 判定列一致的格数
fprintf('\n=== 对齐统计（ADR-0007 判定列 vs 实跑判定）===\n');
fprintf('姿态块 %d 格 + 位置块 %d 格 = %d 格；一致 %d 格，不一致 %d 格。\n', ...
    numel(ver_gam), numel(ver_pos), n_cell, n_hit, n_cell - n_hit);
dR_y = pose_offset_dR(g, R0, 2, 1e-3);                             % y_c 单位偏置，供评估点依赖注
S_y_m0 = abs(mean(dR_y(m0,:)))/1e-3;                               % 评估点 m0（y = 0）的 S_y^eff
S_y_env = max(abs(mean(dR_y, 2)))/1e-3;                            % 驻留包络（最坏沿航迹点）的 S_y^eff
fprintf('口径旁证：位置块 y_c 判定强依赖评估点 —— m0（y = 0）S_y^eff ≈ %.3e，驻留包络 ≈ %.3e（%.0f×）。\n', ...
    S_y_m0, S_y_env, S_y_env/S_y_m0);
assert(n_hit == n_cell, '复核未与 ADR-0007 判定列全格对齐。');

% 绘图：实跑 Δφ/π8 随上送率（对数纵轴，门限 = 1）
figure('Name', '指标分配复核：残余相位 / R1 门限', 'Color', 'w', 'Position', [80 80 900 420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile;
for idx_tier = 1:numel(eps_gam)
    semilogy(f_up_set, ratio_gam(idx_tier, :), 'o-', 'LineWidth', 1.4, 'MarkerFaceColor', 'auto'); hold on;
end
yline(1, 'r--', 'R1 = π/8'); grid on; set(gca, 'XScale', 'log');
xlabel('上送率 f_up (Hz)'); ylabel('实跑 Δφ / (π/8)（m0 点）');
title('姿态块：4 档位 × 4 上送率'); legend(tier_name, 'Location', 'northeast');
nexttile;
for idx_comp = 1:numel(idx_pos)
    semilogy(f_up_set, ratio_pos(idx_comp, :), 's-', 'LineWidth', 1.4, 'MarkerFaceColor', 'auto'); hold on;
end
yline(1, 'r--', 'R1 = π/8'); grid on; set(gca, 'XScale', 'log');
xlabel('上送率 f_up (Hz)'); ylabel('实跑 Δφ / (π/8)（m0 点）');
title('位置块：3 分量 × 4 上送率'); legend(pos_name, 'Location', 'northeast');
exportgraphics(gcf, fullfile(out_root, 't23_分配复核.png'));

S_num_tbl = {param_name{1}, S_adr(1), S_dev(5), S_max(5), S_num(1); ...   % S_q^ADR / S_q^num 对照表（γ x_c y_c z_c）
    param_name{2}, S_adr(2), S_dev(1), S_max(1), S_num(2); ...
    param_name{3}, S_adr(3), S_dev(2), S_max(2), S_num(3); ...
    param_name{4}, S_adr(4), S_dev(3), S_max(3), S_num(4)};
save(fullfile(out_root, 't23_指标分配复核.mat'), 'S_num_tbl', 'S_adr', 'S_num', 'bud_gam', 'bud_pos', ...
    'ratio_gam', 'ver_gam', 'num_gam', 'env_gam', 'dq_gam_meas', 'ratio_pos', 'ver_pos', 'num_pos', 'env_pos', ...
    'dq_pos_meas', 'adr_gam', 'adr_pos', 'f_up_set', 'eps_gam', 'tier_name', 'pos_name', 'gam_dot', 'gam_dot_vib', ...
    'pos_dot', 'eps_pos', 'm0', 'lambda_c', 'phi_R1', 'dR_R1', 'cid_gam', 'cid_pos', 'n_hit', 'n_cell', 't_script');
fprintf('结果：%s\n', fullfile(out_root, 't23_指标分配复核.mat'));
fprintf('总耗时 %.1f s。\n', toc(t_script));

%% ============================ 局部函数 ============================
function dR = pose_offset_dR(g, R0, idx_q, dq)
%POSE_OFFSET_DR 把第 idx_q 个刚体参数的静态偏置 dq 注入，返回逐通道双程路差变化 ΔR = R_pc − R0。
%   q_f = 0 且 q_ph = π/2 ⇒ q(t) ≡ A，即纯静态偏置（复用 src/inject_pose.m，不新造机制）。
prm = struct('on', true, 'mode', 'sine', 'q_amp', zeros(5, 1), 'q_f', zeros(5, 1), 'q_ph', pi/2*ones(5, 1));
prm.q_amp(idx_q) = dq;
dR = inject_pose(g, prm) - R0;
end

function [dphi_m0, dphi_env] = cell_dphi(g, R0, idx_q, dq, mode, lambda_c, m0)
%CELL_DPHI 把第 idx_q 个刚体参数的静态偏置 dq 注入，返回该格双程相位（评估点 m0 与驻留包络）。
%   mode = 'ramp'（γ 口径）  ：去阵列公共项的跨航迹斜坡最坏投影 max_v|ΔR − mean_v ΔR|（ADR-0006 §2）；
%   mode = 'common'（位置口径）：阵列公共项 |mean_v ΔR|。
%   dphi_m0  = (2π/λ)·proj{ΔR(m0,·)}；dphi_env = (2π/λ)·proj 沿 m 的驻留包络。
%   复用 src/inject_pose.m（q_f = 0、q_ph = π/2 ⇒ q ≡ A），与 pose_offset_dR 同一注入机制。
prm = struct('on', true, 'mode', 'sine', 'q_amp', zeros(5, 1), 'q_f', zeros(5, 1), 'q_ph', pi/2*ones(5, 1));
prm.q_amp(idx_q) = dq;
dR = inject_pose(g, prm) - R0;
switch mode
    case 'ramp'                                                    % γ：跨航迹斜坡（去阵列公共项）
        dphi_m0  = (2*pi/lambda_c)*max(abs(dR(m0,:) - mean(dR(m0,:))));
        dphi_env = (2*pi/lambda_c)*max(max(abs(dR - mean(dR, 2))));
    case 'common'                                                  % 位置：阵列公共项
        dphi_m0  = (2*pi/lambda_c)*abs(mean(dR(m0,:)));
        dphi_env = (2*pi/lambda_c)*max(abs(mean(dR, 2)));
    otherwise
        error('cell_dphi:mode', '未知 mode = %s', mode);
end
end

function dbox(x, y, w, h, lines, fc)
%DBOX 画一个带文字的圆角方框（关系图用，x/y 为左下角，数据坐标 0–100）。
rectangle('Position', [x y w h], 'Curvature', 0.18, 'FaceColor', fc, 'EdgeColor', [0.30 0.30 0.30]);
text(x + w/2, y + h/2, lines, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'FontSize', 9);
end

function s = mark_str(flag)
%MARK_STR 判定符号（控制台 ASCII 版：V = 达标，X = 超限）。
if flag; s = 'V'; else; s = 'X'; end
end

function s = match_str(flag)
%MATCH_STR 一致性符号（控制台 ASCII 版：= 一致，! 不一致）。
if flag; s = '='; else; s = '!'; end
end
