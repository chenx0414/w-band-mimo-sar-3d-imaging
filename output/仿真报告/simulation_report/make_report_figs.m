%% 生成仿真报告用图件（分维处理版）
% 运行方式：matlab -batch "cd('<项目根>/output/仿真报告/simulation_report'); make_report_figs"
close all;

% 从本脚本位置向上找到含 src/ 的项目根，再把 src/ 加入路径。
% 不写死向上层数，目录再调整也不会失效（旧写法 cd 到固定层级在目录重组后已失效）。
here = fileparts(mfilename('fullpath'));
if isempty(here); here = pwd; end
proj_root = here;
while ~exist(fullfile(proj_root, 'src'), 'dir') && ~strcmp(proj_root, fileparts(proj_root))
    proj_root = fileparts(proj_root);
end
addpath(fullfile(proj_root, 'src'));

fprintf('运行 imaging_simulation_matlab ...\n');
tic;                                               % tic/toc 不受被调脚本开头的 clear 影响
imaging_simulation_matlab;
t_run = toc;
fprintf('成像脚本耗时 %.2f s\n', t_run);

script_dir = fileparts(mfilename('fullpath'));     % ...\w波段\simulation_report
fig_dir    = fullfile(script_dir, 'figs');
if ~exist(fig_dir, 'dir'); mkdir(fig_dir); end

figs = findall(0, 'Type', 'figure');
[~, i_ord] = sort([figs.Number]);
figs = figs(i_ord);
names = {'01_三维观测几何', '02_MIMO阵列布阵与TDMA时序', '03_三维点云', ...
         '04_三个维度剖面', '05_分维点扩展函数'};
for k = 1:min(numel(figs), numel(names))
    exportgraphics(figs(k), fullfile(fig_dir, [names{k} '.png']), 'Resolution', 120);
end

% ---- 数值汇总（供报告正文引用） ----
fid = fopen(fullfile(script_dir, 'report_numbers.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, 'MATLAB %s\n', version);
fprintf(fid, '成像脚本耗时 %.2f s\n', t_run);
fprintf(fid, '波形：LFM+去斜，带宽 %.0f MHz，脉宽 %.1f us，调频斜率 %.4g Hz/s\n', B_h/1e6, T_p*1e6, K_r);
fprintf(fid, '去斜：拍频采样 %.0f MS/s（%d 点），参考斜距 %.1f m，无模糊窗 %.1f m，距离门 %.4f m\n', ...
    f_s/1e6, N_b, R_ref, dR_win, dR_bin);
fprintf(fid, '采样率推导：俯仰波束 %.0f deg -> 照射环带斜距跨度 %.1f m -> 最大拍频 %.2f MHz -> 奈奎斯特下限 %.2f MS/s；取 %.0f MS/s（余量 %.1f%%）\n', ...
    theta_el, dR_swath, f_b_max/1e6, f_s_min/1e6, f_s/1e6, (f_s/f_s_min-1)*100);
fprintf(fid, '时序：PRF %.0f kHz（PRI %.3f us），TDMA %d 时隙，快照率 %.0f Hz，快照 %.2f us，平台前进 %.2f mm\n', ...
    f_prf/1e3, PRI*1e6, N_slot, f_snap, T_snap*1e6, v_a*T_snap*1e3);
fprintf(fid, '数据立方体：%d 通道 x %d 方位快照 x %d 拍频采样；保留 %d 个距离门\n', ...
    numel(y_v), N_s, N_b, G);
fprintf(fid, '虚拟孔径 L_v = %.4f m；合成孔径 L_sar = %.1f m\n', L_v, L_sar);
fprintf(fid, '名义分辨率：高度 %.4f m，方位向 %.4f m，距离向 %.4f m\n', rho_h, rho_x_nom, rho_y_nom);
fprintf(fid, '实测 -3dB 宽度：高度 %.4f m（加窗）/ %.4f m（未加窗），方位向 %.4f m，距离向 %.4f m\n', ...
    wid_h, wid_h0, wid_x, wid_y);
fprintf(fid, '展宽倍数（加窗/名义）：方位向 %.4f，距离向 %.4f，高度 %.4f\n', ...
    wid_x/rho_x_nom, wid_y/rho_y_nom, wid_h/rho_h);
fprintf(fid, '三维定位误差 [x, y, h] (m)：\n');
for t_idx = 1:size(tgt_3,1)
    fprintf(fid, '  目标 %d [%.2f, %.2f, %.2f] -> [%.3f, %.3f, %.4f]\n', t_idx, ...
        tgt_3(t_idx,1:3), err_3(t_idx,:));
end
fprintf(fid, '三维 %d dB 阈值点云体素数 %d\n', lvl_pc, numel(x_pt));
fprintf(fid, '三维体数据峰值 %.3f dB，最小值 %.3f dB\n', max(db_3(:)), min(db_3(:)));
fprintf(fid, '距离压缩解析式与 FFT 的最大相对偏差 %.2e\n', err_range);
fclose(fid);

fprintf('图件写入 %s\n', fig_dir);
