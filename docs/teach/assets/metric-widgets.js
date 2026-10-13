/* metric-widgets.js —— /teach 工作区共享交互组件（第二组：show-me 里的各个指标）
 *
 * 组件 4：参数链计算器        <div class="widget" data-widget="param-chain"></div>
 * 组件 5：窗形 → −3 dB 全宽   <div class="widget" data-widget="window-width"></div>
 * 组件 6：等效孔径计算器      <div class="widget" data-widget="aperture-calc"></div>
 * 组件 7：幅宽（抽取硬边界）  <div class="widget" data-widget="alias-calc"></div>
 * 组件 8：旁瓣扫描（Δ → PSLR）<div class="widget" data-widget="pslr-scan"></div>
 * 组件 9：三口径对照器        <div class="widget" data-widget="spec-axes"></div>
 *
 * 纯原生 JS，无依赖，离线可用，打印友好。
 * 所有项目实测数字取自 output/show-me/data/v5_scan.csv（src/imaging_simulation_matlab_v5.m 一次实跑）。 */

(function () {
  /* ---------- 项目常量与实测表 ---------- */
  const P = {
    f_c: 93.6e9, H_p: 5000, v_a: 41.6666667, f_prf: 66e3, N_slot: 24,
    dy: 0.015625, x_t: -5.0, z_t: 5000 - 3.0,
    rho_spec: 1.000, N_spec_dwell: 33855
  };
  P.lambda = 299792458 / P.f_c;
  P.f_snap = P.f_prf / P.N_slot;
  P.theta_az = P.lambda * P.f_snap / (2 * P.v_a);
  P.D_az = 0.886 * P.lambda / P.theta_az;
  P.L_illum = 2 * P.H_p * Math.tan(P.theta_az / 2);
  P.N_illum = 2 * Math.floor(P.L_illum / P.dy / 2) + 1;
  P.R0 = Math.sqrt(P.x_t * P.x_t + P.z_t * P.z_t);
  P.Le = Math.sqrt(P.R0 * P.lambda);

  // W 四个工作点（Δ = W/4）的实测：下传点数、ω-k 细图、BP 细图、幅宽、旁瓣
  const SCAN = [
    { W: 0.5, D: 0.125, N: 4228, fine: 0.1747, bp: 0.1806, sw: 30.0, psl: -46.1 },
    { W: 1.0, D: 0.25,  N: 2112, fine: 0.3492, bp: 0.3646, sw: 16.0, psl: -40.1 },
    { W: 2.0, D: 0.5,   N: 1054, fine: 0.6983, bp: 0.7283, sw: 8.0,  psl: -35.4 },
    { W: 4.0, D: 1.0,   N: 525,  fine: 1.4001, bp: 1.4073, sw: 4.0,  psl: -2.9 }
  ];

  const num = (v, n = 3) => v.toFixed(n);
  const fixed = (v, n) => v.toFixed(n);
  function fmtPi(x) {
    if (!(x > 0)) return "0";
    const d = Math.PI / x;
    return "π/" + (Math.abs(d - Math.round(d)) < 0.05 ? Math.round(d) : d.toFixed(1));
  }
  const badge = ok => ok ? '<span class="badge pass">通过</span>' : '<span class="badge fail">不通过</span>';

  /* ---------- 通用：滑块行 ---------- */
  function slider(host, id, label, min, max, step, val, unit, digits) {
    return `<div class="slider-row">
      <label for="${id}">${label}</label>
      <input id="${id}" type="range" min="${min}" max="${max}" step="${step}" value="${val}">
      <output id="${id}v">${(+val).toFixed(digits)} ${unit}</output>
    </div>`;
  }
  function wire(host, ids, draw) {
    ids.forEach(id => host.querySelector('#' + id).addEventListener('input', draw));
    draw();
  }

  /* ---------- 组件 4：参数链计算器 ---------- */
  function buildParamChain(host) {
    host.innerHTML = `
      <h4>从方案输入推到仿真参数（每一步都自己算一遍）</h4>
      ${slider(host, 'pc-fc', '载频 f<sub>c</sub> (GHz)', 70, 110, 0.1, 93.6, 'GHz', 1)}
      ${slider(host, 'pc-H', '平台高度 H<sub>p</sub> (m)', 1000, 12000, 100, 5000, 'm', 0)}
      ${slider(host, 'pc-v', '沿航迹速度 v<sub>a</sub> (m/s)', 20, 120, 0.0001, 41.6667, 'm/s', 4)}
      ${slider(host, 'pc-Ns', 'TDMA 时隙数 N<sub>slot</sub>', 4, 64, 1, 24, '', 0)}
      <div class="readout">
        <div class="row"><span>λ = c / f<sub>c</sub></span><span class="v" id="pc-lam"></span></div>
        <div class="row"><span>f<sub>snap</sub> = f<sub>PRF</sub> / N<sub>slot</sub></span><span class="v" id="pc-fsn"></span></div>
        <div class="row"><span>θ<sub>az</sub> = λ f<sub>snap</sub> / (2 v<sub>a</sub>)</span><span class="v" id="pc-th"></span></div>
        <div class="row"><span>D<sub>az</sub> = 0.886 λ / θ<sub>az</sub></span><span class="v" id="pc-daz"></span></div>
        <div class="row"><span>L<sub>illum</sub> = 2 H<sub>p</sub> tan(θ<sub>az</sub>/2)</span><span class="v" id="pc-lil"></span></div>
        <div class="row"><span>N<sub>illum</sub> = 2⌊L<sub>illum</sub>/2d<sub>y</sub>⌋ + 1</span><span class="v" id="pc-ni"></span></div>
        <div class="row"><span>L<sub>e</sub> = √(R₀λ)　（R₀ = √(x²+z²)）</span><span class="v" id="pc-le"></span></div>
        <div class="row stack"><span>d<sub>y</sub> 与 v<sub>a</sub>/f<sub>snap</sub> 为什么不同？</span><span class="v" id="pc-dy"></span></div>
      </div>`;
    function draw() {
      const fc = +host.querySelector('#pc-fc').value * 1e9;
      const H = +host.querySelector('#pc-H').value, v = +host.querySelector('#pc-v').value;
      const Ns = +host.querySelector('#pc-Ns').value;
      const lam = 299792458 / fc, fsn = 66e3 / Ns;
      const th = lam * fsn / (2 * v), daz = 0.886 * lam / th;
      const Lil = 2 * H * Math.tan(th / 2), Ni = 2 * Math.floor(Lil / P.dy / 2) + 1;
      const R0 = Math.sqrt(P.x_t ** 2 + P.z_t ** 2), Le = Math.sqrt(R0 * lam);
      host.querySelector('#pc-fcv').textContent = (+host.querySelector('#pc-fc').value).toFixed(1) + ' GHz';
      host.querySelector('#pc-Hv').textContent = H + ' m';
      host.querySelector('#pc-vv').textContent = v.toFixed(4) + ' m/s';
      host.querySelector('#pc-Nsv').textContent = Ns;
      host.querySelector('#pc-lam').textContent = (lam * 1e3).toFixed(4) + ' mm';
      host.querySelector('#pc-fsn').textContent = fsn.toFixed(0) + ' Hz';
      host.querySelector('#pc-th').textContent = th.toFixed(6) + ' rad = ' + (th * 180 / Math.PI).toFixed(3) + '°';
      host.querySelector('#pc-daz').textContent = (daz * 1e3).toFixed(3) + ' mm';
      host.querySelector('#pc-lil').textContent = Lil.toFixed(3) + ' m';
      host.querySelector('#pc-ni').textContent = Ni + ' 快照';
      host.querySelector('#pc-le').textContent = Le.toFixed(4) + ' m　(R₀ = ' + R0.toFixed(3) + ' m)';
      const dyIdeal = v / fsn, err = (P.dy / dyIdeal - 1) * 100;
      host.querySelector('#pc-dy').innerHTML = Math.abs(err) < 0.5
        ? '<span class="badge pass">与 v<sub>a</sub>/f<sub>snap</sub> 一致</span>'
        : `<span class="badge warn">差 ${err.toFixed(2)}%</span> ` +
          `<b>不是舍入，是继承来的设计常量</b>：d<sub>y</sub>=1/64 m 来自旧版「10 m / 641 点」设计` +
          `（10 m/640 = 15.625 mm）；孔径加长到 12 m 时没有重算间隔，反而<b>用它定点数</b>` +
          `（12×64+1 = 769）。物理精确值 v<sub>a</sub>/f<sub>snap</sub> = 1/66 m = 15.1515 mm，` +
          `隐含速度 ${(P.dy * fsn).toFixed(3)} m/s。影响面与不影响的量见 <a href="../lessons/0003-parameter-chain.html">课程 0003</a> §3。`;
    }
    wire(host, ['pc-fc', 'pc-H', 'pc-v', 'pc-Ns'], draw);
  }

  /* ---------- 组件 5：窗形 → −3 dB 全宽 ---------- */
  const WINDOWS = {
    rect:     { name: '矩形 rect',   f: () => 1.0,                                              deg: 'W（退化）' },
    hann:     { name: 'Hann',        f: u => 0.5 + 0.5 * Math.cos(2 * Math.PI * u),             deg: '0.3635 W' },
    hamming:  { name: 'Hamming',     f: u => 0.54 + 0.46 * Math.cos(2 * Math.PI * u),           deg: '0.3810 W' },
    blackman: { name: 'Blackman',    f: u => 0.42 + 0.5 * Math.cos(2 * Math.PI * u) + 0.08 * Math.cos(4 * Math.PI * u), deg: '0.2892 W' }
  };
  function buildWindowWidth(host) {
    const opts = Object.entries(WINDOWS).map(([k, w]) =>
      `<label style="display:inline-flex;gap:.35rem;align-items:center;margin-right:1rem;font-size:.9rem">
        <input type="radio" name="ww" value="${k}" ${k === 'hann' ? 'checked' : ''}> ${w.name}</label>`).join('');
    host.innerHTML = `
      <h4>窗形 → −3 dB 全宽系数（细图 = 系数 × W）</h4>
      <div style="margin:.2rem 0 .9rem">${opts}</div>
      ${slider(host, 'ww-W', '窗长 W (m)', 0.2, 4, 0.05, 1.0, 'm', 2)}
      <div class="readout">
        <div class="row"><span>解析 −3 dB 全宽系数</span><span class="v" id="ww-c"></span></div>
        <div class="row"><span>细图 ρ<sub>细</sub> = 系数 × W</span><span class="v" id="ww-rho"></span></div>
        <div class="row stack"><span>独立 BP 实测（Python，本机复算）</span><span class="v" id="ww-bp"></span></div>
        <div class="row stack"><span>项目 ω-k 实测（MATLAB）</span><span class="v" id="ww-ok"></span></div>
      </div>
      <div class="note" style="margin-bottom:0">矩形窗的 PSF 就是窗本身，整窗都在 −3 dB 之上，
      所以“−3 dB 全宽 = W”，<b>不是 0.89W</b>。0.89 是 sinc 主瓣的系数，套不到两叉架构上。</div>`;
    function coeff(kind) {
      if (kind === 'rect') return 1.0;
      const f = WINDOWS[kind].f, tgt = Math.pow(10, -3 / 20);
      let lo = 0, hi = 0.5;
      for (let i = 0; i < 60; i++) { const m = (lo + hi) / 2; if (f(m) > tgt) lo = m; else hi = m; }
      return 2 * lo;
    }
    function draw() {
      const kind = host.querySelector('input[name=ww]:checked').value;
      const W = +host.querySelector('#ww-W').value, c = coeff(kind);
      const rho = c * W;
      host.querySelector('#ww-Wv').textContent = W.toFixed(2) + ' m';
      host.querySelector('#ww-c').textContent = c.toFixed(4) + ' W';
      host.querySelector('#ww-rho').textContent = rho.toFixed(4) + ' m';
      const near = SCAN.reduce((a, b) => Math.abs(b.W - W) < Math.abs(a.W - W) ? b : a);
      host.querySelector('#ww-bp').textContent =
        Math.abs(near.W - W) < 0.01 ? near.bp.toFixed(4) + ' m（该 W 的 BP，Hann）' : '（该 W 未实测）';
      host.querySelector('#ww-ok').textContent =
        Math.abs(near.W - W) < 0.01 ? near.fine.toFixed(4) + ' m（该 W 的 ω-k，Hann）' : '（该 W 未实测）';
    }
    host.querySelectorAll('input[name=ww]').forEach(r => r.addEventListener('change', draw));
    wire(host, ['ww-W'], draw);
  }

  /* ---------- 组件 6：等效孔径计算器 ---------- */
  function buildAperture(host) {
    host.innerHTML = `
      <h4>一次求和把孔径位置翻译成了多普勒频率</h4>
      ${slider(host, 'ap-W', '求和窗长 W (m)', 0.2, 4, 0.05, 1.0, 'm', 2)}
      <div class="readout">
        <div class="row"><span>细图 ρ<sub>细</sub> = 0.3635 W</span><span class="v" id="ap-rho"></span></div>
        <div class="row"><span>等效衍射孔径 L<sub>eq</sub> = 0.72 λR / ρ<sub>细</sub></span><span class="v" id="ap-leq"></span></div>
        <div class="row"><span>解析式 2λR / W</span><span class="v" id="ap-l2"></span></div>
        <div class="row"><span>方案口径的 12 m 子孔径：是它的几倍？</span><span class="v" id="ap-ratio"></span></div>
        <div class="row stack"><span>对比：等数据基线的长度 N<sub>st</sub>·d<sub>y</sub></span><span class="v" id="ap-lb"></span></div>
        <div class="row"><span>窗口边缘双程相位 Φ = πW²/(2Rλ)</span><span class="v" id="ap-ph"></span></div>
      </div>
      <div class="warn" style="margin-bottom:0">L<sub>eq</sub> 与 N<sub>st</sub>·d<sub>y</sub> 在本项目参数下只差 3%
      （因为 Δ = W/4，且 L<sub>illum</sub>·d<sub>y</sub> ≈ 2λR/4）。<b>两者概念不同，不要当成同一个量。</b></div>`;
    function draw() {
      const W = +host.querySelector('#ap-W').value;
      const rho = 0.36346 * W, Leq = 0.7197 * P.lambda * P.R0 / rho;
      const k = P.lambda * P.R0;
      const near = SCAN.reduce((a, b) => Math.abs(b.W - W) < Math.abs(a.W - W) ? b : a);
      host.querySelector('#ap-Wv').textContent = W.toFixed(2) + ' m';
      host.querySelector('#ap-rho').textContent = rho.toFixed(4) + ' m';
      host.querySelector('#ap-leq').textContent = Leq.toFixed(2) + ' m';
      host.querySelector('#ap-l2').textContent = (2 * k / W).toFixed(2) + ' m';
      host.querySelector('#ap-ratio').textContent = (Leq / 12).toFixed(2) + ' ×（12 m 基线）';
      host.querySelector('#ap-lb').textContent = Math.abs(near.W - W) < 0.01
        ? (near.N * P.dy).toFixed(2) + ' m（W=' + near.W + ' 工作点）' : '（该 W 未实测）';
      const ph = Math.PI * W * W / (2 * P.R0 * P.lambda);
      host.querySelector('#ap-ph').textContent = ph.toFixed(4) + ' rad (' + fmtPi(ph) + ')';
    }
    wire(host, ['ap-W'], draw);
  }

  /* ---------- 组件 7：幅宽（抽取硬边界） ---------- */
  function buildAlias(host) {
    host.innerHTML = `
      <h4>抽取步长 Δ 的三重后果：幅宽 / 压缩 / 抗混叠</h4>
      ${slider(host, 'al-D', '抽取步长 Δ (m)', 0.05, 2, 0.05, 0.25, 'm', 2)}
      ${slider(host, 'al-W', '求和窗长 W (m)', 0.2, 4, 0.05, 1.0, 'm', 2)}
      <div class="readout">
        <div class="row"><span>可用幅宽 ±λR / (4Δ)</span><span class="v" id="al-sw"></span></div>
        <div class="row"><span>数据压缩比 = Δ / d<sub>y</sub></span><span class="v" id="al-comp"></span></div>
        <div class="row"><span>抗混叠判据 W ≥ 2Δ</span><span class="v" id="al-aa"></span></div>
        <div class="row"><span>相位判据 Φ ≤ π/2（等价 W ≤ L<sub>e</sub>）</span><span class="v" id="al-ph"></span></div>
        <div class="row"><span>细图 ρ<sub>细</sub> = 0.3635 W（不看 Δ）</span><span class="v" id="al-rho"></span></div>
      </div>
      <div class="key" style="margin-bottom:0">幅宽是<b>硬边界</b>：与滤波器好坏无关。目标偏出 ±λR/(4Δ) 后，
      它的方位多普勒超过抽取后的 Nyquist 频率，会折成与主瓣等高的镜像。</div>`;
    function draw() {
      const D = +host.querySelector('#al-D').value, W = +host.querySelector('#al-W').value;
      const sw = P.lambda * P.R0 / (4 * D);
      host.querySelector('#al-Dv').textContent = D.toFixed(2) + ' m';
      host.querySelector('#al-Wv').textContent = W.toFixed(2) + ' m';
      host.querySelector('#al-sw').textContent = '±' + sw.toFixed(2) + ' m';
      host.querySelector('#al-comp').textContent = (D / P.dy).toFixed(1) + ' ×';
      host.querySelector('#al-aa').innerHTML = W >= 2 * D ? badge(true) + '　(W/Δ = ' + (W / D).toFixed(1) + ')'
                                                          : badge(false) + '　(W/Δ = ' + (W / D).toFixed(1) + ')';
      const ph = Math.PI * W * W / (2 * P.R0 * P.lambda);
      host.querySelector('#al-ph').innerHTML = ph <= Math.PI / 2 ? badge(true) + '　(' + fmtPi(ph) + ')'
                                                                : badge(false) + '　(' + fmtPi(ph) + ')';
      host.querySelector('#al-rho').textContent = (0.36346 * W).toFixed(4) + ' m';
    }
    wire(host, ['al-D', 'al-W'], draw);
  }

  /* ---------- 组件 8：旁瓣扫描（Δ → PSLR） ---------- */
  const PSLR_V5 = [[0.125, -46.1], [0.25, -40.1], [0.5, -35.4], [1.0, -2.9]];      // 本报告
  const PSLR_DS = [[0.172, -43.8], [0.344, -39.1], [0.689, -10.3], [1.377, -2.9]]; // 抗混叠专项
  function lerp(tbl, x) {
    if (x <= tbl[0][0]) return tbl[0][1];
    if (x >= tbl[tbl.length - 1][0]) return tbl[tbl.length - 1][1];
    for (let i = 1; i < tbl.length; i++) {
      if (x <= tbl[i][0]) {
        const t = (x - tbl[i - 1][0]) / (tbl[i][0] - tbl[i - 1][0]);
        return tbl[i - 1][1] + t * (tbl[i][1] - tbl[i - 1][1]);
      }
    }
  }
  function buildPslr(host) {
    host.innerHTML = `
      <h4>旁瓣随抽取步长抬升（两套实现的实测，对数插值）</h4>
      ${slider(host, 'ps-D', '抽取步长 Δ (m)', 0.05, 1.5, 0.005, 0.25, 'm', 3)}
      <div class="readout">
        <div class="row"><span>本报告（V5，W = 4Δ）</span><span class="v" id="ps-v5"></span></div>
        <div class="row"><span>抗混叠专项（design_antialias_azimuth）</span><span class="v" id="ps-ds"></span></div>
        <div class="row stack"><span>两者之差</span><span class="v" id="ps-gap"></span></div>
        <div class="row"><span>−40 dB 经验线</span><span class="v" id="ps-l40"></span></div>
      </div>
      <div class="warn" style="margin-bottom:0"><b>比较必须把 Δ 对齐。</b>专项的原始值 −10.3 dB 对应 Δ = 0.689 m，
      不能直接与本报告的 −35.4 dB（Δ = 0.500 m）相减 —— 两者相差 1.38 倍，而这一段是陡变段
      （专项实测每米 Δ 变化约 84 dB）。把专项表插值到同一 Δ 后，<b>最大差 9.3 dB</b>（Δ = 0.5 m），
      两端收窄到 1.6~4.1 dB。<b>陡变段上的旁瓣数值不能当设计依据。</b></div>`;
    function draw() {
      const D = +host.querySelector('#ps-D').value;
      const a = lerp(PSLR_V5, D), b = lerp(PSLR_DS, D);
      host.querySelector('#ps-Dv').textContent = D.toFixed(3) + ' m';
      host.querySelector('#ps-v5').textContent = a.toFixed(1) + ' dB';
      host.querySelector('#ps-ds').textContent = b.toFixed(1) + ' dB';
      host.querySelector('#ps-gap').textContent = Math.abs(a - b).toFixed(1) + ' dB'
        + (Math.abs(a - b) > 8 ? '　← 冲突区' : '');
      host.querySelector('#ps-l40').innerHTML = (a <= -40 && b <= -40) ? badge(true) : badge(false);
    }
    wire(host, ['ps-D'], draw);
  }

  /* ---------- 组件 9：三口径对照器 ---------- */
  function buildSpecAxes(host) {
    host.innerHTML = `
      <h4>同一个两叉，三种公平基线</h4>
      ${slider(host, 'sa-k', '工作点（W = 0.5 / 1 / 2 / 4 m）', 1, 4, 1, 2, '号', 0)}
      <div class="readout">
        <div class="row"><span>两叉细图（ω-k 实测）</span><span class="v" id="sa-fine"></span></div>
        <div class="row"><span>A 等孔径基线　L<sub>A</sub> = 2λR/W</span><span class="v" id="sa-la"></span></div>
        <div class="row stack"><span>　A 基线实测细图 → 偏差</span><span class="v" id="sa-da"></span></div>
        <div class="row"><span>B 等数据基线　L<sub>B</sub> = N<sub>st</sub>·d<sub>y</sub></span><span class="v" id="sa-lb"></span></div>
        <div class="row stack"><span>　B 基线实测细图 → 偏差</span><span class="v" id="sa-db"></span></div>
        <div class="row stack"><span>C 覆盖整驻留所需下传量</span><span class="v" id="sa-c"></span></div>
      </div>
      <div class="key" style="margin-bottom:0">口径 A 与 B 都<b>打平</b>（≤3.8%），说明压缩不损失分辨率；
      只有口径 C 有 16× 优势。所以「两叉比 12 m 基线好 5.5 倍」是<b>大孔径打小孔径</b>，
      不是算法更强。</div>`;
    // A / B 基线的实测值（v5_scan.csv 第 7、8 列）
    const BASE = [[0.1795, 0.1745], [0.3589, 0.3477], [0.7142, 0.6880], [1.3729, 1.3473]];
    function draw() {
      const i = +host.querySelector('#sa-k').value - 1, s = SCAN[i];
      const rho = s.fine, LA = 2 * P.lambda * P.R0 / s.W, LB = s.N * P.dy;
      host.querySelector('#sa-kv').textContent = 'W = ' + s.W + ' m';
      host.querySelector('#sa-fine').textContent = rho.toFixed(4) + ' m　(余量 ' + (P.rho_spec / rho).toFixed(2) + '×)';
      host.querySelector('#sa-la').textContent = LA.toFixed(2) + ' m';
      host.querySelector('#sa-da').textContent = BASE[i][0].toFixed(4) + ' m　(' + ((BASE[i][0] - rho) / rho * 100).toFixed(1) + '%)';
      host.querySelector('#sa-lb').textContent = LB.toFixed(2) + ' m';
      host.querySelector('#sa-db').textContent = BASE[i][1].toFixed(4) + ' m　(' + ((BASE[i][1] - rho) / rho * 100).toFixed(1) + '%)';
      host.querySelector('#sa-c').textContent = s.N + ' 点（压缩 ' + (P.N_illum / s.N).toFixed(1) + '×）'
        + '　vs 普通方案 ' + P.N_illum + ' 点（1×）';
    }
    wire(host, ['sa-k'], draw);
  }

  document.addEventListener("DOMContentLoaded", () => {
    const map = {
      "param-chain": buildParamChain,
      "window-width": buildWindowWidth,
      "aperture-calc": buildAperture,
      "alias-calc": buildAlias,
      "pslr-scan": buildPslr,
      "spec-axes": buildSpecAxes
    };
    Object.entries(map).forEach(([k, fn]) =>
      document.querySelectorAll(`[data-widget="${k}"]`).forEach(fn));
  });
})();
