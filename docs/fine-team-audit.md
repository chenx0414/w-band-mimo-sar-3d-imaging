# 细图候选成果：审计与采纳记录

候选归档于 2026-11-16，验收复跑于 2026-11-19。审计基线：`7ab0ef7d8a7041a9d878290d06ed456c39e1a9ec`。

本轮审核 emergence 留下的完整候选包，决定哪些结果可以保留、哪些需要重做。依据为候选包中的 `Task.md` 和仓库执行约定；Task 已授权探索细图和论文，但不能把探索结果当作已验证结论。本记录是审计与采纳记录，**不表示约 1 m 三维细图研究已经完成**。

原候选包已完整归档。采纳范围包括独立复算的有限窗算子、粗图逐列仿真和 3DRIED 固定剖面核验。
## 1. 原始候选包的完整归档

归档位置：`/Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/`。

[完整文件清单](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/manifest.json>)记录每个文件的相对路径、字节数与 SHA-256。共 **143 个文件、7,819,773 字节**：Task 1 个、文档 12 个、源码 11 个、输出 118 个、检查器 1 个。另有清理前 `git-status.txt` 与 `tracked-diff.patch`。未纳入用户技能目录和用户原有的 `docs/三维非聚焦粗图.md`。

清单文件本身的 SHA-256：

```
732a00685fad1d4940dda3379b43146770a5931825dcdb57b4bf46435be0c99e
```

审计时独立逐项重算了全部 143 个归档文件的长度与 SHA-256，**全部吻合**。这保证候选包可以原样追溯，不证明其中的科学结论成立。该快照不包含外置大型复数缓存；缓存依赖仍以归档脚本记录的原路径为准。

恢复时先建立独立目录，从上述 Git 基线取得仓库基础，再按清单的 `path` 字段将候选文件复制到对应相对路径。归档中的 `tools/check_all.py` 是当时的候选版本，应随候选包一同恢复；不要覆盖当前工作区。旧脚本含绝对缓存路径，重新运行前需在独立副本中检查这些输入是否仍存在，另设输出位置，避免覆盖原证据。

## 2. Standards：执行与可复现性审计

审阅范围为相对基线的 `tools/check_all.py` 改动，以及未跟踪的 `src/*fine*.m`、`docs/*fine*.md`、`output/presumming-fine-*`。采用仓库允许的“一个主脚本＋局部函数”形式，不要求为减少重复而引入框架。以下四项会实质影响产物可信度或可复现性。

| 严重性 | 发现与具体证据 | 采纳要求 |
|---|---|---|
| P1 | **实测副包混合了失败日志与回填指标。** [presumming_fine_public.m](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/src/presumming_fine_public.m>) 第 145 行删除不存在的字段，现有 `run.log` 第 11–15 行明确报错，没有完成标记。[metrics.json](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/output/presumming-fine-public/metrics.json>) 第 5 行却将回填解释为外部终止；其中总耗时为 277.06 s，与现有 `costs.json` 的 224.13 s 不同，加载及前端耗时也不同。 | 该副包保留为失败／混合产物证据，不称“已跑通”，不直接进入已验证结果集。若要采纳需修复后独立完整运行，不能用手工补齐 metadata 代替运行。 |
| P1 | **主入口过早宣布完成。** [presumming_fine_study.m](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/src/presumming_fine_study.m>) 第 358–359 行写 `FINE_STUDY_COMPLETE` 并关闭日志；第 361 行之后仍生成图表和额外蒙特卡洛。后半段失败可留下成功标记和旧图。第 9–24 行还让 QUICK 与完整模式共用输出目录。 | 完成标记移至所有所需数值与图表成功写出之后；QUICK 使用独立目录或运行标识。结束时核对源码冻结状态，输出绑定同一次运行。 |
| P2 | **完整性检查遗漏候选包。** [check_all.py](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/tools/check_all.py>) 第 136–138 行只要求主图 01/02，没有要求 03–05；theory、limits、blocklen、失败的 public 副包未登记。 | 只对最终采纳的运行建立完整检查清单，同时明确未采纳包的状态。旧检查结果“0 failure”仅说明已登记项目通过，不能表述为全部候选通过。原有基线的哈希／日志检查未被削弱。 |
| P2 | **锁不能保证大型计算串行。** [presumming_fine_blocklen.m](</Volumes/wangsr/Archive/w-band-sar-study/archive/fine-team-before-audit-20261116-102904/src/presumming_fine_blocklen.m>) 第 18–21 行声称串行，但只等待 `blocklen.lock`，超时仍直接 `mkdir`；其他脚本各用不同锁或没有锁。“先检查再 mkdir”也不构成原子获取。 | 使用所有大型任务共享的原子锁；获取失败或超时必须退出，不能继续写输出。核对运行产物时区分并发负载下的时间和可比较的性能计时。 |

11 个候选源码各有匹配的 metadata 源码哈希，但哈希匹配本身不等于执行成功。除上述 public 副包外，其余 10 组有相符的完成日志；主入口仍受“提前完成标记”问题限制。审计实际运行了 `python3 tools/check_all.py` 和 `git diff --check`：前者当时报告 0 failure，后者无空白错误；没有为本次只读审阅运行 MATLAB、停止进程或修改候选源码。

交接文档混合多轮快照，既有“未完成”又有后补“已完成”的状态，不能直接成为最终采纳清单。采用新的单一清单记录结论，原交接文档完整留在归档。

## 3. 科学结论与采纳

| 候选组 | 审计发现与处理 |
|---|---|
| 主仿真、报告和论文 | 截断伪逆漏除奇异值，点对成功率分母混入其他场景，三维对照切片取错轴。原指标和论文归档。 |
| 理论、窗内矩和块和 | 矩与子块等价的投影测试实际乘了单位阵。9 行的秩上限只适用于逐列模型，完整多通道块和的秩需另外分析。采纳有限窗核与逐列零空间反例。 |
| 点对、噪声和参数对照 | 候选检测门槛取了 SNR 倒数，部分复数两点评分遗漏 Gram 交叉项的虚部贡献，部分块长实验混用场景 BP。保留重叠窗噪声传播与行域 SNR 换算，采用直接最小二乘核对后的评分重新运行。最优工作点归档。 |
| 原 3DRIED 与 SHARAD 细图 | 3DRIED 算子漏用窗中心而退化到秩 1，另一实测包运行报错后手工回填指标。SHARAD 存在距离索引、宽度外推和轨迹失配问题。仅重做 3DRIED 固定剖面与独立 BP 对照。 |

原件共 143 个文件已校验归档，其中 142 个候选文件已从工作区移出，候选检查器由当前验收检查替换。归档保留移出清单。

最终仿真和实测的输入、命令、运行结果及适用范围见[仿真核验](presumming-fine-audit.md)和 [3DRIED 剖面核验](public-fine-audit.md)。论文初稿随原件归档，通用 1 m 三维恢复仍缺验证。
