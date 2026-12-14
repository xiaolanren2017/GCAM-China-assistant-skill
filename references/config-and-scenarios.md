# configuration.xml 与情景组件

> 依据：GCAM v8.2 User Guide §3.1–3.3（本地副本：`references/core-gcam-v8.2/user-guide.md`），
> 以及本工作区 `exe/configuration.xml` 实测。

## 1. 配置文件结构

| 区块 | 作用 |
|---|---|
| `<Files>` | 输入/输出文件路径。最常改 `xmldb-location`（输出库）、`xmlInputFileName`、`BatchFileName` |
| `<ScenarioComponents>` | 按顺序加载的情景组件；**后加载覆盖先加载** |
| `<Strings>` | 文本参数：`scenarioName`、`debug-region`、MAGICC 目录、`AbatedGasForCostCurves` |
| `<Bools>` | 布尔开关（1/0） |
| `<Ints>` | 整数参数（年份、输出频率、并行粒度、截断/重启） |
| `<Doubles>` | 本包为空 |

## 2. `<Files>` 字段

| 字段 | 说明 | 前置开关 |
|---|---|---|
| `xmlInputFileName` | 第一个读入的 XML，通常是 `modeltime.xml`（定义时间步）。**modeltime 只能读入一次** | 必填 |
| `BatchFileName` | 批量运行文件 | `BatchMode=1` |
| `policy-target-file` | 目标寻优配置 | `find-path=1` |
| `GHGInputFileName` | MAGICC 排放时间序列输入 | |
| `xmldb-location` | 输出 XML 数据库位置 | 目录必须已存在 |
| `xmlDebugFileName` | `debug-region` 的状态变量逐期转储 | 建议 `append-scenario-name=1` |
| `climatFileName` | 传给 MAGICC 的排放输出 | |
| `costCurvesOutputFileName` | 成本曲线输出 | `createCostCurve=1` |
| `batchCSVOutputFile` | 批量运行时的精简 CSV 输出 | 大批量运行建议开启 |
| `supplyDemandOutputFileName` | 供需曲线输出（本包已存在该字段） | `write-output=1` |
| `restart` / `restart-period` | 断点续跑 | 见 §6 |
| `flow-graph` / `dependencyGraphName` / `landAllocatorGraphName` | dot 图输出 | |

输出类字段的 `write-output="1|0"` 控制是否写，`append-scenario-name="1|0"` 控制文件名是否追加情景名。

## 3. `<Strings>`

| 字段 | 说明 |
|---|---|
| `scenarioName` | 情景名，写入输出库；批量模式下作为文件名前缀 |
| `debug-region` | 调试区域代码；必须是真实存在的 region（本包 `HA` 有效） |
| `MAGICC-input-dir` / `MAGICC-output-dir` | MAGICC 输入/输出目录，一般不改 |
| `AbatedGasForCostCurves` | 默认 `CO2`；多气体时写成 `GHG;CO2;CH4;N2O;C2F6;CF4` |

## 4. `<Bools>` 与前置条件矩阵

| 开关 | 作用 | 打开前必须检查 |
|---|---|---|
| `CalibrationActive` | 基准年校准，正常运行应保持 1 | 关闭前确认基准年供需闭合 |
| `FixedGDP-Path` | 1=外生 GDP 路径；0=与经济增长反馈联动 | 与 socioeconomics 组件一致 |
| `BatchMode` | 批量运行 | `BatchFileName` 指向的文件**必须存在** |
| `find-path` | 目标寻优（target finder） | `policy-target-file` 存在；政策/市场结构需来自 policy 类配置 |
| `createCostCurve` | CO2 成本曲线，会**多次重跑**模型 | `costCurvesOutputFileName`；运行时间成倍增加 |
| `debugChecking` | 内部一致性检查，会很慢 | |
| `simulActive` | 并行模拟 | |
| `QuitFirstFailure` | 首期失败即中止 | target finder 模式下不可用 |
| `verbose-parse-warnings` | XML 解析告警更详细 | |

**本包实测陷阱**：`BatchFileName` 写的是 `batch_ag.xml`，但 `exe/` 下没有这个文件。`BatchMode` 保持 0 时无影响；一旦改成 1 会立即失败。

## 5. `<Ints>`

| 字段 | 说明 |
|---|---|
| `numMarketsToFindSD` | 输出供需曲线的市场个数 |
| `numPointsForSD` | 每个市场的价格采样点数 |
| `numPointsForCO2CostCurve` | 成本曲线点数 |
| `carbon-output-start-year` | 碳循环输出起始年 |
| `climateOutputInterval` | 气候变量输出间隔 |
| `parallel-grain-size` | 多线程粒度（性能调优） |
| `max-parallelism` | 最大并行度，-1 自动 |
| `stop-period` | 提前退出：跑完**第 N 个 period**（从 1 起，不是年份）；-1 跑全期 |
| `stop-year` | 提前退出：跑到指定**年份**，更直观 |
| `restart-period` / `restart-year` | 续跑：信任读入的初始价格至指定 period/年 |

## 6. 断点续跑（checkpoint / restart）

1. 第一次运行：`stop-year=2050`（或 `stop-period`）先跑半程；
2. 第二次运行：`restart-year` / `restart-period` 设为上次截止点，模型会读入 `restart/restart.*` 作为初始价格；
3. 两次运行必须使用**同一套 ScenarioComponents**，否则价格语义不一致，续跑无意义。

## 7. ScenarioComponents 规则（必须遵守）

1. **加载顺序即优先级**：后读的覆盖先读的。
2. `<Value name="...">` 的 `name` 只是标签，GCAM 不校验唯一性；本包中同名多次出现是正常的。
3. **不要直接改原始组件**：复制一份到 `input/policy/`（政策）或 `input/extra/`（覆盖），再在配置中追加。
4. 新组件追加在 `delete_china` 之后、`solver` 之前最稳妥。
5. `modeltime.xml` 只能出现一次（它已由 `xmlInputFileName` 读入，不要再放进 ScenarioComponents）。
6. 路径相对于 `exe/`，统一用 `../input/...` 风格。

## 8. 四种典型改动配方

### 8.1 改一个数值参数（最常用）

1. 用 `Select-String` 在 `input/gcamdata/xml/` 中定位参数所在文件与层级；
2. `Copy-Item` 该文件到 `input/extra/<file>_override.xml`；
3. 只保留/修改目标节点（保持 `<scenario><world><region>...` 外壳完整）；
4. 在 `configuration.xml` 的 `</ScenarioComponents>` 前追加：

```xml
<Value name="override_xxx">../input/extra/xxx_override.xml</Value>
```

### 8.2 加碳税（价格型政策）

参考 `input/policy/carbon_tax_0.xml` 的骨架。注意：该示例对每个 region 都声明了同一个全球市场 `CO2_LTG`，只有一处给 `fixedTax`，其余只做市场挂接——这是 GCAM 的标准写法。

```xml
<?xml version="1.0" encoding="UTF-8"?>
<scenario name="carbon_tax">
  <world>
    <region name="China">
      <ghgpolicy name="CO2_LTG">
        <market>global</market>
        <fixedTax year="2025" fillout="1">50</fixedTax>
      </ghgpolicy>
    </region>
    <!-- 其他国家只需挂接同一市场，不重复给税率 -->
  </world>
</scenario>
```

- `<fixedTax year=... fillout="1">` 中 `fillout` 表示后续年份沿用该值。
- 中国省级子区域（AH、BJ…）若需单独征税，把 `<region name="China">` 换成对应省份代码；全国口径一般挂在 `China` 及其省级 region 上，需与 `global_uct*.xml` 等多区域政策文件保持一致的挂接方式。
- 参考同目录：`carbon_tax_0_nearterm.xml`（近期税率）、`carbon_tax_10_5.xml`/`15_5`/`20_5`/`25_5`（不同税率档）、`spa5_tax.xml`、`spa14_tax.xml`。

### 8.3 加排放/浓度约束（数量型政策）

同目录另有 `carbon_cap_net_zero_2060_CN.xml`、`ghg_net0_constraint_global.xml`、`ghg_link_global.xml`（气体链接）、`global_uct*.xml`（全球碳价）。约束类组件通常与 `policy-target-file` 二选一使用，不要同时叠加。

### 8.4 目标寻优（target finder）

配置文件：`find-path=1`，并确保 `policy-target-file` 指向目标文件。字段（依据 `input/policy/policy_target_3p7_spa235.xml` 实测 + v8.2 文档）：

| 字段 | 含义 |
|---|---|
| `target-value` | 目标值（如辐射强迫 3.7 W/m²） |
| `target-tolerance` | 收敛容差 |
| `path-discount-rate` | 跨期折现（Hotelling 率） |
| `target-type` | `concentration` / `forcing` / `stabilization` / `kyoto-forcing` / `rcp-forcing` / `temperature` / `cumulative-emissions` |
| `first-tax-year` | 起始征税年 |
| `tax-name` | 被调整价格的市场名（默认 `CO2`） |
| `initial-tax-guess` | 初始试算税率，给得准可显著减少迭代 |
| `overshoot` / `stabilization` | 允许超调/稳定化设置 |
| `max-tax` | 税率上限，命中上限仍不达标就是"无解"，应放宽上限或改目标 |
| `max-iterations` | 每期最大尝试次数 |

### 8.5 批量运行（BatchMode）

`BatchMode=1` + `BatchFileName`。批量文件格式：

```xml
<BatchRunner>
  <ComponentSet name="Policy scenarios">
    <FileSet name="_set1"></FileSet>
    <FileSet name="_tax">
      <Value name="ctax">../input/policy/carbon_tax_0.xml</Value>
    </FileSet>
  </ComponentSet>
</BatchRunner>
```

- 每个 `FileSet` 会在 ScenarioComponents 之后追加并运行；情景名 = `scenarioName` + FileSet 名。
- 多个 `ComponentSet` 会做**全排列**。
- 目标寻优与批量联用时：`find-path` 保持 0，改用 `<runner-set>` 和 `<single-scenario-runner/>`（示例见 `core-gcam-v8.2/user-guide.md` §3.3）。

## 9. 输出

- 结果库：`xmldb-location`（本包为 `../output/database_basexdb1`）。
- 查看：`ModelInterface/run-model-interface.bat` → DB Open。
- 中国结果查询：`output/queries/Main_queries.xml` 底部的 `GCAM China` 专区；全国合计需把各省 + 6 个电网区域 + `China` 一并选上再求和（`China` 是全国残差）。
