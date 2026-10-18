%% 原型 #22：细图容差 R3 定界（地面细支路的残余相位容限）
%  上游定型见 docs/adr/0001 ~ 0007，本票不重开；#18 的 R2 测法是本票的测法样本。
%  问题：地面细支路（相干孔径 = 整段驻留 L_dw / T_dwell）的残余二次相位容限是多少？
%  测法：对既有算例（case_id）的细图加纯二次残余相位 Q，扫 Q，量细图退化，定「细图不散焦档」。
%  取数：output/simulation_output_matlab_v4/inject/<case_id>.mat（ADR-0005 §4 算例契约，不新造算例）。
%  口径：λ/16 = 0.200 mm 双程路差、π/8 双程相位（ADR-0001）；本票 = 保真度，不新开口径。
%
%  两条闭式（写成公式，代码按此）：
%    残余相位（相干孔径边缘双程相位 = Q）：φ_res(y) = Q·u²,  u = 2(y-y_t)/L_dw ∈ [-1,1]
%    细图（整段驻留相干匹配滤波）：p(y_g) = Σ_m s_az(y_m)·exp(1i·φ_res)·exp(1i·(2·2π/λ)·(√((y_m-y_g)²+R_0²)-R_0))
%
%  运行：cd('<项目根>/src'); proto_t22_fine_tolerance

clear; clc; close all;
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);
t_script = tic;                                               % 脚本纯计算计时 (s)
script_dir = fileparts(mfilename('fullpath'));
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
dir_inj = fullfile(out_root, 'inject');

%% 1. 取数与参数（既有算例契约，不新造算例）
cid = 'mob_gam1deg_f1Hz';                                    % 既有算例 id（姿态机动档）
S_c = load(fullfile(dir_inj, [cid '.mat']), 'g', 'R_pc');    % 算例契约：几何 g + 逐通道真值 R_pc
g = S_c.g;
lam = g.lambda_c; k_c = g.k_c;                                % 中心波长 (m)、中心波数 (rad/m)
y_ill = g.y_ill(:);                                           % 慢时刻方位位置 (m)，整段驻留
tgt = g.tgt(:); x_t = tgt(1); y_t = tgt(2); z_t = tgt(3);     % 目标 [跨航迹, 方位, 距离] (m)
R_0 = sqrt(x_t^2 + z_t^2);                                    % 目标零多普勒斜距 (m)
L_dw = numel(y_ill)*g.dy_snap;                                % 整段驻留长度 (m) = 细支路相干孔径
T_dw = L_dw/g.v_a;                                            % 整段驻留时长 (s)
y_rel = y_ill - y_t;                                          % 平台相对目标的方位坐标 (m)
fprintf('=== ticket #22：细图容差 R3 定界 ===\n');
fprintf('case_id = %s，λ = %.4f mm，R_0 = %.1f m，驻留 %.2f m / %.2f s（%d 快照）\n', ...
    cid, lam*1e3, R_0, L_dw, T_dw, numel(y_ill));
assert(numel(y_ill) == g.N_illum && abs(L_dw - g.L_illum) < 2*g.dy_snap, '驻留参数与算例不一致。');

%% 2. 系统模型图（AMCS 三维；目标横向偏移放大示意）
figure('Name', 'AMCS 三维系统模型（细图容差 R3）', 'Color', 'w', 'Position', [80 80 900 620]);
hold on;
patch([-60 60 60 -60], [-g.L_illum/2 -g.L_illum/2 g.L_illum/2 g.L_illum/2], g.H_p*[1 1 1 1], ...
    [0.85 0.91 0.85], 'FaceAlpha', 0.35, 'EdgeColor', 'none');
plot3([0 0], [-g.L_illum/2 g.L_illum/2], [0 0], '-', 'Color', [0.10 0.35 0.70], 'LineWidth', 1.8);
quiver3(0, g.L_illum/5, 0, 0, g.L_illum/9, 0, 0, 'Color', [0.10 0.35 0.70], 'LineWidth', 2, 'MaxHeadSize', 0.8);
Lico = 10;                                                    % 飞机图标长度 (m，放大显示)
Vj = [-1 0 0; 1 0 0; -0.2 1.4 0; -0.2 -1.4 0; -1.6 0 0; -1.6 0.7 0; -1.6 -0.7 0]*Lico;
patch('Vertices', Vj, 'Faces', [1 2 3; 1 2 4; 5 6 7], 'FaceColor', [0.20 0.35 0.50], 'EdgeColor', [0.1 0.15 0.2]);
K_zoom = 3;                                                   % 目标横向偏移放大倍数（示意）
plot3(x_t*K_zoom, y_t*K_zoom, z_t, 'p', 'MarkerSize', 16, 'MarkerFaceColor', [0.90 0.25 0.15], 'MarkerEdgeColor', 'k');
plot3([0 x_t*K_zoom], [0 y_t*K_zoom], [0 z_t], '-', 'Color', [0.85 0.25 0.15], 'LineWidth', 1.6);
plot3([0 0], [0 0], [0 g.H_p], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3([0 x_t*K_zoom], [0 y_t*K_zoom], [0 0], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2);
plot3([0 0], y_t*K_zoom + [-L_dw/2 L_dw/2], [0 0], '-', 'Color', [0.60 0.20 0.65], 'LineWidth', 4.0);
text(0, g.L_illum/4, 700, '航向 v_a'); text(x_t*K_zoom+8, y_t*K_zoom, z_t, '目标（横向放大）');
text(0, g.L_illum/8, g.H_p/2, sprintf('H_p = %.1f km', g.H_p/1e3));
text(0, y_t*K_zoom - L_dw/4, 400, '细支路相干长度 = 整段驻留 528.97 m');
xlabel('x：跨航迹 / 阵列 (m)'); ylabel('y：方位向 / 沿航迹 (m)'); zlabel('z：距离向 / 斜距 (m)');
title('AMCS 系统模型：细图对整段驻留相干（紫）＝ R3 的作用域'); view(35, 44); grid on; box on;
axis([-30 30 -g.L_illum/2 g.L_illum/2 0 g.H_p]); set(gca, 'ZDir', 'reverse');
exportgraphics(gcf, fullfile(out_root, 't22_系统模型.png'));

%% 3. 细图残余二次相位扫描（核心）
s_az = az_echo_1d(y_rel, R_0, k_c, g.D_az, lam);              % 无误差方位回波（单点，整段驻留）
y_g = (-0.5:0.001:0.5).';                                     % 细图输出网格 (m，相对目标)
u = 2*y_rel/L_dw;                                             % 归一化孔径坐标 [-1,1]
Q_pi = [0 0.0625 0.125 0.1875 0.25 0.375 0.5 0.625 0.75 1 1.25 1.5 2 2.5 3 4];  % 边缘残余相位 (π)
ref = bp_az(s_az, y_rel, y_g, R_0, k_c);                      % Q = 0 参考细图剖面
w3_0 = psf_width_pslr(y_g, ref);                              % Q=0 基准 −3 dB 宽 (m)
rho_th = 0.886*lam*R_0/(2*L_dw);                              % 整段驻留理论 −3 dB 宽 (m)
fprintf('\n=== 3. 细图残余二次相位扫描（Q = 相干孔径边缘双程相位）===\n');
fprintf('%8s %10s %10s %10s %10s\n', 'Q/π', 'w-3dB(m)', '增宽×', '峰值(dB)', 'PSLR(dB)');
scan_tbl = cell(0, 5);
for Qp = Q_pi
    Q = Qp*pi;                                                % 相干孔径边缘残余双程相位 (rad)
    p = bp_az(s_az.*exp(1i*Q*u.^2), y_rel, y_g, R_0, k_c);   % 细图剖面（整段驻留 BP）
    [w3, pslr] = psf_width_pslr(y_g, p);                      % −3 dB 宽 (m)、PSLR (dB)
    pk = 20*log10(max(abs(p))/max(abs(ref)));                 % 峰值相对 Q=0 的损失 (dB)
    scan_tbl(end+1, :) = {Qp, w3, pk, pslr, abs(ref'*p)/(norm(ref)*norm(p))}; %#ok<SAGROW>
    fprintf('%8.4f %10.4f %10.4f %10.3f %10.2f\n', Qp, w3, w3/w3_0, pk, pslr);
end
brd = cell2mat(scan_tbl(:, 2))/w3_0;                          % 增宽倍数（逐行）
corr = cell2mat(scan_tbl(:, 5));                              % 与 Q=0 参考的复相关
assert(abs(w3_0 - rho_th)/rho_th < 0.5, 'Q=0 细图宽度偏离整段驻留理论值过远。');
Q_2 = interp_cross(Q_pi, brd, 1.02); Q_10 = interp_cross(Q_pi, brd, 1.10); Q_c5 = interp_cross(Q_pi, corr, 0.5);
Q_R3 = 0.5;                                                   % R3 取经典二次相位极限 Q/π = 1/2
i_R3 = find(Q_pi == Q_R3, 1);
fprintf('Q=0 细图 −3 dB 宽 = %.4f m（整段驻留理论 ≈ %.4f m，包络锥削致略宽）\n', w3_0, rho_th);
fprintf('阈值插值（Q/π）：增宽 2%% → %.3f，增宽 10%% → %.3f，corr = 0.5 → %.3f\n', Q_2, Q_10, Q_c5);
fprintf('R3（取 π/2，经典二次相位极限）：增宽 %.3f×，峰值损失 %.2f dB，corr %.3f\n', ...
    brd(i_R3), cell2mat(scan_tbl(i_R3, 3)), corr(i_R3));
assert(brd(i_R3) > 1.02 && brd(i_R3) < 1.25, 'R3=π/2 的增宽不在预期区间。');

% 绘图：细图退化曲线（增宽 + 复相关）
figure('Name', '细图容差 R3：残余二次相位退化', 'Color', 'w', 'Position', [80 80 820 420]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(Q_pi, brd, 'o-', 'LineWidth', 1.4, 'MarkerFaceColor', [0.10 0.35 0.70]); hold on;
yline(1.10, 'r--', '增宽 10% 判据'); xline(Q_R3, 'g:', sprintf('R3 = %.1fπ', Q_R3)); grid on;
xlabel('残余二次相位 Q / π（相干孔径边缘）'); ylabel('细图方位 −3 dB 宽增宽倍数');
title('细图散焦：−3 dB 主瓣增宽');
nexttile; plot(Q_pi, corr, 's-', 'LineWidth', 1.4, 'MarkerFaceColor', [0.85 0.55 0.10]); hold on;
yline(0.5, 'k:', 'corr = 0.5'); xline(Q_R3, 'g:', sprintf('R3 = %.1fπ', Q_R3)); xline(Q_c5, 'k:', sprintf('corr=0.5 @ %.2fπ', Q_c5)); grid on;
xlabel('残余二次相位 Q / π（相干孔径边缘）'); ylabel('与 Q=0 参考的复相关');
title('对照：粗图口径 corr = 0.5 落在更远处');
exportgraphics(gcf, fullfile(out_root, 't22_细图退化.png'));

%% 4. 架构边界：两叉（窗和 W + 抽取 + 整段 BP）对整段平滑残余的敏感度
W = 1.0; D = W/4;                                             % 两叉工作点（细图 0.35 m）：W = 1 m，Δ = 0.25 m
nw = 2*round((W/2)/g.dy_snap) + 1; h_w = hann_local(nw); h_w = h_w/sum(h_w);
kk = (floor(nw/2)+1):round(D/g.dy_snap):(numel(y_ill)-floor(nw/2));  % 抽取后的存点索引
yc = y_rel(kk); y_g2 = (-1:0.001:1).';                        % 两叉细图网格 (m)
cQ0 = conv(s_az, h_w); w3_2b0 = psf_width_pslr(y_g2, bp_az(cQ0(kk+floor(nw/2)), yc, y_g2, R_0, k_c));
brd_2b = zeros(numel(Q_pi), 1);
for qi = 1:numel(Q_pi)
    cQ = conv(s_az.*exp(1i*Q_pi(qi)*pi*u.^2), h_w);           % 机上窗和
    p2 = bp_az(cQ(kk+floor(nw/2)), yc, y_g2, R_0, k_c);       % 地面整段 BP
    brd_2b(qi) = psf_width_pslr(y_g2, p2)/w3_2b0;
end
fprintf('\n=== 4. 架构边界（W = %.1f m 两叉细图）：整段平滑残余的敏感度 ===\n', W);
fprintf('Q/π 从 0 到 4，两叉细图增宽倍数 min/max = %.4f / %.4f（近 1 → 对整段平滑残余不敏感）\n', ...
    min(brd_2b), max(brd_2b));
fprintf('⇒ R3 = π/2 是「整段驻留相干」口径的容限；W-限带的实际细支路对全驻留平滑残余更宽松。\n');

%% 5. 物理换算与导出
S_gam = g.L_v;                                                % 跨航迹斜坡敏感度 S_γ^eff = L_v (m/rad)
Q_R3_rad = Q_R3*pi;                                           % R3 (rad)
d_gam = Q_R3_rad*lam/(2*pi*S_gam);                            % 等效 roll 边缘残余 (rad)
d_z = Q_R3_rad*lam/(2*pi*2.0);                                % 等效 z_c 边缘残余 (m)
fprintf('\n=== 5. 物理换算（R3 = %.1fπ = %.4f rad 双程相位 = λ/4 双程路差）===\n', Q_R3, Q_R3_rad);
fprintf('S_γ^eff = %.4f m/rad → Δγ(边缘) = %.4e rad = %.4f°；S_z^eff = 2 → Δz(边缘) = %.3f mm\n', ...
    S_gam, d_gam, rad2deg(d_gam), d_z*1e3);
fprintf('保守包络 γ̇ = 6.283 °/s 下累积 Δγ 只需 %.2f ms（远小于 T_win = %.1f ms）\n', ...
    1e3*rad2deg(d_gam)/6.283, 1e3*g.T_win);
save(fullfile(out_root, 't22_细图容差R3.mat'), 'scan_tbl', 'Q_pi', 'brd', 'corr', 'brd_2b', ...
    'w3_0', 'Q_2', 'Q_10', 'Q_c5', 'Q_R3', 'cid', 'L_dw', 'T_dw');
fprintf('\n总耗时 %.1f s。结果：%s\n', toc(t_script), fullfile(out_root, 't22_细图容差R3.mat'));

%% ============================ 局部函数 ============================
function s = az_echo_1d(y, R_0, k_c, D_az, lambda_c)
%AZ_ECHO_1D 单点目标方位一维回波：双程 sinc² 包络 + 球面波相位（目标处归一为 1）。
th  = atan2(y, R_0);                                       % 斜视角 (rad)
env = sinc(D_az*sin(th)/lambda_c).^2;                      % 双程幅度包络
s   = env .* exp(-1i*2*k_c*(sqrt(y.^2 + R_0^2) - R_0));    % 相位以零多普勒为基准
end

function p = bp_az(s_c, y_c, y_g, R_0, k_c)
%BP_AZ 方位后向投影（整段驻留相干匹配滤波）。
y_c = y_c(:); y_g = y_g(:); p = zeros(numel(y_g), 1);
for q = 1:numel(y_g)
    dR = sqrt((y_c - y_g(q)).^2 + R_0^2) - R_0;            % 逐快照双程徙动 (m)
    p(q) = sum(s_c(:) .* exp(1i*2*k_c*dR));
end
end

function [w3, pslr] = psf_width_pslr(y, p)
%PSF_WIDTH_PSLR 一维剖面 −3 dB 全宽 (m) 与峰值旁瓣比 (dB)。
a = abs(p(:))./max(abs(p(:))); Adb = 20*log10(max(a, 1e-12));
[~, i0] = max(a);
il = find(Adb(1:i0) <= -3, 1, 'last'); ir = find(Adb(i0:end) <= -3, 1, 'first') + i0 - 1;
if isempty(il) || isempty(ir) || il >= i0 || ir <= i0; w3 = NaN; pslr = NaN; return; end
w3 = abs(interp1(Adb(ir-1:ir), y(ir-1:ir), -3) - interp1(Adb(il:il+1), y(il:il+1), -3));
jl = il; while jl > 1 && a(jl-1) <= a(jl); jl = jl - 1; end
jr = ir; while jr < numel(a) && a(jr+1) <= a(jr); jr = jr + 1; end
if jl >= i0 || jr <= i0; nm = max(1, round(0.6*w3/(y(2)-y(1)))); jl = max(1, i0-nm); jr = min(numel(a), i0+nm); end
ml = false(size(a)); ml(jl:jr) = true; pslr = 20*log10(max(a(~ml))/a(i0));
end

function xq = interp_cross(x, y, level)
%INTERP_CROSS 曲线 y(x) 与水平线 level 的交点（任一方向）线性插值，无交点返回 NaN。
idx = find((y(1:end-1)-level).*(y(2:end)-level) <= 0, 1, 'first');
if isempty(idx); xq = NaN; else; xq = x(idx) + (x(idx+1)-x(idx))*(level-y(idx))/(y(idx+1)-y(idx)); end
end

function w = hann_local(n)
%HANN_LOCAL 对称 Hann 窗 (n×1)。
if n <= 1; w = ones(n, 1); else; w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1)); end
end
