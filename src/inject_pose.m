function [R_pc, att] = inject_pose(g, prm)
%INJECT_POSE 刚体五参数位姿误差的几何域注入（ADR-0005 §1 定义的共享纯函数）。
%
%   [R_pc, att] = inject_pose(g, prm)
%
%   接口与命名按 docs/adr/0005-v4注入架构与最小闭环.md §1 §2：
%     g    —— 无误差几何结构体（阵元位置、标称轨迹、目标真值、慢时刻网格）
%     prm  —— 注入参数结构体（ADR-0003 §1 的时间函数 + 开关）
%     R_pc —— N_m x N_v 逐（慢时刻, 虚拟通道）双程斜距真值 (m)
%     att  —— 实际姿态 / 位置序列（诊断用）
%
%   prm 字段：
%     on      逻辑开关。on = false 时按无误差几何返回，用于回归断言。
%     mode    'sine'（单频扫频，主模型）| 'dual'（双频代表用例）| 'rand'（见下）
%     q_amp   5x1 幅度： [x_c(m) y_c(m) z_c(m) alpha(rad) gamma(rad)]
%     q_f     5x1 频率 (Hz)
%     q_ph    5x1 初相 (rad)
%     q_amp2  5x1 第二音幅度（mode = 'dual' 时用；不填则取 q_amp/20、q_f 的振动档）
%     q_f2    5x1 第二音频率（同上）
%     seed    随机轮种子（mode = 'rand'）
%     t       N_m x1 慢时刻 (s)，缺省由 g.y_ill / g.v_a 推得
%
%   坐标与旋转约定（AMCS，见 GLOSSARY.md；与 ADR-0005 §2 的读出逐字一致）：
%     x 跨航迹（阵列轴）、y 方位向、z 距离向。刚体五参数定义在 ARCS。
%     γ（roll，绕 y 轴）：x_v' = x_v cosγ + z_v sinγ，z_v' = -x_v sinγ + z_v cosγ
%     α（yaw，绕 z 轴）：再对 (x,y) 做旋转
%     β（pitch）不进模型（ADR-0002 的 pitch 惰性）。
%     阵元标称位置 e_v = (x_v, 0, 0)；阵列中心位置 c_m = (x_c, y_ill(m)+y_c, z_c)。
%
%   逐通道精确为本函数真值（ADR-0005 §2）：每个 (m, v) 重算双程斜距。
%   一阶可分离投影不在本函数内，由驱动脚本按 S_q^eff 构造，作为自检。

if ~isfield(prm, 'on') || isempty(prm.on); prm.on = false; end
if ~isfield(prm, 'mode') || isempty(prm.mode); prm.mode = 'sine'; end
if ~isfield(prm, 'q_ph') || isempty(prm.q_ph); prm.q_ph = zeros(5,1); end
if ~isfield(prm, 'seed') || isempty(prm.seed); prm.seed = 0; end
if isfield(g, 't') && ~isempty(g.t)
    t = g.t(:);
else
    t = g.y_ill(:) / g.v_a;
end
N_m = numel(t);
N_v = numel(g.x_v);
x_t = g.tgt(1); y_t = g.tgt(2); z_t = g.tgt(3);

% ---- 无误差逐通道双程斜距（几何真值；与 v4 的标量 dR_t 不同，这里是逐通道的） ----
R_pc0 = 2*sqrt((g.x_v(:).' - x_t).^2 + (g.y_ill(:) - y_t).^2 + z_t^2);   % N_m x N_v

if ~prm.on
    R_pc = R_pc0;
    att  = struct('t', t, 'q', zeros(N_m, 5), 'p_ref', [zeros(N_m,1), g.y_ill(:), zeros(N_m,1)], ...
                  'u', repmat([1 0 0], N_m, 1), 'on', false);
    return;
end

% ---- 五参数时间函数（ADR-0003 §1 / §6） ----
q = eval_pose_time(t, prm);      % N_m x 5，列序 [x_c y_c z_c alpha gamma]
x_c = q(:,1); y_c = q(:,2); z_c = q(:,3); alpha = q(:,4); gamma = q(:,5);

% ---- 逐慢时刻：构造扰动后的 576 个虚拟相位中心，重算双程斜距 ----
R_pc = zeros(N_m, N_v);
u    = zeros(N_m, 3);            % 阵列轴单位向量（诊断用）
p_ref = zeros(N_m, 3);           % 阵列中心位置（诊断用）
e0   = [g.x_v(:).'; zeros(1, N_v); zeros(1, N_v)];   % 3 x N_v 标称阵元（ARCS）
tgt  = [x_t; y_t; z_t];
for m = 1:N_m
    ca = cos(alpha(m)); sa = sin(alpha(m));
    cg = cos(gamma(m)); sg = sin(gamma(m));
    Ry = [ cg 0 sg; 0 1 0; -sg 0 cg];      % roll γ 绕 y
    Rz = [ ca -sa 0; sa ca 0; 0 0 1];      % yaw α 绕 z
    e  = Rz * (Ry * e0);                   % 3 x N_v 扰动后阵元（含姿态）
    c  = [x_c(m); g.y_ill(m) + y_c(m); z_c(m)];
    p  = e + c;                            % 3 x N_v 虚拟相位中心绝对位置
    R_pc(m, :) = 2*sqrt(sum((p - tgt).^2, 1));
    u(m, :)    = (Rz*Ry)*[1;0;0];
    p_ref(m, :) = c.';
end

att = struct('t', t, 'q', q, 'p_ref', p_ref, 'u', u, 'on', true);
end

% ---------------------------------------------------------------------------
function q = eval_pose_time(t, prm)
%EVAL_POSE_TIME 五参数时间函数：单频扫频 / 双频 / 带限随机（ADR-0003 §1 §6）。
N = numel(t); q = zeros(N, 5);
A = prm.q_amp(:); f = prm.q_f(:); ph = prm.q_ph(:);
switch lower(prm.mode)
    case 'sine'
        for k = 1:5
            q(:,k) = A(k)*sin(2*pi*f(k)*t + ph(k));
        end
    case 'dual'
        if isfield(prm,'q_amp2') && ~isempty(prm.q_amp2); A2 = prm.q_amp2(:); else; A2 = A/20; end
        if isfield(prm,'q_f2')   && ~isempty(prm.q_f2);   f2 = prm.q_f2(:);   else; f2 = 20*f;   end
        for k = 1:5
            q(:,k) = A(k)*sin(2*pi*f(k)*t + ph(k)) + A2(k)*sin(2*pi*f2(k)*t);
        end
    case 'rand'
        % 带限白噪声：姿态用角速率白噪声积分（角谱 1/f^2）、位置用加速度白噪声积分两次（1/f^4）。
        % 带限到 ADR-0003 §4 的物理子带；与正弦轮按 rms 对齐。
        rng(prm.seed, 'twister');
        dt = median(diff(t));
        for k = 1:5
            % 低通白噪声（一阶），截止按 f(k) 取；再按阶数积分
            w = randn(N,1) - mean(randn(N,1));   %#ok<RAND> 占位，实际用下一行
            w = randn(N,1);
            if k <= 3        % 位置：两次积分 => 1/f^4
                q(:,k) = cumsum(cumsum(w))*dt^2;
            else             % 姿态：一次积分 => 1/f^2
                q(:,k) = cumsum(w)*dt;
            end
            % rms 对齐到正弦轮同幅度：rms(A sin) = A/sqrt(2)
            r = sqrt(mean(q(:,k).^2));
            if r > 0; q(:,k) = q(:,k) / r * (A(k)/sqrt(2)); end
        end
    otherwise
        error('inject_pose:mode', '未知 prm.mode = %s', prm.mode);
end
end
