# 运行、日志与故障诊断

> 日志路径与报错文本均已在本工作区实测核对（`exe/logs/`、`gcam.exe` 内嵌字符串）。
> 原则：**没有日志不下结论**。每条判断都必须能指到日志里的具体行。

## 1. 运行前检查清单（每次运行前 30 秒过一遍）

1. `configuration.xml` 是 XML 合法（标签闭合、无全角字符）；
2. `Files` 与 `ScenarioComponents` 里的每个路径相对 `exe/` 都存在；
3. 开关与配套文件匹配：
   - `BatchMode=1` → `BatchFileName` 文件存在（本包 `batch_ag.xml` **缺失**）；
   - `find-path=1` → `policy-target-file` 存在且 `target-type` 合法；
   - `createCostCurve=1` → 确认能接受多次重跑的时间成本；
4. `xmldb-location` 的**父目录已存在**（写库在最后阶段才做，路径错会白跑数小时）；
5. `debug-region` 是真实 region（本包 `HA` 有效）；
6. Java：`run-gcam.bat` 里设置了 `JAVA_HOME`；换机器时打开该文件改成你的 JDK 路径。

可直接执行自检脚本：`scripts/validate-config.ps1`（见该脚本头部说明）。

## 2. 运行命令

推荐命令行运行（双击 `.bat` 报错窗口会一闪而过）。

```powershell
cd <工作区>\exe
.\run-gcam.bat
```

或绕过 bat 直接调用（便于把控制台输出同时落盘）：

```powershell
cd <工作区>\exe
$env:JAVA_HOME = "<你的 JDK 路径>"
$env:PATH = "$env:JAVA_HOME\bin;$env:JAVA_HOME\bin\server;$env:PATH"
.\gcam.exe -C configuration.xml 2>&1 | Tee-Object -FilePath logs\console_last.txt
```

- `-C` 指定配置文件；批处理可写成 `-C configuration_xxx.xml`。
- 一次完整运行在本机约 **2 小时**，内存 >8 GB。
- 预期输出库：`output/database_basexdb1`（由 `xmldb-location` 决定，官方默认是 `database_basexdb`）。

## 3. 成功判据

`exe/logs/main_log.txt` 末尾出现：

```
All model periods solved correctly.
Model run completed.
Model exiting successfully.
```

批量模式（`BatchMode=1`）另行出现：

```
All model runs completed successfully
```

## 4. 日志地图

| 文件 | 用途 |
|---|---|
| `exe/logs/main_log.txt` | 总日志：解析、逐期求解、写库、耗时 |
| `exe/logs/worst_market_log.txt` | 每轮迭代中误差最大的市场与价格（判断哪个市场卡住） |
| `exe/logs/single_market_log.txt` | 单市场跟踪 |
| `exe/logs/solver_log.csv` | 迭代过程结构化记录 |
| `exe/logs/calibration_log.txt` | 基准年校准明细（文件很大，十几 MB 级） |
| `exe/logs/target_finder_log.txt` | 目标寻优的税率搜索过程 |
| `exe/logs/climate-log.txt`、`hector.log`、`temperature.log` 等 | 气候模块 |
| `exe/restart/restart.*` | 断点文件 |
| `output/gcam_diagnostics/` | 诊断脚本与批量查询产物 |

## 5. 故障签名对照表

| 现象 / 日志关键行 | 最可能原因 | 下一步检查点 |
|---|---|---|
| 双击后窗口一闪；控制台提示 `jvm.dll`、`A 64-bit Java is required`、或某内存地址无法启动 | `JAVA_HOME` 未指向 64 位 JDK | 改 `exe/run-gcam.bat` 的 `SET JAVA_HOME=...`；确认 `java -version` 是 64 位 |
| 紧跟 `Parsing input files` 立刻退出 | `xmlInputFileName` 路径错、`modeltime.xml` 缺失或损坏 | 用自检脚本核对路径；确认 `input/gcamdata/xml/modeltime.xml` 存在 |
| 出现 `Severe Error: File ... could not be opened.` | 某个 `<Files>`/`<ScenarioComponents>` 路径不存在，或文件名拼写错误 | 报错文件名的上一行通常是正在读的组件；逐条核对 `../input/...` |
| 解析到某个组件时崩，XML 报格式错误 | 手工编辑的 XML 未闭合、属性引号不配对、含全角标点、`&` 未转义为 `&amp;` | 用 `[xml](Get-Content 文件 -Raw)` 单独验证该文件 |
| `Could not find global technology for sector: <X>` | 技术名大小写/空格/斜杠不符，或该技术未在此 region/subsector 定义 | 用 `regions-and-naming.md` §6–7 的命令按原字符串检索；注意 `coal_base_conv pul`、`_CC_CCS` 等 |
| 某期出现 `Model did not solve within set iteration`，随后 `Printing solution information after failed attempt to solve.` | 该期供需无法在迭代上限内闭合（政策过紧、负排放/CCS 约束冲突、价格区间不够） | 看 `worst_market_log.txt` 最后一行的市场；先用 `supply_demand_curves` 定位；详见 §7 |
| 日志出现 `Supply and demand curves for markets that did not solve in period:` | 已启用供需曲线输出 | 打开 `SDCurves.csv`（`supplyDemandOutputFileName`），看失败市场的价格-供需形状 |
| `calibration_log.txt` 报基准年偏差 | 校准数据/系数问题，或误关了 `CalibrationActive` | 确认 2021 基准年供需闭合；核对改过的系数是否影响校准年份 |
| `Could not open restart file: ... expected: ...` | 续跑文件与当前状态维度不一致（换了组件或版本） | 删除/重建 `exe/restart/restart.*`，或改用 `restart-year=-1` |
| `No scenario sets to run!` / `Scenario setup failed. Skipping run.` | 批量文件结构不合法或 FileSet 为空 | 对照 `config-and-scenarios.md` §8.5 的 `<BatchRunner>` 结构 |
| `target_finder_log.txt` 反复撞 `max-tax` | 目标在税率上限内不可达 | 放宽 `max-tax`、检查 `target-type`/`target-value` 量纲、给 `initial-tax-guess` |

## 6. 定位失败市场的标准流程

1. 看 `main_log.txt` 最后一个 `Model did not solve` 是第几个 period（period 序号，不是年份）；
2. 看 `worst_market_log.txt` 末尾的 `###Broyden-end-...` 行，最后一列是市场名（本包历史上常出现 `globalnegative_emiss_budget`，属 RES 类型市场）；
3. 把该市场写进 `input/extra/supply_demand_curves.xml` 的 `<supply-demand-curve-saver name="...">`，同时把配置里 `supplyDemandOutputFileName` 的 `write-output` 改为 1；
4. 重跑后看 `SDCurves.csv`：若需求侧几乎垂直（无弹性）而供给封顶，说明是**资源/技术上限**问题，不是求解器问题；
5. 只有排除配置与结构问题后，才动求解器参数。

## 7. 求解器调参（`input/solution/cal_broyden_config.xml`）

当前结构：period 1975（`fillout=1`，覆盖历史期）与 period 2025（`fillout=1`，覆盖模拟期），各含
`preconditioner-solver-component` → `bisect-all-solver-component`（多个，按 `solution-info-filter` 分流）→ `broyden-solver-component`。

可调参数（v8.2 solver 文档）：

| 参数 | 作用 | 调大/调小的后果 |
|---|---|---|
| `max-model-calcs` | 整期最多完整模型评估次数（当前历史期 1000，模拟期 15000） | 调大=给更多机会，但更慢 |
| `solution-tolerance` | 相对超额需求阈值（历史 0.01，模拟 0.001） | **必须 ≥ Broyden 的 `ftol`**，否则出现"Broyden 认为收敛但总体不通过" |
| `solution-floor` | 绝对超额需求阈值（0.0001） | 小市场量级下才有意义 |
| `calibration-tolerance` | 校准期判定阈值 | 影响基准年 |
| `bisect-*` 的 `max-iterations` / `max-bracket-iterations` | 二分搜索强度 | 先加 bracket 再加 iterations |
| `broyden-*` 的 `max-iterations` / `ftol` | 拟牛顿迭代（模拟期 10，`ftol=5e-4`） | 一次只加一档 |
| `solution-info-filter` | 哪些市场交给哪个分量 | 用 `market-matches="..."` 精准分流，避免误伤 |

调参纪律：
1. **一次只改一个参数**，改前备份 `cal_broyden_config.xml`；
2. 优先调 `max-model-calcs` 与 `broyden max-iterations`，最后才放宽 `solution-tolerance`；
3. 放宽容差会改变结果，需在报告中说明；
4. 若单独加迭代仍失败，说明是结构问题（技术上限/政策冲突），继续调参只会浪费时间。

> 已知怪癖：本包的 `cal_broyden_config.xml` 中 `solution-info-filter` 里使用了**未转义的 `&&`**（如 `solvable && !(has-market-flag="fully-calibrated")`）。
> GCAM 自带的解析器能正常读入（基线运行已验证），但 PowerShell 的 `[xml]`、多数严格 XML 工具会报 "分析 EntityName 时出错"。
> 这不是错误，**不要惊慌也不要批量替换**；自检脚本 `-Deep` 对其报 WARN 属预期。

## 8. 气候政策类共性风险

CCS / BECCS / DAC 相关技术在**宽松目标**下容易出问题：上限松时价格信号弱，容量/份额份额权重求解不稳，常见表现为个别 period 反复失败或负排放市场剧烈震荡。

应对顺序：
1. 先跑无政策的 Reference 确认基线可解（本包 2026-04-21 的基线已成功）；
2. 再加单一政策组件，确认可解；
3. 最后叠加多个政策（碳价 + 约束 + 目标寻优不要同时开）；
4. 目标寻优失败先看 `max-tax` 与 `first-tax-year`，而不是立刻改求解器。

## 9. 结果核查

运行成功后至少做三项自检，再对外给数：

1. 基准年（2021）与历史数据偏差在可接受范围；
2. 全国合计口径正确（31 省 + 6 电网 + `China` 残差）；
3. 关键变量（CO2 排放、发电结构、终端能耗）无断崖式跳变或 NaN。
