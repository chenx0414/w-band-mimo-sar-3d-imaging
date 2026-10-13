#!/usr/bin/env python3
"""show-me 生成器：把曲线数据填进「沿航迹两步」HTML 的占位符。

数据（MATLAB 实跑产出，与 src/proto_azimuth_two_step.m 同一模型）：
  output/show-me/data/psf.csv    方位点扩展函数：y, 粗图, 地面细图
  output/show-me/data/ref.csv    聚焦参考：y, |I_聚焦|
  output/show-me/data/crit.csv   判据扫描：R_km, VPC 相位, 4 m 菲涅尔相位

用法：python tools/show_me_azimuth_two_step.py
产物：output/show-me/沿航迹两步_可行性与机理.html（原地替换占位符）
"""
import csv
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHOW = ROOT / "output" / "show-me"
DATA = SHOW / "data"
TEMPLATE = ROOT / "tools" / "show_me_azimuth_two_step.template.html"
HTML = SHOW / "沿航迹两步_可行性与机理.html"

DB_FLOOR = -45.0  # 曲线绘制下限 (dB)


def load(name):
    with open(DATA / name, encoding="utf-8") as f:
        rows = csv.reader(f)
        next(rows)
        return [[float(v) for v in row] for row in rows]


def project(pts, xlim, ylim, box, every=1):
    """把数据点线性映射到 SVG 坐标，返回 "x,y x,y ..." 字符串。"""
    x0, y0, x1, y1 = box
    (xa, xb), (ya, yb) = xlim, ylim
    out = []
    for i in range(0, len(pts), every):
        x, y = pts[i]
        px = x0 + (x - xa) / (xb - xa) * (x1 - x0)
        py = y1 - (y - ya) / (yb - ya) * (y1 - y0)
        out.append(f"{px:.1f},{py:.1f}")
    return " ".join(out)


def to_db(rows, col):
    """幅度 → dB（相对峰值）。"""
    peak = max(r[col] for r in rows)
    return [(r[0], max(DB_FLOOR, 20 * math.log10(max(r[col] / peak, 1e-9)))) for r in rows]


def main():
    if not DATA.is_dir():
        sys.exit(f"缺少数据目录：{DATA}")
    psf = load("psf.csv")
    ref = load("ref.csv")
    crit = load("crit.csv")
    tb = load("two_branch.csv")

    repl = {
        # 主图：±8 m，dB
        "{{PSF_COARSE}}": project(to_db(psf, 1), (-8, 8), (DB_FLOOR, 2), (70, 30, 880, 285), 4),
        "{{PSF_GROUND}}": project(to_db(psf, 2), (-8, 8), (DB_FLOOR, 2), (70, 30, 880, 285), 4),
        # 参考小图：±0.4 m
        "{{REF_FOCUSED}}": project(to_db(ref, 1), (-0.4, 0.4), (DB_FLOOR, 2), (70, 30, 880, 210), 2),
        # 判据图：横轴 log10(R_km) ∈ [log10 0.5, log10 20]，纵轴 0..16 rad
        "{{CRIT_VPC}}": project([(math.log10(r[0]), r[1]) for r in crit],
                                (math.log10(0.5), math.log10(20)), (0, 16), (70, 30, 880, 285), 2),
        "{{CRIT_FRES}}": project([(math.log10(r[0]), r[2]) for r in crit],
                                 (math.log10(0.5), math.log10(20)), (0, 16), (70, 30, 880, 285), 2),
        # 两叉架构：细图 vs W；压缩 vs 细图
        "{{TB_FINE}}": project([(r[0], r[4]) for r in tb], (0, 4.5), (0, 3.0), (70, 30, 880, 285)),
        "{{TB_COMP}}": project([(r[4], r[5]) for r in tb], (0, 1.6), (0, 140), (70, 30, 880, 285)),
    }

    html = TEMPLATE.read_text(encoding="utf-8")
    missing = [k for k in repl if k not in html]
    if missing:
        sys.exit(f"HTML 中找不到占位符：{missing}")
    for k, v in repl.items():
        html = html.replace(k, v)
    HTML.write_text(html, encoding="utf-8")

    # 自检：-3 dB 宽度（dB 域线性插值，与 MATLAB 侧同一算法）
    def width(rows, col):
        db = to_db(rows, col)
        i0 = max(range(len(db)), key=lambda i: db[i][1])

        def cross(seq):
            for (x1, y1), (x2, y2) in zip(seq[:-1], seq[1:]):
                if y1 > -3 >= y2:
                    return x1 + (x2 - x1) * (-3 - y1) / (y2 - y1)
            return None

        left = cross(list(reversed(db[: i0 + 1])))
        right = cross(db[i0:])
        return None if left is None or right is None else abs(right - left)

    print(f"已写入 {HTML.relative_to(ROOT)}")
    print(f"  自检宽度  coarse={width(psf,1):.3f} m  ground={width(psf,2):.3f} m  "
          f"focused={width(ref,1):.4f} m")


if __name__ == "__main__":
    main()
