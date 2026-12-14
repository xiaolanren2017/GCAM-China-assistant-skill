# 工作区组件地图（实测生成，换机器后重新跑 detect-version + refresh-facts）

> 本文件是对**当前这份 GCAM-China v8 Windows 发行包**的实测记录，优先于任何通用文档。
> 核对时间：2026-12-11。改动配置后若与下表不符，以现场读取结果为准。

## 1. 目录与作用

| 路径 | 作用 | 说明 |
|---|---|---|
| `exe/run-gcam.bat` | 唯一运行入口 | 先设置 `JAVA_HOME=D:\jdk-18.0.1.1`，再执行 `gcam.exe -C configuration.xml`，末尾 `pause` |
| `exe/configuration.xml` | 实际生效的配置 | 与 `configuration_china.xml` 仅差 1 行：`xmldb-location` 由 `../output/database_basexdb` 改成了 `../output/database_basexdb1` |
| `exe/configuration_china.xml` | 中国情景模板 | 官方说明：configuration.xml 初始是它的副本 |
| `exe/configuration_china_ssp1..ssp5.xml` | SSP1–SSP5 模板 | 与基准相比主要替换 socioeconomics / income-elasticity / aglu / bld / transportation 等组件 |
| `exe/gcam.exe` | 模型可执行文件 | 3.8 MB，依赖同目录 tbb*.dll 与 `../libs/jars/*`（Java） |
| `exe/log_conf.xml` | 日志配置 | 每类日志的开关与文件位置 |
| `exe/logs/` | 运行日志目录 | `main_log.txt` 为总日志，另有求解器/校准/气候/HECTOR 等分项日志 |
| `exe/restart/` | 重启文件目录 | 配置项 `restart` 指向 `./restart/restart` |
| `exe/.basex` | BaseX 数据库配置 | `DBPATH=...\exe\data`；数据库实体按 `xmldb-location` 写入 `output/` |
| `input/gcamdata/xml/` | 模型输入 XML（由 gcamdata 预生成） | 本包已带生成结果，**无需运行 R 数据系统** |
| `input/gcamdata/inst/extdata/gcam-china/` | 中国省级原始数据与映射表 | 省份代码、流域映射、省级标定数据都在这里 |
| `input/policy/` | 政策组件库 | 碳税、全球碳价、碳约束、目标寻优等 |
| `input/extra/` | 补充/覆盖组件 | `delete_invalid_provinces.xml`、`supply_demand_curves.xml`、贸易偏移等 |
| `input/solution/cal_broyden_config.xml` | 求解器配置 | 每个 period 的迭代上限、容差、分量顺序 |
| `input/magicc/inputs/input_gases.emk` | MAGICC/HECTOR 输入 | 配置项 `GHGInputFileName` |
| `output/database_basexdb` | 默认输出数据库 | 官方文档中的默认位置 |
| `output/database_basexdb1` | **本配置实际输出位置** | `xmldb-location` 被改为 `../output/database_basexdb1` |
| `output/queries/Main_queries.xml` | ModelInterface 查询库 | 底部有 `GCAM China` 专区查询 |
| `ModelInterface/run-model-interface.bat` | 结果查看器 | 打开 BaseX 数据库 |

## 2. 当前 configuration.xml 关键取值（实测）

| 配置项 | 当前值 | 备注 |
|---|---|---|
| `xmlInputFileName` | `../input/gcamdata/xml/modeltime.xml` | 存在 |
| `BatchFileName` | `batch_ag.xml` | **exe 目录下不存在该文件**；因 `BatchMode=0` 当前无影响 |
| `policy-target-file` | `../input/policy/forcing_target_4p5.xml` | 存在；仅 `find-path=1` 时生效 |
| `GHGInputFileName` | `../input/magicc/inputs/input_gases.emk` | 存在 |
| `xmldb-location` | `../output/database_basexdb1` | 输出库名 |
| `xmlDebugFileName` | `debug.xml`（`append-scenario-name=1`） | 存在同名文件 |
| `supplyDemandOutputFileName` | `SDCurves.csv`（`write-output=0`） | 默认关闭 |
| `scenarioName` | `Reference` | 会写入输出数据库 |
| `debug-region` | `HA`（河南） | 必须是已存在的 region 代码 |
| `CalibrationActive` | `1` | 基准年校准开启 |
| `FixedGDP-Path` | `1` | 外生 GDP 路径 |
| `BatchMode` | `0` | 改 1 前必须先补 `batch_ag.xml` |
| `find-path` | `0` | 改 1 前须确认 `policy-target-file` 与政策市场结构 |
| `createCostCurve` | `0` | 改 1 会多次重跑模型 |
| `simulActive` | `1` | |
| `QuitFirstFailure` | `0` | 首期失败不立即退出 |
| `stop-period` / `stop-year` | `-1` / `-1` | 不截断 |
| `restart-period` / `restart-year` | `-1` / `-1` | 不重启 |
| `max-parallelism` | `-1` | 自动 |
| `parallel-grain-size` | `50` | |

## 3. ScenarioComponents 实测

- 共 **110** 条 `<Value>`，逐条解析后 **全部文件存在**（0 缺失）。
- 加载顺序：核心 GCAM 组件 → 中国省级覆盖组件（`socio_china`、`rsrc_china`、`elec_china`、`bld_china`、`trn_china`、`ind_china` …）→ `delete_china`（删除 HK/MC 等）→ `solver`（`cal_broyden_config.xml`）。
- 新增组件的正确插入点：`solver` 之前、`delete_china` 之后的末尾区域（或严格追加到 `</ScenarioComponents>` 前，但不要放在 `solver` 之后，避免求解器配置被后续组件语义意外影响）。
- `<Value name="...">` 的 `name` 属性**仅供阅读**，GCAM 不使用；本配置中 `nonco2_energy` 出现 3 次、`elec_china` 2 次、`ind_china` 4 次，均正常加载，**不要据此判断重复冲突**。
- 已注释掉的组件（`<!-- ... -->`）不加载，例如电力核心 `electricity.xml`、`macro`、DAC。

## 4. 模型时间设置（modeltime.xml）

- 起始 1975（15 年步长）→ 2005（5 年）→ 2015（6 年）→ 2021（4 年）→ 2025（5 年）→ 2100。
- `final-calibration-year = 2021`：基准年为 2021，2021 及以前为历史/校准期，2021 之后为模拟期。
- 最后一个模型期为 2100；`stop-period` 用的是 **period 序号（从 1 起）而非年份**，截断请优先用 `stop-year`。

## 5. 上一次运行记录（可作基线）

- `exe/logs/main_log.txt` 最后修改 2026-04-21 18:54，末尾为：

```
All model periods solved correctly.
Model run completed.
Model exiting successfully.
```

- 总耗时约 7238 秒（约 2 小时），其中写库约 737 秒；最后一个 period（日志中为 period 21）迭代 177 次。
- `worst_market_log.txt` 中误差最大的市场是 `globalnegative_emiss_budget`（RES 类型，负排放预算市场），属于该模型配置下的常态观察点，**不等于求解失败**。

## 6. 使用本工作区时的硬约束

1. 所有配置里的相对路径都相对于 **`exe/`** 解析（因为工作目录是 exe）。
2. 不修改 `input/gcamdata/xml/` 下的原始组件，改写请复制到 `input/policy/` 或 `input/extra/` 再追加。
3. 输出库路径 `../output/...` 若目录不存在，写库阶段才会失败（前 2 小时白跑），改库名前先建目录。
4. `CalibrationActive=1` 是常态；把它改成 0 需同时确认基准年供需是否仍闭合，否则后续年份会继承不一致状态。
