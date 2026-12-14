# 新手快速上手（30 分钟走通一遍）

> 目标：不改任何参数，先亲手跑通一次、看到结果，再开始改情景。顺序不要跳。

## 0. 先建立三个直觉

1. **这个模型在算什么**：给定人口、GDP、技术成本、政策约束，逐 5 年求解 2021–2100 年中国的能源生产/消费、排放、土地利用与水资源，使每个市场的供需平衡。
2. **一次运行多久**：本机基线约 **2 小时**，内存 >8 GB，输出库约 1–3 GB。**所以任何"改一点试试"都必须先用快速试跑（见第 2 步）。**
3. **结果在哪**：`output/database_basexdb1`（当前配置），用 `ModelInterface` 打开，不要直接读 XML。

## 1. 第 0 步：确认环境（1 分钟）

```powershell
cd <工作区>
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\validate-config.ps1
```

出现 `结果: ... FAIL=0` 和 `自检通过` 才能继续。

## 2. 第 1 步：做一次"快速试跑"（约 40–60 分钟）

不要一上来就跑 2100 年。新建一个只跑到 2050 的配置副本：

```powershell
cd exe
Copy-Item configuration.xml configuration_quicktest.xml
```

用编辑器把 `configuration_quicktest.xml` 里这一行：

```xml
<Value name="stop-year">-1</Value>
```

改成：

```xml
<Value name="stop-year">2050</Value>
```

同时把输出库改成独立名字，避免覆盖基线：

```xml
<Value write-output="1" append-scenario-name="0" name="xmldb-location">../output/db_quicktest</Value>
```

运行：

```powershell
.\gcam.exe -C configuration_quicktest.xml
```

> 直接调 `gcam.exe` 前，先在同一个 PowerShell 窗口执行一次 `$env:JAVA_HOME="D:\jdk-18.0.1.1"`（或直接用 `.\run-gcam.bat` 跑默认配置）。

看到日志末尾 `All model periods solved correctly.` 即成功。

## 3. 第 2 步：看结果（5 分钟）

```powershell
cd ..\ModelInterface
.\run-model-interface.bat
```

1. File → DB Open → 选 `output/db_quicktest`；
2. 在左侧选 **Regions**：中国相关请选 `GCAM China` 组的查询；
3. 查询中国总量时，**必须同时选 31 个省 + 6 个电网区域 + `China`**，再求和——`China` 只是全国值与省级合计的残差，单看它会严重偏低；
4. 复制数据：选中表格 → Ctrl+C → 粘到 Excel（表头不会带过去）。

## 4. 第 3 步：做第一个真实改动

从 `references/cookbook.md` 里挑一个：

- 想练手不花时间 → **R1 只跑到 2050**（你刚做过）
- 想换社会经济背景 → **R2 切换 SSP**
- 想加气候政策 → **R3 净零约束 / R4 碳税**
- 想改某个省的某个技术 → **R5**

每做一个改动，都按「改一文件 → 自检 → 快速试跑 → 看结果」的闭环，不要一次改三处。

## 5. 怎么向助手提问（照抄这个模板）

```
目标：加一个全国碳税，2025 年起 50 元/吨，逐步涨到 200
区域：全国（含 31 省）
年份：2025–2060
基线：当前 Reference
期望结果：看 CO2 排放和一次能源结构变化
能否接受 2 小时完整运行：可以 / 希望先快速试跑
```

信息越具体，助手越不需要反复问，直接给可执行方案。

## 6. 新手最容易踩的 6 个坑

| 坑 | 后果 | 正确做法 |
|---|---|---|
| 用 `CHN`/`CHN_NORTH` 当区域名 | 不报错，但政策/参数静默不生效 | 用 `China` 或 `AH`/`BJ` 等两字母码 |
| 直接双击 `run-gcam.bat` | 报错窗口一闪而过，什么也看不到 | 命令行运行，日志看 `exe/logs/main_log.txt` |
| 一次改多处参数 | 失败后无法归因 | 一次一组，快速试跑验证 |
| 忘记省级挂接 | 全国政策对省不起作用 | 参考 `carbon_cap_net_zero_2060_CN.xml`（含省）而不是只看 32 国文件 |
| 输出库名不改 | 覆盖掉上一次结果 | 每个情景独立 `xmldb-location` + `scenarioName` |
| 直接读数据库 XML 找数 | 文件巨大、结构难懂 | 用 ModelInterface 查询 |

## 7. 时间预期（本机实测）

| 操作 | 耗时 |
|---|---|
| 运行前自检 | 秒级 |
| 快速试跑到 2050 | 约 40–60 分钟 |
| 完整运行到 2100 | 约 2 小时（基线实测 7238 秒） |
| 目标寻优（target finder） | 数小时（会反复重跑） |
| 批量模式 N 个情景 | 近似 N × 单次时间 |
