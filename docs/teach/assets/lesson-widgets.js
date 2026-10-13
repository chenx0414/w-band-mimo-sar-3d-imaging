/* lesson-widgets.js —— /teach 工作区共享交互组件
 *
 * 组件 1：残差计算器      <div class="widget" data-widget="residual-calc"></div>
 * 组件 2：选择题（等长选项）<div class="quiz" data-quiz> … </div>
 *
 * 纯原生 JS，无依赖，离线可用，打印友好。 */

(function () {
  const LAMBDA = 0.0032029;      // 中心波长 (m)，对应 f_c = 93.6 GHz
  const KC = 2 * Math.PI / LAMBDA;

  /* ---------- 组件 1：双程路差 / 相位残差计算器 ---------- */
  function twoWayPath(D, R) { return (D * D) / (4 * R); }          // 双程路差 (m)
  function twoWayPhase(D, R) { return KC * twoWayPath(D, R); }     // 双程相位 (rad)

  function fmtPi(x) {                       // 0.785 → "π/4"
    if (x <= 0) return "0";
    const d = Math.PI / x;
    return "π/" + (Math.abs(d - Math.round(d)) < 0.05 ? Math.round(d) : d.toFixed(1));
  }

  function buildResidualCalc(host) {
    host.innerHTML = `
      <h4>残差计算器：双程路差 = D² / (4R)</h4>
      <div class="slider-row">
        <label for="rc-R">作用距离 R</label>
        <input id="rc-R" type="range" min="500" max="20000" step="100" value="5000">
        <output id="rc-Rv">5000 m</output>
      </div>
      <div class="slider-row">
        <label for="rc-D">等效长度 D</label>
        <input id="rc-D" type="range" min="0.2" max="16" step="0.1" value="4">
        <output id="rc-Dv">4.00 m</output>
      </div>
      <div class="readout">
        <div class="row"><span>双程路差 ΔR</span><span class="v" id="rc-dr"></span></div>
        <div class="row"><span>以波长表示</span><span class="v" id="rc-lam"></span></div>
        <div class="row"><span>双程相位残差 Φ</span><span class="v" id="rc-ph"></span></div>
        <div class="row"><span>菲涅尔门限 Φ ≤ π/2</span><span class="v" id="rc-g1"></span></div>
        <div class="row"><span>收发等效门限 Φ ≤ π/8</span><span class="v" id="rc-g2"></span></div>
        <div class="row"><span>非聚焦有效孔径 L_e = √(Rλ)</span><span class="v" id="rc-le"></span></div>
        <div class="row"><span>该 D 的方位分辨率 ρ_a = Rλ/(2D)</span><span class="v" id="rc-rho"></span></div>
      </div>`;

    const R = host.querySelector("#rc-R"), D = host.querySelector("#rc-D");
    function draw() {
      const r = +R.value, d = +D.value;
      const dr = twoWayPath(d, r), ph = twoWayPhase(d, r);
      host.querySelector("#rc-Rv").textContent = r + " m";
      host.querySelector("#rc-Dv").textContent = d.toFixed(2) + " m";
      host.querySelector("#rc-dr").textContent = (dr * 1e3).toFixed(3) + " mm";
      host.querySelector("#rc-lam").textContent = "λ / " + (LAMBDA / dr).toFixed(1);
      host.querySelector("#rc-ph").textContent = ph.toFixed(3) + " rad  (" + fmtPi(ph) + ")";
      host.querySelector("#rc-g1").innerHTML = ph <= Math.PI / 2
        ? '<span class="badge pass">通过</span>' : '<span class="badge fail">不通过</span>';
      host.querySelector("#rc-g2").innerHTML = ph <= Math.PI / 8
        ? '<span class="badge pass">通过</span>' : '<span class="badge fail">不通过</span>';
      const Le = Math.sqrt(r * LAMBDA);
      host.querySelector("#rc-le").textContent = Le.toFixed(3) + " m（ρ_a = " + (Le / 2).toFixed(3) + " m）";
      host.querySelector("#rc-rho").textContent = (r * LAMBDA / (2 * d)).toFixed(3) + " m";
    }
    R.addEventListener("input", draw); D.addEventListener("input", draw); draw();
  }

  /* ---------- 组件 2：选择题（等长选项） ---------- */
  function wireQuiz(quiz) {
    quiz.querySelectorAll(".q").forEach(q => {
      const opts = [...q.querySelectorAll(".opt")];
      const fb = q.querySelector(".fb");
      const correct = +q.dataset.answer;          // 1-based
      const why = q.dataset.why || "";
      opts.forEach((b, i) => {
        b.addEventListener("click", () => {
          opts.forEach(o => o.classList.remove("correct", "wrong"));
          if (i + 1 === correct) { b.classList.add("correct"); fb.textContent = "对。" + why; }
          else { b.classList.add("wrong"); opts[correct - 1].classList.add("correct");
                 fb.textContent = "再想一次。" + why; }
        });
      });
    });
  }

  /* ---------- 组件 3：两叉架构参数计算器 ---------- */
  function buildBranchCalc(host) {
    const LAM = 0.0032029;   // 中心波长 (m)，f_c = 93.6 GHz
    const R0 = 4997.0;       // 零多普勒斜距 (m)
    const DY = 0.015625;     // 原始沿航迹采样间隔 (m)
    const LE = Math.sqrt(R0 * LAM);   // 非聚焦有效孔径 (m)

    host.innerHTML = `
      <h4>两根旋钮：给定 (W, Δ)，预测四个量</h4>
      <div class="slider-row">
        <label for="bc-W">求和窗口 W</label>
        <input id="bc-W" type="range" min="0.1" max="8" step="0.05" value="0.5">
        <output id="bc-Wv"></output>
      </div>
      <div class="slider-row">
        <label for="bc-D">取样步长 Δ</label>
        <input id="bc-D" type="range" min="0.05" max="4" step="0.05" value="0.25">
        <output id="bc-Dv"></output>
      </div>
      <div class="readout">
        <div class="row"><span>① 窗口边缘双程相位 Φ</span><span class="v" id="bc-ph"></span></div>
        <div class="row"><span>　 相位保住？（Φ ≤ π/2）</span><span class="v" id="bc-gate"></span></div>
        <div class="row"><span>② 粗图（再求和到 L<sub>e</sub>）</span><span class="v" id="bc-coarse"></span></div>
        <div class="row"><span>③ 细图（≈ 0.36W，只看 W）</span><span class="v" id="bc-fine"></span></div>
        <div class="row"><span>④ 数据压缩比</span><span class="v" id="bc-comp"></span></div>
        <div class="row"><span>抗混叠（W ≥ 2Δ）</span><span class="v" id="bc-aa"></span></div>
      </div>`;

    const W = host.querySelector("#bc-W"), D = host.querySelector("#bc-D");
    function draw() {
      const w = +W.value, d = +D.value;
      const ph = Math.PI * w * w / (2 * R0 * LAM);       // 边缘双程相位 (rad)
      host.querySelector("#bc-Wv").textContent = w.toFixed(2) + " m";
      host.querySelector("#bc-Dv").textContent = d.toFixed(2) + " m";
      host.querySelector("#bc-ph").textContent = ph.toFixed(3) + " rad (" + fmtPi(ph) + ")";
      host.querySelector("#bc-gate").innerHTML = ph <= Math.PI / 2
        ? '<span class="badge pass">保住</span>' : '<span class="badge fail">已毁</span>';
      host.querySelector("#bc-coarse").textContent = (LE / 2).toFixed(2) + " m（与 W 无关）";
      host.querySelector("#bc-fine").textContent = (0.363 * w).toFixed(3) + " m";
      host.querySelector("#bc-comp").textContent = (d / DY).toFixed(0) + " ×";
      host.querySelector("#bc-aa").innerHTML = w >= 2 * d
        ? '<span class="badge pass">满足</span>' : '<span class="badge fail">不足</span>';
    }
    W.addEventListener("input", draw); D.addEventListener("input", draw); draw();
  }

  document.addEventListener("DOMContentLoaded", () => {
    document.querySelectorAll('[data-widget="residual-calc"]').forEach(buildResidualCalc);
    document.querySelectorAll('[data-widget="branch-calc"]').forEach(buildBranchCalc);
    document.querySelectorAll(".quiz[data-quiz]").forEach(wireQuiz);
  });
})();
