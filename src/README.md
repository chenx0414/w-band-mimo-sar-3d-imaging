# 模块结构

四个文件夹是可插拔的独立模块，`run_ideal.m` 是唯一把它们接起来的地方。

| 目录 | 职责 | 关键类型 |
|---|---|---|
| `ideal/` | 无误差的成像基础：几何、回波、基线反投影、存档构造 | `ideal_params`、`archive_type` |
| `inject/` | 误差注入，作为对理想回波的变换 | `inject_type` |
| `compensate/` | 存档侧校正，唯一地面能做的路径 | `phase_estimate` |
| `metrics/` | 指标：精度（图像好不好）与稳定性（校正管不管用） | — |

## 两条硬约束，由类型保证

**一、原始回波不能进入补偿。** `archive_correct` 只接受 `archive_type` 构造的对象，传原始回波会报错并说明原因。飞行不存原始回波，任何在它上面做的校正都描述一个不存在的系统。

`ideal/ideal_image` 仍然吃原始回波，但它只作基线对照，不在误差链路上。

**二、相位必须带来源。** `archive_correct` 只接受 `phase_estimate` 的对象；来源为 `'truth'` 时，必须显式传 `'control'` 才放行。生产脚本里不出现这个词。

## 归类

`src` 下每个参数都应在 `docs/parameters.md` 中有一行。新增参数先落表，再进脚本。
