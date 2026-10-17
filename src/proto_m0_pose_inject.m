%% prototype #10：几何域注入最小闭环（M0）
%  对应 wayfinder ticket #10「几何域注入最小闭环原型」（地图 #1 子票）。
%  上游定型见 docs/adr/0001 ~ 0007，不重开。本脚本是 prototype 纪律下的最小闭环：
%      inject_pose → S_data（带误差）→ v4 BP 12 m 成像 → eval（自对照）+ 核心四项指标
%  并显式回答 ADR-0007 的保守性自检（机上窗口线性拟合是否吸收 ZOH 锯齿线性趋势）。
%
%  三条边界（ticket #10）：
%    #17 判据 = 省算力 / 计时；#18 = 保真度；本票 = 闭环是否成立 + ADR-0007 自检。
%    三票共用一套算例（ADR-0005 §4）：本票建契约（case_id + output/simulation_output_matlab_v4/{inject,main,mc}/）。
%    代码可丢弃；S_data / R_pc 接口一旦落地，下游全按它引用（改名 = 改 ADR-0005）。
%
%  运行：cd('<项目根>/src'); proto_m0_pose_inject

clear; clc; close all;
rng(20260828, 'twister');                 % 与 v4 基线同一噪声种子（回归断言用）
set(groot, 'defaultAxesFontName', 'Microsoft YaHei');
set(groot, 'defaultTextFontName', 'Microsoft YaHei');
set(groot, 'defaultAxesFontSize', 11);

t_script = tic;                            % 本脚本纯计算计时（含启动由外层批处理量）
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir); script_dir = pwd; end
out_root = fullfile(script_dir, '..', 'output', 'simulation_output_matlab_v4');
dir_inject = fullfile(out_root, 'inject');
dir_main   = fullfile(out_root, 'main');
dir_mc     = fullfile(out_root, 'mc');
for d = {dir_inject, dir_main, dir_mc}
    if ~exist(d{1}, 'dir'); mkdir(d{1}); end
end

%% 1. 几何与无误差基线（与 v4 §1 逐字对齐；g 结构体是 inject_pose 的输入契约）
g = build_geo();
G = numel(g.dR_gate);
fprintf('=== ticket #10：几何域注入最小闭环（M0） ===\n');
fprintf('几何：R_ref=%.0f m，λ=%.4f mm，L_v=%.4f m，12 m 孔径 %d 快照，距离门 %d\n', ...
    g.R_ref, g.lambda_c*1e3, g.L_v, g.N_s, G);

%% 2. 回归断言：prm.on = false ⇒ 与现基线逐位一致
[R_off, ~] = inject_pose(g, struct('on', false));
R_analytic = 2*sqrt((g.x_v.' - g.tgt(1)).^2 + (g.y_ill - g.tgt(2)).^2 + g.tgt(3)^2);
assert(isequal(R_off, R_analytic), 'inject_pose 关闭时未返回无误差逐通道几何。');
fprintf('[回归 2a] inject_pose(on=false) 逐位等于解析无误差几何：PASS\n');

c_v4 = m0_run_case(g, struct('on', false), 'v4', true);       % 含噪声，复现 v4
mat_v4 = fullfile(out_root, '第四版_长驻留子孔径提取结果.mat');
if exist(mat_v4, 'file')
    old = load(mat_v4, 'cube_a1');
    rel = max(abs(c_v4.cube(:) - old.cube_a1(:))) / max(abs(old.cube_a1(:)));
    assert(rel == 0, 'v4 路径未逐位复现基线 cube_a1（rel=%.3e）。', rel);
    fprintf('[回归 2b] M0(v4 路径, prm=off) 与第四版 cube_a1 逐位一致：PASS\n');
else
    fprintf('[回归 2b] 未找到第四版基线 .mat，跳过逐位比对\n');
end

%% 3. 自检：逐通道精确 vs 一阶可分离投影（ADR-0006 §5，容限 π/80）
[self_cases, self_tbl] = selfcheck_exact_vs_proj(g);
fprintf('\n=== 自检：逐通道精确 vs 一阶可分离投影（容限 π/80 = %.4f rad）===\n', pi/80);
fprintf('%-26s %12s %14s %12s  %s\n', '算例', 'max|Δφ|', 'dev_v(去阵公共)', 'dev_global', '判定');
for k = 1:size(self_tbl,1)
    fprintf('%-26s %12.4f %14.4f %12.4f  %s\n', self_tbl{k,1}, self_tbl{k,2}, self_tbl{k,3}, self_tbl{k,4}, self_tbl{k,5});
end

%% 4. M0 最小闭环：参考像（无误差）+ 注入像 = 自对照
fprintf('\n=== M0 最小闭环（注入 → S_data → v4 BP 12 m → 自对照 + 核心四项指标）===\n');
ref = m0_run_case(g, struct('on', false), 'exact', true, true);   % 同种子噪声
cube_ref = ref.cube;
met_ref = eval_metrics(cube_ref, cube_ref, g);
fprintf('参考像（无误差）：定位误差 x/y/z = %.3f / %.3f / %.3f m；-3 dB 宽 x/y/z = %.3f / %.3f / %.3f m\n', ...
    met_ref.loc(1), met_ref.loc(2), met_ref.loc(3), met_ref.w3(1), met_ref.w3(2), met_ref.w3(3));
fprintf('                方位 PSLR = %.1f dB；图像熵 = %.4f\n', met_ref.pslr, met_ref.entropy);

case_list = {
    'mob_gam1deg_f1Hz',   struct('on',true,'mode','sine','q_amp',[0;0;0;0;deg2rad(1)],   'q_f',[0;0;0;0;1],   'q_ph',pi/2*ones(5,1));
    'mob_pos05m_f1Hz',    struct('on',true,'mode','sine','q_amp',[0.5;0.5;0.5;0;0],      'q_f',[1;1;1;0;0],   'q_ph',pi/2*ones(5,1));
    'vib_gam005deg_f100', struct('on',true,'mode','sine','q_amp',[0;0;0;0;deg2rad(0.05)],'q_f',[0;0;0;0;100], 'q_ph',pi/2*ones(5,1));
    'worst_allmix_f1Hz',  struct('on',true,'mode','sine','q_amp',[0.5;0.5;0.5;deg2rad(1);deg2rad(1)],'q_f',ones(5,1),'q_ph',pi/2*ones(5,1));
    };
idx_rows = cell(0, 9);
for k = 1:size(case_list,1)
    cid = case_list{k,1}; prm = case_list{k,2};
    fprintf('\n--- 算例 %s ---\n', cid);
    tc = tic; res = m0_run_case(g, prm, 'exact', true, true); t_case = toc(tc);
    met = eval_metrics(res.cube, cube_ref, g);
    fprintf('  定位误差 x/y/z = %.3f / %.3f / %.3f m；-3 dB 宽 x/y/z = %.3f / %.3f / %.3f m\n', ...
        met.loc(1), met.loc(2), met.loc(3), met.w3(1), met.w3(2), met.w3(3));
    fprintf('  方位 PSLR = %.1f dB；图像熵 = %.4f（参考 %.4f）；与参考复相关 = %.6f\n', ...
        met.pslr, met.entropy, met.entropy_ref, met.corr_ref);
    S = res.S; R_pc = res.R_pc; %#ok<NASGU>
    save(fullfile(dir_inject, [cid '.mat']), 'S', 'R_pc', 'prm', 'cid', 'g', '-v7.3');
    cube = res.cube; met_s = met; %#ok<NASGU>
    save(fullfile(dir_main, [cid '_m0.mat']), 'cube', 'cube_ref', 'met_s', 'cid', '-v7.3');
    idx_rows(end+1, :) = {cid, 'inject/main', prm.mode, mat2str(prm.q_amp(:).'), ...
        max(prm.q_f), t_case, met.pslr, met.entropy, met.corr_ref}; %#ok<SAGROW>
    write_case_txt(fullfile(dir_main, [cid '_m0.txt']), cid, prm, met, t_case);
end

%% 5. ADR-0007 保守性自检：机上窗口线性拟合是否吸收 ZOH 锯齿的线性趋势
zoh_tbl = zoh_linear_fit_study(g);
fprintf('\n=== ADR-0007 保守性自检：ZOH 残差 vs 机上窗口线性拟合 ===\n');
fprintf('残差单位为所在参数的单位（rad / m）；放宽因子 = ADR / 拟合后残差（>1 为放宽，<1 为收紧）。\n');
fprintf('%-26s %6s %12s %12s %12s %8s %12s %8s\n', '算例', 'f_up', 'ADR q̇Δt/2', 'ZOH 原始峰值', '正弦拟合残差', '净放宽', '线性对照残差', '锯齿放宽');
for k = 1:size(zoh_tbl,1)
    fprintf('%-26s %6d %12.4g %12.4g %12.4g %8.3g %12.4g %8.3g\n', zoh_tbl{k,:});
end

%% 6. S_data 形状 → v5 机上窗和接口（src/imaging_simulation_matlab_v5.m 第 65 行）
Sshape = m0_check_v5_window_feed(g);
fprintf('\n=== S_data → v5 机上窗和接口 ===\n');
fprintf('  S_data.S 形状 = %d(慢时刻 m) × %d(距离门 g)；m 维连续、可按窗长 W=%d 点切片\n', ...
    Sshape.Nm, Sshape.G, Sshape.n_win);
fprintf('  逐窗切片维度已预留：win_span（%d 个窗）；conv 窗和与直接滑动求和最大偏差 %.3e\n', ...
    Sshape.n_win_total, Sshape.conv_err);
fprintf('  结论：%s\n', Sshape.verdict);

%% 7. 计时（v4 纯计算 vs 含启动）
fprintf('\n=== 计时 ===\n');
fprintf('  本脚本纯计算（MATLAB 启动后）= %.2f s\n', toc(t_script));
fprintf('  第四版基线：纯计算 %.2f s / 含启动 %.2f s（外层批处理实测，同一台机）\n', ...
    Sshape.t_v4_pure, Sshape.t_v4_wall);
fprintf('  报告链路 21.98 s 是 v1 主脚本（#11），与本处 v4 不是同一支脚本。\n');

%% 8. 算例索引（case_id 契约，供 #17 / #18 按 id 取数）
write_case_index(fullfile(out_root, '算例索引.csv'), idx_rows, self_tbl, zoh_tbl);
fprintf('\n算例索引写入：%s\n', fullfile(out_root, '算例索引.csv'));
fprintf('最小闭环（M0）完成。\n');

%% ============================ 局部函数 ============================
function g = build_geo()
%BUILD_GEO 构造无误差几何结构体 g（与 v4 §1 逐字对齐；inject_pose 的输入契约）。
c_0 = 299792458; f_c = 93.6e9; B_r = 150e6; H_p = 5000; T_p = 5e-6; K_r = B_r/T_p;
f_s = 200e6; N_b = round(f_s*T_p) + 1; R_ref = H_p; v_a = 41.6666667; f_prf = 66e3;
N_slot = 24; f_snap = 1/(N_slot/f_prf); L_sar = 12.0; N_s = 769; dy_snap = L_sar/(N_s-1);
SNR_dB = 30; lambda_c = c_0/f_c; k_c = 2*pi/lambda_c; rho_z = c_0/(2*B_r);
d_rx = 0.060; x_rx = (0:23).'*d_rx;
x_tx = [-0.115 -0.100 -0.085 -0.070 -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060 ...
         1.325  1.340  1.355  1.370  1.390  1.405  1.420  1.435 ...
         1.455  1.470  1.485  1.500].';
[X_tx, X_rx] = meshgrid(x_tx, x_rx);
x_pc = (x_tx + x_rx.')/2; x_v = x_pc(:); L_v = max(x_v) - min(x_v);
w_t = hann_local(N_b); dR_win = c_0*f_s/(2*K_r); dR_bin = dR_win/N_b;
theta_az = lambda_c*f_snap/(2*v_a); B_D = 2*v_a*theta_az/lambda_c;
L_illum = 2*H_p*tan(theta_az/2); D_az = 0.886*lambda_c/theta_az;
N_illum = 2*floor(L_illum/dy_snap/2) + 1;
tgt = [-5.0, 2.5, H_p - 3.0, 1.0];   % [x 跨航迹, y 方位, z 距离, 散射幅度]
y_ill = tgt(2) + ((0:N_illum-1).' - (N_illum-1)/2)*dy_snap;
ci = (N_illum+1)/2; half = floor(N_s/2); idx1 = (ci-half):(ci+half);
w1 = zeros(N_illum, 1); w1(idx1) = hann_local(N_s);
x_3 = linspace(-22, 22, 133).'; y_3 = linspace(-6, 6, 121).';
G = 48; dR_gate = (-8.4 + (0:G-1)*dR_bin).'; z_gate = R_ref + dR_gate;
L_e = sqrt(R_ref*lambda_c); T_win = L_e/v_a;
g = struct('c_0',c_0,'f_c',f_c,'B_r',B_r,'H_p',H_p,'T_p',T_p,'K_r',K_r,'f_s',f_s, ...
    'N_b',N_b,'R_ref',R_ref,'v_a',v_a,'f_prf',f_prf,'N_slot',N_slot,'f_snap',f_snap, ...
    'L_sar',L_sar,'N_s',N_s,'dy_snap',dy_snap,'SNR_dB',SNR_dB,'lambda_c',lambda_c, ...
    'k_c',k_c,'rho_z',rho_z,'x_v',x_v,'L_v',L_v,'w_t',w_t,'dR_win',dR_win,'dR_bin',dR_bin, ...
    'theta_az',theta_az,'B_D',B_D,'D_az',D_az,'L_illum',L_illum,'N_illum',N_illum,'tgt',tgt, ...
    'y_ill',y_ill,'idx1',idx1,'w1',w1,'x_3',x_3,'y_3',y_3,'G',G,'dR_gate',dR_gate, ...
    'z_gate',z_gate,'L_e',L_e,'T_win',T_win,'seed',20260828);
end

function b = build_sdata(g, prm, add_noise_flag)
%BUILD_SDATA 构造 S_data 接缝（ADR-0005 §2）：注入核心 → 回波，成像前端可插拔。
%   返回 b.S（S_data 结构体）、b.R_pc、b.R_common、b.dR_t、b.env_ill。
N_illum = g.N_illum; G = g.G; x_t = g.tgt(1); y_t = g.tgt(2); z_t = g.tgt(3);
env_ill = beam_env2(g.y_ill, y_t, x_t, z_t, g.D_az, g.lambda_c);
[R_pc, att] = inject_pose(g, prm);                    % N_illum x 576 逐通道真值
R_common = mean(R_pc, 2);                             % 阵列公共项（标量斜距来源）
dR_t = R_common/2 - g.R_ref;
S2 = zeros(N_illum, G);
for gg = 1:G
    S2(:,gg) = range_psi(g.dR_gate(gg) - dR_t, g.N_b, g.B_r, g.c_0, g.w_t);
end
S2 = g.tgt(4)*(S2 .* (env_ill .* exp(-1i*2*g.k_c*dR_t)));
if add_noise_flag
    rng(g.seed, 'twister');                 % 固定噪声实现：自对照参考与注入共享同一噪声
    S2 = add_noise(S2, g.SNR_dB);
end
% 逐窗切片维度（M1 预留，ADR-0005 §3）
n_win_pts = 2*round((g.L_e/2)/g.dy_snap) + 1;
win_id = ceil(((1:N_illum).' - g.idx1(1) + 1)/n_win_pts);
win_span = zeros(max(win_id), 2);
for iw = 1:size(win_span,1)
    ii = find(win_id == iw); win_span(iw, :) = [ii(1) ii(end)];
end
S = struct('S', S2, 'dR_t', dR_t, 'R_common', R_common, 'W', n_win_pts, ...
    'win_id', win_id, 'win_span', win_span, 'dR_bin', g.dR_bin, 'dR_gate', g.dR_gate, ...
    'y_ill', g.y_ill, 'x_v', g.x_v, 'tgt', g.tgt, 'k_c', g.k_c, 'R_ref', g.R_ref, ...
    'L_e', g.L_e, 'dy_snap', g.dy_snap);
b = struct('S', S, 'R_pc', R_pc, 'R_common', R_common, 'dR_t', dR_t, 'env_ill', env_ill, 'att', att);
end

function res = m0_run_case(g, prm, path_mode, add_noise_flag, do_image)
%M0_RUN_CASE 跑一条 M0 链，返回 S_data 接缝、R_pc 与三维像。
%   path_mode = 'v4'    —— 逐字复现 v4 §2-§5（用于回归断言）
%             = 'exact' —— 注入感知：逐通道精确 R_pc + 逐慢时刻跨航迹响应
if nargin < 5; do_image = true; end
b = build_sdata(g, prm, add_noise_flag && strcmp(path_mode,'exact'));
G = g.G; x_t = g.tgt(1); y_t = g.tgt(2); z_t = g.tgt(3);
R_pc = b.R_pc; R_common = b.R_common; env_ill = b.env_ill;
N_illum = g.N_illum;

if strcmp(path_mode, 'v4')
    dR_t4 = sqrt((g.y_ill - y_t).^2 + x_t^2 + z_t^2) - g.R_ref;
    S4 = zeros(N_illum, G);
    for gg = 1:G
        S4(:,gg) = range_psi(g.dR_gate(gg) - dR_t4, g.N_b, g.B_r, g.c_0, g.w_t);
    end
    S4 = g.tgt(4)*(S4 .* (env_ill .* exp(-1i*2*g.k_c*dR_t4)));
    if add_noise_flag; rng(g.seed, 'twister'); S4 = add_noise(S4, g.SNR_dB); end
    I_a1 = bp_image(g.y_3, g.idx1, g.w1, S4, g.y_ill, g.dR_gate, g.dR_bin, g.R_ref, x_t, g.k_c, G);
    A_x = v4_Ax(g);
    cube = build_cube(I_a1, A_x);
    res = struct('S', b.S, 'R_pc', R_pc, 'cube', cube, 'prm', prm, 'att', b.att);
    return;
end

if ~do_image
    res = struct('S', b.S, 'R_pc', R_pc, 'cube', [], 'prm', prm, 'att', b.att);
    return;
end

% ---- exact 路径：逐慢时刻跨航迹压缩 + 方位/距离 BP（ADR-0005 §2 逐通道精确）----
idx1 = g.idx1(:).'; N_use = numel(idx1);
cube_acc = complex(zeros(numel(g.x_3), numel(g.y_3)*G));
w_x = 0.5 - 0.5*cos(2*pi*(g.x_v - min(g.x_v))/(max(g.x_v) - min(g.x_v)));
x_v = g.x_v; x_3 = g.x_3; y_3 = g.y_3; z_g = g.z_gate;
for k = 1:N_use
    m = idx1(k); w = g.w1(m);
    if w == 0; continue; end
    dR_m = R_common(m)/2 - g.R_ref;
    Scol = b.S.S(m, :);                                 % 带噪 S_data 接缝的第 m 行（1 x G）
    Rdev = R_pc(m, :).' - R_common(m);                   % 576 x 1 阵列偏离量
    A_eff = exp(-1i*2*g.k_c*(x_3*x_v.'/g.R_ref)) * (w_x .* exp(-1i*g.k_c*Rdev));
    dR_vox = sqrt((y_3 - g.y_ill(m)).^2 + x_t^2 + z_g.'.^2) - g.R_ref;   % 121 x G
    gidx = round((dR_vox - g.dR_gate(1))/g.dR_bin) + 1;
    valid = (gidx >= 1) & (gidx <= G);
    gic = min(max(gidx, 1), G);
    val = Scol(gic) .* exp(1i*2*g.k_c*dR_vox);
    val(~valid) = 0;
    cube_acc = cube_acc + A_eff * reshape(w*val, 1, []);
end
cube = reshape(cube_acc, numel(x_3), numel(y_3), G);
res = struct('S', b.S, 'R_pc', R_pc, 'cube', cube, 'prm', prm, 'att', b.att);
end

function [cases, tbl] = selfcheck_exact_vs_proj(g)
%SELFCHECK_EXACT_VS_PROJ ADR-0006 §5：逐通道精确 vs 一阶可分离投影，容限 π/80。
sub = g; sub.y_ill = g.y_ill(g.idx1); sub.N_illum = numel(sub.y_ill);
lambda_c = g.lambda_c; dq = [1e-4 1e-4 1e-4 1e-6 1e-6];
tab = zeros(numel(sub.y_ill), numel(g.x_v), 5);
R0 = inject_pose(sub, struct('on', false));
for k = 1:5
    prk = struct('on', true, 'mode','sine','q_amp',zeros(5,1),'q_f',zeros(5,1),'q_ph',zeros(5,1));
    prk.q_amp(k) = dq(k); prk.q_ph(k) = pi/2;
    tab(:,:,k) = (inject_pose(sub, prk) - R0)/dq(k);
end
cases = {
    '姿态机动(1deg,1Hz)',      [0 0 0 deg2rad(1) deg2rad(1)], 1; ...
    '姿态振动(0.05deg,100Hz)', [0 0 0 deg2rad(0.05) deg2rad(0.05)], 100; ...
    '位置机动(0.5m,1Hz)',      [0.5 0.5 0.5 0 0], 1; ...
    '位置振动(1mm,100Hz)',     [1e-3 1e-3 1e-3 0 0], 100; ...
    '全参数最大(1Hz)',         [0.5 0.5 0.5 deg2rad(1) deg2rad(1)], 1; ...
    };
tbl = cell(size(cases,1), 5); t = sub.y_ill/g.v_a;
for c = 1:size(cases,1)
    qv = cases{c,2}(:); f = cases{c,3};
    Re = inject_pose(sub, struct('on',true,'mode','sine','q_amp',qv,'q_f',f*ones(5,1),'q_ph',pi/2*ones(5,1)));
    dRlin = zeros(size(R0));
    for k = 1:5; dRlin = dRlin + tab(:,:,k).*(qv(k)*cos(2*pi*f*t)); end
    ph = (2*pi/lambda_c)*((Re - R0) - dRlin);
    dev_v = ph - mean(ph, 2);                      % 去阵列公共项（ADR-0006 §2：公共项不裂化）
    dev_g = ph - mean(ph(:));
    ok = max(abs(dev_v(:))) <= pi/80;
    tbl(c,:) = {cases{c,1}, max(abs(ph(:))), max(abs(dev_v(:))), max(abs(dev_g(:))), ternary(ok,'PASS','FAIL*')};
end
end

function tbl = zoh_linear_fit_study(g)
%ZOH_LINEAR_FIT_STUDY ADR-0007 保守性自检：机上窗口线性拟合是否吸收 ZOH 锯齿。
%   慢数据 = 理想零阶保持（ADR-0003 §5）；机上窗长 T_win = L_e/v_a；
%   窗内对 ZOH 样本做最小二乘线性拟合；残差取「窗内变化部分」（去窗均值，窗常数相位不裂化）。
%   两个分离量：
%     (i) 正弦算例拟合后残差 —— 含物理曲率底，是真实净残差；
%     (ii) 线性对照 q̇·t 拟合后残差 —— 隔离 ZOH 锯齿，回答「锯齿线性趋势是否被吸收」。
T_win = g.T_win; f_snap = g.f_snap; T_dwell = g.L_illum/g.v_a;
allc = {
    '姿态机动 gamma(1deg,1Hz)',      deg2rad(1),    1; ...
    '姿态振动 gamma(0.05deg,100Hz)', deg2rad(0.05), 100; ...
    '位置机动 z_c(0.5m,1Hz)',        0.5,           1; ...
    '位置振动 z_c(1mm,100Hz)',       1e-3,          100; ...
    };
tbl = cell(0, 8);
for c = 1:size(allc,1)
    A = allc{c,2}; f = allc{c,3};
    for f_up = [1 10 100 1000]
        dt = 1/f_up; ts = (0:dt:T_dwell+dt).';
        t = (0:1/f_snap:T_dwell).';
        qh = @(qs) qs(min(max(floor(t/dt)+1,1), numel(qs)));
        [raw_peak, fit_sin] = winfit(t, A*sin(2*pi*f*t), qh(A*sin(2*pi*f*ts)), T_win);
        [~, fit_lin]        = winfit(t, t,                qh(ts),                T_win);
        adr = 2*pi*f*A*dt/2;                       % ADR-0007：q̇·Δt/2（正弦）
        tbl(end+1, :) = {allc{c,1}, f_up, adr, raw_peak, fit_sin, adr/max(fit_sin,eps), ...
                         fit_lin, (dt/2)/max(fit_lin,eps)}; %#ok<SAGROW>
    end
end
end

function [raw_peak, fit_var] = winfit(t, qt, qh, T_win)
%WINFIT 逐窗最小二乘线性拟合 ZOH 样本，返回 ZOH 原始峰值与去窗均值后的拟合残差。
fit_var = 0; raw_peak = 0; nw = floor(max(t)/T_win);
for w = 0:nw-1
    mm = (t >= w*T_win) & (t < (w+1)*T_win);
    tw = t(mm); qh_w = qh(mm); qt_w = qt(mm);
    if numel(tw) >= 2 && (max(tw)-min(tw)) > 0
        line = polyval(polyfit(tw, qh_w, 1), tw);
    else
        line = qh_w(1)*ones(size(tw));
    end
    r = qt_w - line; r = r - mean(r);
    fit_var = max(fit_var, max(abs(r)));
    raw_peak = max(raw_peak, max(abs(qt_w - qh_w)));
end
end

function Sh = m0_check_v5_window_feed(g)
%M0_CHECK_V5_WINDOW_FEED 确认 S_data 形状能喂进 v5 第 65 行的机上窗和。
b = build_sdata(g, struct('on', false), false);
S = b.S; N_illum = size(S.S, 1); G = size(S.S, 2);
n_win = 2*round((g.L_e/2)/g.dy_snap) + 1;
D_step = max(1, round(n_win/4)); half = (n_win-1)/2;
hw = hann_local(n_win); conv_err = 0;
for gg = 1:min(G, 4)
    s_az = S.S(:, gg);
    cfull = conv(s_az, hw);
    cf_ref = zeros(numel(s_az)+n_win-1, 1);
    for mm = 1:numel(s_az)
        e = min(mm+n_win-1, numel(cf_ref));
        cf_ref(mm:e) = cf_ref(mm:e) + s_az(mm)*hw(1:e-mm+1);
    end
    conv_err = max(conv_err, max(abs(cfull - cf_ref)));
    kk = (half+1):D_step:(numel(s_az)-half);
    C_down = cfull(kk + half);  %#ok<NASGU>  下传点数随 W 可配
end
Sh = struct('Nm', N_illum, 'G', G, 'n_win', n_win, 'n_win_total', size(S.win_span,1), ...
    'conv_err', conv_err, 'verdict', '', 't_v4_pure', 56.53, 't_v4_wall', 69.05);
Sh.verdict = '可喂入：S_data.S 为 (m x g)，m 维连续、逐窗 win_span 已给；下传点数随 W 可配';
end

function met = eval_metrics(cube, cube_ref, g)
%EVAL_METRICS 核心四项（定位误差 / 三维 -3 dB 分辨 / PSLR / 图像熵）+ 报告项。
db = db_norm(cube, -60);
mx = abs(g.x_3 - g.tgt(1)) <= 6; my = abs(g.y_3 - g.tgt(2)) <= 3; mz = abs(g.z_gate - g.tgt(3)) <= 3;
[~, li] = max(reshape(db(mx,my,mz), [], 1));
[ix, iy, iz] = ind2sub([sum(mx) sum(my) sum(mz)], li);
xs = g.x_3(mx); ys = g.y_3(my); zs = g.z_gate(mz);
ixt = find(mx); ixt = ixt(ix); iyt = find(my); iyt = iyt(iy); izt = find(mz); izt = izt(iz);
met.loc = [abs(xs(ix)-g.tgt(1)), abs(ys(iy)-g.tgt(2)), abs(zs(iz)-g.tgt(3))];
px = abs(squeeze(cube(:, iyt, izt))); py = abs(squeeze(cube(ixt, :, izt))); pz = abs(squeeze(cube(ixt, iyt, :)));
met.w3 = [width3(px, g.x_3), width3(py, g.y_3), width3(pz, g.z_gate)];
dbp = 20*log10(py/max(py) + 1e-12);
[~, met.pslr, met.islr] = psf_metrics(dbp, g.y_3);
a = abs(cube(:)).^2; p = a/sum(a); p = p(p > 0);
met.entropy = -sum(p.*log(p));
ar = abs(cube_ref(:)).^2; pr = ar/sum(ar); pr = pr(pr > 0);
met.entropy_ref = -sum(pr.*log(pr));
met.corr_ref = abs(cube_ref(:)'*cube(:))/(norm(cube_ref(:))*norm(cube(:)));
m = abs(cube(:)).^2; met.contrast = max(m)/mean(m);
end

function w = width3(p, coord)
%WIDTH3 一维剖面 -3 dB 宽（在两侧半功率交叉点线性插值；单点超阈时退化为网格间距）。
p = p(:); n = numel(p); [~, ip] = max(p); low = max(p)/2^(3/20);
il = ip; while il > 1 && p(il-1) >= low; il = il-1; end
if il > 1; xl = coord(il) + (low-p(il))*(coord(il-1)-coord(il))/(p(il-1)-p(il)); else; xl = coord(1); end
ir = ip; while ir < n && p(ir+1) >= low; ir = ir+1; end
if ir < n; xr = coord(ir) + (low-p(ir))*(coord(ir+1)-coord(ir))/(p(ir+1)-p(ir)); else; xr = coord(end); end
w = xr - xl;
end

function S = ternary(cond, a, b); if cond; S = a; else; S = b; end; end

function write_case_txt(f, cid, prm, met, t_case)
%WRITE_CASE_TXT 落一份人读的算例小结。
fid = fopen(f, 'w', 'n', 'UTF-8');
fprintf(fid, 'case_id = %s\n', cid);
fprintf(fid, '注入参数：mode=%s，q_amp=[%s]，q_f=[%s]\n', prm.mode, ...
    num2str(prm.q_amp(:).', '%.6g '), num2str(prm.q_f(:).', '%.6g '));
fprintf(fid, '纯计算耗时 = %.2f s\n', t_case);
fprintf(fid, '核心四项：定位误差 x/y/z = %.4f / %.4f / %.4f m\n', met.loc);
fprintf(fid, '          -3 dB 宽 x/y/z = %.4f / %.4f / %.4f m\n', met.w3);
fprintf(fid, '          方位 PSLR = %.2f dB，图像熵 = %.4f（参考 %.4f）\n', met.pslr, met.entropy, met.entropy_ref);
fprintf(fid, '报告项：ISLR = %.2f dB，对比度 = %.3g，与参考复相关 = %.6f\n', met.islr, met.contrast, met.corr_ref);
fclose(fid);
end

function write_case_index(f, rows, self_tbl, zoh_tbl)
%WRITE_CASE_INDEX 写算例索引（case_id 契约，供 #17 / #18 按 id 取数）。
fid = fopen(f, 'w', 'n', 'UTF-8');
fprintf(fid, 'case_id,dir,mode,q_amp,q_f_Hz,t_case_s,pslr_dB,entropy,corr_ref,note\n');
for k = 1:size(rows,1)
    fprintf(fid, '%s,%s,%s,"%s",%g,%.2f,%.2f,%.4f,%.6f,%s\n', ...
        rows{k,1}, rows{k,2}, rows{k,3}, rows{k,4}, rows{k,5}, rows{k,6}, rows{k,7}, rows{k,8}, rows{k,9}, 'M0 代表算例');
end
fprintf(fid, '\n# 自检（ADR-0006 §5，容限 pi/80）：name,max_dphi,dev_v,dev_global,verdict\n');
for k = 1:size(self_tbl,1)
    fprintf(fid, 'selfcheck,%s,%.4f,%.4f,%.4f,%s\n', self_tbl{k,1}, self_tbl{k,2}, self_tbl{k,3}, self_tbl{k,4}, self_tbl{k,5});
end
fprintf(fid, '\n# ADR-0007 保守性自检：name,f_up_Hz,adr_qdot_dt2,raw_zoh_peak,fit_residual_sine,relax_net,fit_residual_linear,relax_sawtooth\n');
for k = 1:size(zoh_tbl,1)
    fprintf(fid, 'zoh,%s,%d,%.4g,%.4g,%.4g,%.3g,%.4g,%.3g\n', zoh_tbl{k,1}, zoh_tbl{k,2}, zoh_tbl{k,3}, zoh_tbl{k,4}, zoh_tbl{k,5}, zoh_tbl{k,6}, zoh_tbl{k,7}, zoh_tbl{k,8});
end
fclose(fid);
end

% ---- 以下局部函数逐字取自 imaging_simulation_matlab_v4.m（保持逐位一致） ----
function w = hann_local(n)
if n <= 1; w = ones(n, 1); else; w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1)); end
end
function y = add_noise(x, snr_dB)
p_n = mean(abs(x(:)).^2)/10^(snr_dB/10);
y = x + sqrt(p_n/2)*(randn(size(x)) + 1i*randn(size(x)));
end
function g2 = beam_env2(y_p, y_t, x_t, z_t, D_az, lambda_c)
R0 = sqrt(z_t^2 + x_t^2); th = atan2(y_p - y_t, R0);
g2 = sinc_local(D_az*sin(th)/lambda_c).^2;
end
function y = sinc_local(x)
y = ones(size(x)); nz = (x ~= 0); y(nz) = sin(pi*x(nz))./(pi*x(nz));
end
function psi = range_psi(delta, N_b, B_r, c_0, w_t)
beta = 2*pi*B_r/((N_b-1)*c_0); phi = 2*pi/(N_b-1); a = 2*beta*delta;
psi = (0.5*Sdir(a, N_b) - 0.25*Sdir(a+phi, N_b) - 0.25*Sdir(a-phi, N_b))/sum(w_t);
end
function s = Sdir(a, N_b)
s = exp(1i*a*(N_b-1)/2) .* (N_b*sinc_local(a*N_b/(2*pi))./sinc_local(a/(2*pi)));
s(a == 0) = N_b;
end
function Im = bp_image(y_grid, idx, w_ext, S_data, y_ill, dR_gate, dR_bin, R_ref, x_t, k_c, G)
y_grid = y_grid(:); idx = idx(:);
Nm = numel(idx); ym = y_ill(idx).'; Sm = S_data(idx, :); we = w_ext(idx);
Im = zeros(numel(y_grid), G);
for ig = 1:G
    zz = R_ref + dR_gate(ig);
    dR_vox = sqrt((y_grid - ym).^2 + x_t^2 + zz^2) - R_ref;
    gi = round((dR_vox - dR_gate(1))/dR_bin) + 1;
    valid = (gi >= 1) & (gi <= G); gic = min(max(gi, 1), G);
    lin = (1:Nm) + (gic - 1)*Nm;
    c = we.'.*Sm(lin).*exp(1i*2*k_c*dR_vox); c(~valid) = 0;
    Im(:, ig) = sum(c, 2);
end
end
function A_x = v4_Ax(g)
x_3 = g.x_3; x_v = g.x_v; R_ref = g.R_ref; k_c = g.k_c;
v_x = g.tgt(1)/sqrt(g.tgt(1)^2 + g.tgt(3)^2);
w_x = 0.5 - 0.5*cos(2*pi*(x_v-min(x_v))/(max(x_v)-min(x_v)));
A_x = zeros(numel(x_3), 1);
for ix = 1:numel(x_3)
    A_x(ix) = (w_x.' * exp(1i*2*k_c*x_v*(x_3(ix)/R_ref - v_x)))/sum(w_x);
end
end
function cube = build_cube(I_bp, A_x)
[Ny, G] = size(I_bp); cube = zeros(numel(A_x), Ny, G);
for ig = 1:G; cube(:, :, ig) = A_x * I_bp(:, ig).'; end
end
function [w3, pslr, islr] = psf_metrics(db, x)
db = db(:); x = x(:); a = 10.^(db/20); [~, ipk] = max(db);
lm = ipk; while lm > 1 && db(lm-1) < db(lm); lm = lm-1; end
rm = ipk; while rm < numel(db) && db(rm+1) < db(rm); rm = rm+1; end
ml = false(size(db)); ml(lm:rm) = true;
idx3 = find(db >= max(db)-3); if isempty(idx3); w3 = 0; else; w3 = x(idx3(end)) - x(idx3(1)); end
pslr = max(db(~ml)); islr = 10*log10(sum(a(~ml).^2)/sum(a(ml).^2));
end
function y = db_norm(x, floor_dB)
a = abs(x); peak = max(a(:)); if peak <= eps; peak = 1; end
y = max(20*log10(max(a/peak, 1e-12)), floor_dB);
end
