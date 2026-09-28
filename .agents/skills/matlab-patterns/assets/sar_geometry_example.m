%% 参数与三维系统模型：x 为方位向，y 为地距向，z 为高度向
% 演示参数，适配实际脚本时替换；R_ref^2 = H_p^2 + Y_ref^2。
H_p   = 3e3;                                    % 平台高度 (m)，示例值
R_ref = 5e3;                                    % 最近斜距 (m)，示例值
L_a   = 6e3;                                    % 展示航线长度 (m)
assert(R_ref > H_p && H_p > 0, '斜距必须大于正的平台高度。');
Y_ref = sqrt(R_ref^2 - H_p^2);                  % 目标地距 (m)
p_tx  = [0, 0, H_p];                            % 平台位置 [x,y,z] (m)
p_tgt = [0, Y_ref, 0];                          % 目标位置 [x,y,z] (m)
p_sub = [0, 0, 0];                              % 平台地面投影点 [x,y,z] (m)
L_ico = 0.12 * R_ref;                           % 放大飞机图标的长度尺度 (m)
V_jet = [1,0,0; -.7,.12,0; -.7,-.12,0; ...
    -.15,0,0; -.45,.8,0; -.45,-.8,0; ...
    -.6,0,0; -.9,.38,0; -.9,-.38,0; ...
    -.55,0,0; -.9,0,.4; -.9,0,0];               % 飞机局部顶点，每行 [x,y,z]，机头朝 +x
F_jet = [1,2,3; 4,5,6; 7,8,9; 10,11,12];        % 机身、主翼、尾翼与垂尾三角面索引
V_jet = V_jet * L_ico + p_tx;
t_inc = linspace(0, atan2(Y_ref, H_p), 40);     % 视线相对向下铅垂线的角度采样 (rad)
r_arc = 0.18 * H_p;                             % 角度标记圆弧半径 (m)
assert(abs(norm(p_tgt - p_tx) - R_ref) < 1e-9 * R_ref, '几何斜距不一致。');

% 绘图：飞机图标放大，场景坐标等比例；默认图窗显示，视觉检查可临时导出并清理。
figure('Name', 'SAR 三维系统模型', 'Color', 'w', 'Position', [100,100,1100,760]);
hold on;
patch([-L_a/2,L_a/2,L_a/2,-L_a/2], [-800,-800,Y_ref+900,Y_ref+900], ...
    [0,0,0,0], [0.85,0.91,0.85], 'FaceAlpha', 0.3, 'EdgeColor', 'none', ...
    'HandleVisibility', 'off');
h_path = plot3([-L_a/2,L_a/2], [0,0], [H_p,H_p], ...
    '-', 'Color', [0.1,0.35,0.7], 'LineWidth', 1.8);                % 航线图形句柄
quiver3(L_a/4, 0, H_p, L_a/8, 0, 0, 0, 'Color', [0.1,0.35,0.7], ...
    'LineWidth', 2, 'MaxHeadSize', 0.8, 'HandleVisibility', 'off');
h_jet = patch('Vertices', V_jet, 'Faces', F_jet, ...
    'FaceColor', [0.2,0.35,0.5], 'EdgeColor', [0.1,0.15,0.2]);      % 飞机图形句柄
h_tgt = plot3(p_tgt(1), p_tgt(2), p_tgt(3), 'p', 'MarkerSize', 16, ...
    'MarkerFaceColor', [0.9,0.25,0.15], 'MarkerEdgeColor', 'k');    % 目标图形句柄
h_los = plot3([0,0], [0,Y_ref], [H_p,0], '-', ...
    'Color', [0.85,0.25,0.15], 'LineWidth', 1.8);                   % 斜距视线图形句柄
h_aux = plot3([0,0,0], [0,0,Y_ref], [H_p,0,0], '--', ...
    'Color', [0.35,0.35,0.35], 'LineWidth', 1.2);                   % 高度与地距辅助线句柄
plot3([-L_a/2,L_a/2], [Y_ref,Y_ref], [0,0], ':', ...
    'Color', [0.5,0.5,0.5], 'HandleVisibility', 'off');
plot3(p_sub(1), p_sub(2), p_sub(3), 'ko', 'MarkerFaceColor', 'k', ...
    'HandleVisibility', 'off');
plot3(zeros(size(t_inc)), r_arc * sin(t_inc), H_p - r_arc * cos(t_inc), ...
    'Color', [0.6,0.2,0.65], 'LineWidth', 1.4, 'HandleVisibility', 'off');
text(0, -250, H_p+350, '飞机（图标放大）');
text(L_a/3, 0, H_p+220, '航向 / v_a');
text(0, Y_ref+220, 100, '目标');
text(0, -350, 100, '平台地面投影点');
text(0, -300, H_p/2, sprintf('H_p = %.1f km', H_p/1e3));
text(0, Y_ref/2, -250, sprintf('Y_{ref} = %.1f km', Y_ref/1e3));
text(0, Y_ref/2+180, H_p/2+180, sprintf('R_{ref} = %.1f km', R_ref/1e3));
text(0, r_arc*0.6, H_p-r_arc-150, '\theta（相对铅垂线）');
xlabel('x：方位向 (m)');
ylabel('y：地距向 (m)');
zlabel('z：高度向 (m)');
title('正侧视 SAR 三维几何模型');
legend([h_jet,h_path,h_tgt,h_los,h_aux], ...
    {'飞机','航线','目标','斜距视线','几何辅助线'}, 'Location', 'northeastoutside');
axis equal;
xlim([-L_a/2,L_a/2]);
ylim([-900,Y_ref+1200]);
zlim([-450,H_p+900]);
view(52, 26);
grid on;
box on;
set(gca, 'FontSize', 11, 'LineWidth', 1);
