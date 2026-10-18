%% 原型 #18：低阶窗口校正的保真度（每窗 1–2 个参数够不够保住粗图）
%  wayfinder ticket #18（地图 #1 子票）；上游 docs/adr/0001 ~ 0007 不重开。
%  问题（ADR-0004 §3）：机上「每窗 1–2 个参数（常数 + 线性）」的相位校正够不够保住粗图？
%  判据（ADR-0004 §4）：扫 γ̇，免补偿裂化点 ≈ 0.080 °/s；低阶校正把它推右多少 = 保真度。
%  数据入口：output/simulation_output_matlab_v4/inject/<case_id>.mat（S_data + R_pc + g，ADR-0005）。
%  口径：λ/16 = 0.200 mm 双程路差，π/8 = 双程相位（ADR-0001）；本票 = 保真度，#17 = 算力。
%
%  三个量：
%   ① 相位残差 e_res = e − ê（逐窗低阶拟合）—— 档位梯：{常数, 沿航迹线性, 跨航迹线性, 交叉}
%   ② 粗图指标（非聚焦方位窗和 L_e + 阵列压缩）：定位误差 / −3 dB 宽 / 与「全长建模」相关
%   ③ 塌陷判据：γ̇ 扫描 + 纯二次相位 Q 扫描 → 粗图裂化点，定「多大算塌」（π/8 还是 π/2）
%
%  运行：cd('<项目根>/src'); proto_t18_loworder_fidelity

clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
t_script = tic;                              % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
dir_inj = fullfile(out_root, 'inject');

%% 1. 参数与系统模型图
cases = {'mob_gam1deg_f1Hz', 'mob_pos05m_f1Hz', 'vib_gam005deg_f100', 'worst_allmix_f1Hz'};
W_scan = [1 2 4];                            % 窗长扫描 (m)，W = L_e = √(Rλ) 为设计点
tiers = {'N', 'C', 'C+Lt', 'C+Lx', 'C+Lt+Lx', 'C+Lt+Lx+Ltx', 'Q'};
basis = {[], [1], [1 2], [1 3], [1 2 3], [1 2 3 4], [1 2 3 4 5 6]};  % 档位基函数编号
% 基函数编号：1=常数，2=沿航迹(慢时间)线性 τ，3=跨航迹线性 ξ，4=τξ，5=τ²，6=τ²ξ

probe = load(fullfile(dir_inj, [cases{1} '.mat']), 'g');
g0 = probe.g; clear probe
lam = g0.lambda_c; k_c = g0.k_c; R_ref = g0.R_ref; x_t = g0.tgt(1); y_t = g0.tgt(2); z_t = g0.tgt(3);
L_e = g0.L_e; v_a = g0.v_a; H_p = g0.H_p; L_illum = g0.L_illum; T_win = L_e/v_a;
fprintf('=== ticket #18：低阶窗口校正的保真度 ===\n');
fprintf('λ = %.4f mm，R = %.0f m，L_e = %.3f m，T_win = %.1f ms（%d 快照）\n', ...
    lam*1e3, R_ref, L_e, 1e3*T_win, round(L_e/g0.dy_snap));

% 绘图：AMCS 三维系统模型（示意，目标横向偏移放大）
p_tgt = [x_t, y_t, z_t]; K_zoom = 3;         % 目标横向偏移放大倍数（示意）
figure('Name', 'AMCS 三维系统模型（窗口校正保真度）', 'Color', 'w', 'Position', [80 80 900 620]);
hold on;
patch([-60 60 60 -60], [-L_illum/2 -L_illum/2 L_illum/2 L_illum/2], H_p*[1 1 1 1], ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none');
plot3([0 0], [-L_illum/2 L_illum/2], [0 0], '-', 'Color', [0.10 0.35 0.70], 'LineWidth', 1.8);
quiver3(0, L_illum/5, 0, 0, L_illum/9, 0, 0, 'Color', [0.10 0.35 0.70], 'LineWidth', 2, 'MaxHeadSize', 0.8);
Lico = 10;                                   % 飞机图标长度 (m，放大显示)
Vj = [-1 0 0; 1 0 0; -0.2 1.4 0; -0.2 -1.4 0; -1.6 0 0; -1.6 0.7 0; -1.6 -0.7 0]*Lico;
patch('Vertices', Vj, 'Faces', [1 2 3; 1 2 4; 5 6 7], 'FaceColor', [0.20 0.35 0.50], 'EdgeColor', [0.1 0.15 0.2]);
plot3(p_tgt(1)*K_zoom, p_tgt(2)*K_zoom, p_tgt(3), 'p', 'MarkerSize', 16, 'MarkerFaceColor', [0.90 0.25 0.15], 'MarkerEdgeColor', 'k');
plot3([0 p_tgt(1)*K_zoom], [0 p_tgt(2)*K_zoom], [0 p_tgt(3)], '-', 'Color', [0.85 0.25 0.15], 'LineWidth', 1.6);
plot3([0 0], [0 0], [0 H_p], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3([0 p_tgt(1)*K_zoom], [0 p_tgt(2)*K_zoom], [0 0], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3([0 0], y_t*K_zoom + [-L_e/2 L_e/2], [0 0], '-', 'Color', [0.60 0.20 0.65], 'LineWidth', 4.0);
text(0, L_illum/4, 700, '航向 v_a'); text(p_tgt(1)*K_zoom+8, p_tgt(2)*K_zoom, p_tgt(3), '目标（横向放大）');
text(0, L_illum/8, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
xlabel('x：跨航迹 / 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)'); zlabel('z：距离向 / 斜距 (m)');
title('AMCS 系统模型：4 m 窗口（紫）＝压缩旋钮 × 运动相干长度'); view(35, 44); grid on; box on;
axis([-30 30 -L_illum/2 L_illum/2 0 H_p]); set(gca, 'ZDir', 'reverse');
exportgraphics(gcf, fullfile(out_root, 't18_系统模型.png'));

%% 2. 相位残差扫描：逐窗低阶拟合后剩下什么（从各算例 R_pc 取真值）
fprintf('\n=== 2. 相位残差扫描（逐窗最小二乘拟合 e，单位 rad；目标窗 = 含目标的窗）===\n');
fprintf('%-20s %4s %-14s %12s %12s %10s\n', 'case', 'W', 'tier', 'peak(全驻留)', 'peak(目标窗)', 'rms');
phase_tbl = cell(0, 6);
for c = 1:numel(cases)
    [g, ~, e] = load_case(dir_inj, cases{c});
    lam_c = g.lambda_c; xv = g.x_v(:).'; xi = xv - mean(xv);
    t = g.y_ill(:)/g.v_a; [~, m_t] = min(abs(g.y_ill - g.tgt(2)));
    phi = (2*pi/lam_c)*e;
    for W = W_scan
        nw = 2*round((W/2)/g.dy_snap) + 1; half = (nw-1)/2;
        centers = (1+half):nw:(size(e,1)-half);
        for ti = 1:numel(tiers)
            pk_all = 0; rms_acc = 0; n_acc = 0; pk_tgt = 0;
            for cc = centers
                mm = cc + (-half:half);
                eh = tier_fit(e(mm,:), t(mm)-t(cc), xi, basis{ti});
                r = phi(mm,:) - (2*pi/lam_c)*eh;
                pk_all = max(pk_all, max(abs(r(:))));
                rms_acc = rms_acc + sum(r(:).^2); n_acc = n_acc + numel(r);
                if abs(cc - m_t) <= half; pk_tgt = max(pk_tgt, max(abs(r(:)))); end
            end
            rms = sqrt(rms_acc/n_acc);
            fprintf('%-20s %4.0f %-14s %12.3f %12.3f %10.4f\n', cases{c}, W, tiers{ti}, pk_all, pk_tgt, rms);
            phase_tbl(end+1, :) = {cases{c}, W, tiers{ti}, pk_all, pk_tgt, rms}; %#ok<SAGROW>
        end
    end
end

%% 3. 粗图指标：非聚焦方位窗和（L_e）× 阵列压缩，逐窗校正
fprintf('\n=== 3. 粗图指标（W = L_e = %.2f m；参考 = 全长建模 full）===\n', L_e);
fprintf('%-20s %-14s %8s %8s %8s %8s %7s\n', 'case', 'tier', 'Δx(m)', 'Δy(m)', 'wx(m)', 'wy(m)', 'corr');
img_tbl = cell(0, 7);
for c = 1:numel(cases)
    [g, R_pc0, e] = load_case(dir_inj, cases{c});
    [Iref, x_3, y_c] = coarse_image(g, R_pc0, e, [], true, 1, dir_inj, cases{c});
    mets = coarse_metrics(Iref, g, x_3, y_c);
    fprintf('%-20s %-14s %8.3f %8.3f %8.3f %8.3f %7.3f\n', cases{c}, 'full', ...
        mets.dx, mets.dy, mets.wx, mets.wy, 1);
    img_tbl(end+1, :) = {cases{c}, 'full', mets.dx, mets.dy, mets.wx, mets.wy, 1}; %#ok<SAGROW>
    for ti = 1:numel(tiers)
        [I, ~, ~] = coarse_image(g, R_pc0, e, basis{ti}, false, 1, dir_inj, cases{c});
        mt = coarse_metrics(I, g, x_3, y_c);
        corr = abs(Iref(:)'*I(:))/(norm(Iref(:))*norm(I(:)) + eps);
        fprintf('%-20s %-14s %8.3f %8.3f %8.3f %8.3f %7.3f\n', cases{c}, tiers{ti}, ...
            mt.dx, mt.dy, mt.wx, mt.wy, corr);
        img_tbl(end+1, :) = {cases{c}, tiers{ti}, mt.dx, mt.dy, mt.wx, mt.wy, corr}; %#ok<SAGROW>
    end
end

%% 3b. γ̇ 扫描：低阶校正把粗图裂化点推右多少（判据来自 ADR-0004 §4）
fprintf('\n=== 3b. γ 算例的 γ̇ 扫描（corr = 与无误差参考的复相关；γ̇ = s·6.283 °/s）===\n');
svals = [0.01 0.02 0.05 0.1 0.2 0.5 1 2];
sweep_tbl = rate_sweep(dir_inj, 'mob_gam1deg_f1Hz', tiers, basis, svals);

% 绘图：γ̇ 扫描（corr vs γ̇）——低阶校正把裂化点推右多少
figure('Name', 'γ̇ 扫描：低阶校正的保真度边界', 'Color', 'w', 'Position', [80 80 720 460]);
semilogx(svals*6.283, sweep_tbl{:,:}', 'o-', 'LineWidth', 1.4, 'MarkerSize', 5); hold on;
xline(0.0797, 'r--', '免补偿真值门限 0.080 °/s', 'LabelOrientation', 'horizontal');
xline(6.283, 'k:', '包络 6.28 °/s'); yline(0.5, 'Color', [0.5 0.5 0.5], 'LineStyle', '--', 'Label', 'corr = 0.5');
xlabel('dγ/dt (°/s)'); ylabel('粗图与无误差参考的复相关'); grid on; legend(tiers, 'Location', 'southwest');
title('粗图保真度边界：1 参数≈无校正；2 参数需含跨航迹线性');
exportgraphics(gcf, fullfile(out_root, 't18_γdot扫描.png'));

%% 4. 塌陷判据：粗图方位剖面 + 纯二次相位 Q（边缘相位）
fprintf('\n=== 4. 塌陷判据：粗图方位剖面 + 纯二次相位 Q（边缘相位；参考 Q=0）===\n');
nw = 2*round((L_e/2)/g0.dy_snap) + 1; half = (nw-1)/2;
[~, m_t] = min(abs(g0.y_ill - y_t));
b0 = hann_local(nw); b0 = b0/sum(b0);
centers = m_t + (-120:4:120); yq = g0.y_ill(centers);
Qlist = [0 pi/16 pi/8 pi/4 pi/2 3*pi/4 pi 1.25*pi 1.5*pi];
fprintf('%8s %8s %8s %8s %8s\n', 'Q(rad)', 'Q/pi', 'wy(m)', 'PSLR(dB)', 'peak');
thr_tbl = cell(0, 5);
for Q = Qlist
    Iy = zeros(size(centers));
    for cc = 1:numel(centers)
        mm = (centers(cc) + (-half:half)).';
        dR0 = sqrt((y_t - g0.y_ill(mm)).^2 + x_t^2 + z_t^2) - R_ref;
        nn = (2*(mm - centers(cc))/(nw-1)).^2;
        Iy(cc) = abs(sum(b0 .* exp(1i*Q*nn) .* exp(-1i*2*k_c*dR0)));
    end
    [w3, pslr] = prof_metrics(Iy, yq);
    fprintf('%8.3f %8.4f %8.4f %8.2f %8.4f\n', Q, Q/pi, w3, pslr, max(Iy));
    thr_tbl(end+1, :) = {Q, Q/pi, w3, pslr, max(Iy)}; %#ok<SAGROW>
end

% 绘图：纯二次相位的粗图退化曲线
figure('Name', '纯二次相位 → 粗图退化', 'Color', 'w', 'Position', [80 80 720 420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot([thr_tbl{:,1}]/pi, [thr_tbl{:,3}], 'o-', 'LineWidth', 1.4); grid on;
xline(0.5, 'r--', 'π/2'); xline(0.125, 'b:', 'π/8'); xlabel('二次相位 Q / π (边缘)'); ylabel('粗图方位 −3 dB 宽 (m)');
nexttile; plot([thr_tbl{:,1}]/pi, [thr_tbl{:,5}], 's-', 'LineWidth', 1.4); grid on;
xline(0.5, 'r--', 'π/2'); xlabel('二次相位 Q / π (边缘)'); ylabel('粗图峰值（归一）');
exportgraphics(gcf, fullfile(out_root, 't18_二次相位退化.png'));

%% 5. 位置 / 振动档的同量换算
fprintf('\n=== 5. 位置 / 振动档换算（曲线底 Δq_floor ≈ A(2πfT)²/12；相位 = (2π/λ)S^effΔq_floor）===\n');
S_eff = struct('gam', 1.4975, 'z', 2.0);
conv_tbl = {
    '姿态机动 γ (1°,1Hz)',      deg2rad(1),    1,   'gam'; ...
    '位置机动 z_c (0.5m,1Hz)',  0.5,           1,   'z'; ...
    '姿态振动 γ (0.05°,100Hz)', deg2rad(0.05), 100, 'gam'; ...
    '位置振动 z_c (1mm,100Hz)', 1e-3,          100, 'z'; ...
    };
for k = 1:size(conv_tbl,1)
    Aq = conv_tbl{k,2}; ff = conv_tbl{k,3}; key = conv_tbl{k,4};
    if ff*T_win < 0.5
        dq = Aq*(2*pi*ff*T_win)^2/12;        % 小 fT：曲线底
    else
        dq = Aq*1.0;                          % 大 fT：窗内多周期，线性拟合不适用（取满幅）
    end
    dphi = (2*pi/lam)*S_eff.(key)*dq;
    fprintf('%-24s Δq_floor=%10.3e  Δφ=%8.3f rad (%6.3f pi)  %s\n', conv_tbl{k,1}, dq, dphi, dphi/pi, ...
        ternary(dphi <= pi/2, '≤π/2', '>π/2'));
end

%% 6. 导出
save(fullfile(out_root, 't18_低阶校正保真度.mat'), 'phase_tbl', 'img_tbl', 'sweep_tbl', 'thr_tbl', 'conv_tbl', 'W_scan', 'tiers');
fprintf('\n总耗时 %.1f s。结果：%s\n', toc(t_script), fullfile(out_root, 't18_低阶校正保真度.mat'));

%% ============================ 局部函数 ============================
function [g, R_pc0, e] = load_case(dir_inj, cid)
%LOAD_CASE 取算例注入契约：g、无误差逐通道双程斜距 R_pc0、误差场 e = R_pc − R_pc0。
S = load(fullfile(dir_inj, [cid '.mat']), 'g', 'R_pc');
g = S.g;
R_pc0 = 2*sqrt((g.x_v(:).' - g.tgt(1)).^2 + (g.y_ill(:) - g.tgt(2)).^2 + g.tgt(3)^2);
e = double(S.R_pc) - R_pc0;
end

function eh = tier_fit(P, tau, xi, bid)
%TIER_FIT 窗口内最小二乘拟合误差场 P(n×Nv)：基 {1, τ, ξ, τξ, τ², τ²ξ}。
n = size(P, 1); Nv = numel(xi); tau = tau(:);
if isempty(bid); eh = zeros(n, Nv); return; end
A = ones(n*Nv, numel(bid));
for jj = 1:numel(bid)
    switch bid(jj)
        case 1; A(:, jj) = 1;
        case 2; A(:, jj) = reshape(tau*ones(1, Nv), [], 1);
        case 3; A(:, jj) = reshape(ones(n, 1)*xi, [], 1);
        case 4; A(:, jj) = reshape(tau*ones(1, Nv).*(ones(n, 1)*xi), [], 1);
        case 5; A(:, jj) = reshape((tau.^2)*ones(1, Nv), [], 1);
        case 6; A(:, jj) = reshape((tau.^2)*ones(1, Nv).*(ones(n, 1)*xi), [], 1);
    end
end
cf = A \ reshape(P, [], 1);
eh = reshape(A*cf, n, Nv);
end

function Iref = ideal_coarse(g, R_pc0, Sdat, gt, centers, x_3, w_x, E, b, nw, e_bar)
%IDEAL_COARSE 无误差参考粗图（全长建模 at e = 0）：去掉数据中的共同误差相位。
half = (nw-1)/2; Iref = zeros(numel(x_3), numel(centers));
for cc = 1:numel(centers)
    mm = centers(cc) + (-half:half);
    Rdev = R_pc0(mm, :) - mean(R_pc0(mm, :), 2);
    A_eff = E * (w_x .* exp(-1i*g.k_c*Rdev)).';
    Iref(:, cc) = A_eff * (b .* Sdat.S(mm, gt) .* exp(1i*g.k_c*e_bar(mm)));
end
end

function [I, x_3, y_c] = coarse_image(g, R_pc0, e, bid, usefull, s, dir_inj, cid)
%COARSE_IMAGE 机上粗图：非聚焦方位窗和（L_e）× 阵列压缩；逐输出位置做窗内低阶校正。
%   bid=[] 且 usefull=false → 不校正；usefull=true → 全长建模；s = 误差缩放（γ̇ 扫描）。
S = load(fullfile(dir_inj, [cid '.mat']), 'S', 'g');
Sdat = S.S; clear S
k_c = g.k_c; xv = g.x_v(:).'; x_t = g.tgt(1); y_t = g.tgt(2); z_t = g.tgt(3);
xi = xv - mean(xv); e_bar = mean(e, 2);
nw = 2*round((g.L_e/2)/g.dy_snap) + 1; half = (nw-1)/2;
t = g.y_ill(:)/g.v_a; [~, m_t] = min(abs(g.y_ill - y_t));
centers = m_t + (-120:4:120);
x_3 = g.x_3; w_x = 0.5 - 0.5*cos(2*pi*(xv-min(xv))/(max(xv)-min(xv)));
E = exp(-1i*2*k_c*(x_3*xv./g.R_ref));
b = hann_local(nw); b = b/sum(b);
gt = round(((z_t-g.R_ref) - g.dR_gate(1))/g.dR_bin) + 1;
I = zeros(numel(x_3), numel(centers));
for cc = 1:numel(centers)
    mm = centers(cc) + (-half:half);
    if usefull
        eh = s*e(mm, :);
    else
        eh = s*tier_fit(e(mm, :), t(mm)-t(centers(cc)), xi, bid);
    end
    P = R_pc0(mm, :) + s*e(mm, :) - eh;
    Rdev = P - mean(P, 2);
    A_eff = E * (w_x .* exp(-1i*k_c*Rdev)).';            % 133 x n
    Sc = Sdat.S(mm, gt) .* exp(1i*k_c*((1-s)*e_bar(mm) + mean(eh, 2)));  % 共同项校正
    I(:, cc) = A_eff * (b .* Sc);
end
y_c = g.y_ill(centers);
end

function tbl = rate_sweep(dir_inj, cid, tiers, basis, svals)
%RATE_SWEEP 对单个算例扫 γ̇ 缩放 s，返回各档位与无误差参考的复相关。
[g, R_pc0, e] = load_case(dir_inj, cid);
S = load(fullfile(dir_inj, [cid '.mat']), 'S'); Sdat = S.S; clear S
k_c = g.k_c; xv = g.x_v(:).'; x_t = g.tgt(1); y_t = g.tgt(2); z_t = g.tgt(3);
xi = xv - mean(xv); e_bar = mean(e, 2);
nw = 2*round((g.L_e/2)/g.dy_snap) + 1; half = (nw-1)/2;
t = g.y_ill(:)/g.v_a; [~, m_t] = min(abs(g.y_ill - y_t));
centers = m_t + (-120:4:120); x_3 = g.x_3;
w_x = 0.5 - 0.5*cos(2*pi*(xv-min(xv))/(max(xv)-min(xv)));
E = exp(-1i*2*k_c*(x_3*xv./g.R_ref)); b = hann_local(nw); b = b/sum(b);
gt = round(((z_t-g.R_ref) - g.dR_gate(1))/g.dR_bin) + 1;
Iref = ideal_coarse(g, R_pc0, Sdat, gt, centers, x_3, w_x, E, b, nw, e_bar);
EH = cell(numel(tiers), numel(centers));
for cc = 1:numel(centers)
    mm = centers(cc) + (-half:half);
    for ti = 1:numel(tiers)
        EH{ti, cc} = tier_fit(e(mm,:), t(mm)-t(centers(cc)), xi, basis{ti});
    end
end
corr = zeros(numel(tiers), numel(svals));
for ti = 1:numel(tiers)
    for si = 1:numel(svals)
        s = svals(si); I = zeros(numel(x_3), numel(centers));
        for cc = 1:numel(centers)
            mm = centers(cc) + (-half:half);
            eh = s*EH{ti, cc};
            P = R_pc0(mm, :) + s*e(mm, :) - eh;
            Rdev = P - mean(P, 2);
            A_eff = E * (w_x .* exp(-1i*k_c*Rdev)).';
            Sc = Sdat.S(mm, gt) .* exp(1i*k_c*((1-s)*e_bar(mm) + mean(eh, 2)));
            I(:, cc) = A_eff * (b .* Sc);
        end
        corr(ti, si) = abs(Iref(:)'*I(:))/(norm(Iref(:))*norm(I(:)) + eps);
    end
end
fprintf('%-14s', 'tier'); fprintf('%9.3f', svals*6.283); fprintf('   (deg/s)\n');
for ti = 1:numel(tiers)
    fprintf('%-14s', tiers{ti}); fprintf('%9.3f', corr(ti, :)); fprintf('\n');
end
tbl = array2table(corr, 'VariableNames', compose('s_%g', svals), 'RowNames', tiers);
end

function m = coarse_metrics(I, g, x_3, y_c)
%COARSE_METRICS 粗图峰值定位误差、−3 dB 宽（峰处两剖面）。
a = abs(I); [~, li] = max(a(:)); [rx, ry] = ind2sub(size(a), li);
m.dx = x_3(rx) - g.tgt(1); m.dy = y_c(ry) - g.tgt(2);
m.wx = width3(a(:, ry), x_3); m.wy = width3(a(rx, :), y_c);
end

function [w3, pslr] = prof_metrics(p, c)
%PROF_METRICS 一维剖面 −3 dB 宽与 PSLR（dB）。
p = abs(p(:)); c = c(:); [~, ip] = max(p); low = max(p)/2^(3/20);
il = ip; while il > 1 && p(il-1) >= low; il = il - 1; end
if il > 1; xl = c(il) + (low-p(il))*(c(il-1)-c(il))/(p(il-1)-p(il)); else; xl = c(1); end
ir = ip; while ir < numel(p) && p(ir+1) >= low; ir = ir + 1; end
if ir < numel(p); xr = c(ir) + (low-p(ir))*(c(ir+1)-c(ir))/(p(ir+1)-p(ir)); else; xr = c(end); end
w3 = xr - xl;
ml = false(size(p)); ml(il:ir) = true;
pslr = 20*log10(max(p(~ml))/p(ip));
end

function w = width3(p, c)
%WIDTH3 一维剖面 −3 dB 宽（两侧半功率交叉点线性插值）。
p = p(:); c = c(:); [~, ip] = max(p); low = max(p)/2^(3/20);
il = ip; while il > 1 && p(il-1) >= low; il = il - 1; end
if il > 1; xl = c(il) + (low-p(il))*(c(il-1)-c(il))/(p(il-1)-p(il)); else; xl = c(1); end
ir = ip; while ir < numel(p) && p(ir+1) >= low; ir = ir + 1; end
if ir < numel(p); xr = c(ir) + (low-p(ir))*(c(ir+1)-c(ir))/(p(ir+1)-p(ir)); else; xr = c(end); end
w = xr - xl;
end

function w = hann_local(n)
%HANN_LOCAL 对称 Hann 窗 (n×1)。
if n <= 1; w = ones(n, 1); else; w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1)); end
end

function s = ternary(cond, a, b); if cond; s = a; else; s = b; end; end
