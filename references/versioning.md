# 版本不一致时的处理规程

> 触发条件：`detect-version.ps1` 退出码为 2（检测到差异或无法确认）。
> 目标：让知识库快速跟上新工作区的真实版本，同时**不引入未经核实的结论**。

## 1. 版本指纹从哪来

| 指纹项 | 采集来源 | 说明 |
|---|---|---|
| 核心 GCAM 版本 | `exe/gcam.exe` 内嵌字符串 `gcam-vX.Y` | 最可靠的版本证据 |
| gcamdata 版本 | `input/gcamdata/DESCRIPTION` 的 `Version:` | 数据系统版本，通常与核心版本同步 |
| 起始年 / 基准年 / 末期 | `input/gcamdata/xml/modeltime.xml` | 基准年是最强的模型代际特征 |
| 情景组件数 | `exe/configuration.xml` | 反映组件体系是否变化 |
| 省份 / 电网 | `province_names_mappings.csv` | 判断区域拆分体系是否变化 |
| 电力技术数 | `elec_segments_CHINA.xml` | 判断电力模块结构是否变化 |

已知代际特征（仅作初判，**以实测为准**）：

| 代际 | 基准年 | 备注 |
|---|---|---|
| GCAM-China v8 | 2021 | 本知识库的基线版本，含省级非 CO2、省级水、煤电 vintage |
| GCAM-China v7 及更早 | 2015 | 区域/技术命名与 v8 有差异 |

## 2. 自动能更新什么，不能更新什么

**能自动更新**（运行 `refresh-facts.ps1`）：
- 版本指纹、基准年、组件数；
- 省份/电网/流域清单；
- 关键模块的部门与技术名单；
- 配置现状、缺失组件、上次运行结论。

**不能自动判断、必须人工确认**：
- 新版本引入的**新机制**（新模块、新市场、新政策语法）；
- 官方文档中的**假设与推荐值**；
- 手写文档里的**实测耗时**（7238 秒等）——换机器后必须重新测量；
- 旧情景在新版本下的**可移植性**（参数是否仍有意义）。

## 3. 标准处理流程

1. **检测**

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\detect-version.ps1
```

2. **刷新自动事实**（会同时更新 `version-fingerprint.json`）

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\refresh-facts.ps1
```

3. **按差异核对**以下四项，逐项记录到对话里：
   - 基准年是否变化 → 情景起始年、校准相关设置全部重算；
   - 区域体系是否变化 → 省代码、电网名、全国残差口径；
   - 技术与部门命名是否变化 → 用 `auto-facts.md` 的新名单替换旧名单；
   - 政策/求解器语法是否变化 → 对照新版本官方文档（见第 4 步）。

4. **更新官方文档**（仅当核心版本变化）：
   - 下载地址：`https://raw.githubusercontent.com/JGCRI/gcam-doc/<分支>/<文件名>.md`，分支形如 `v9.1`、`v8.2`、`v7.1`；
   - 建议至少更新：`user-guide.md`、`policies.md`、`solver.md`、`details_inputs.md`；
   - 存放到 `references/core-gcam-<版本>/`，**保留旧版本目录**，不要覆盖；
   - 同时更新 `references/sources.md` 中的版本说明。
   - 若网络不可用：在对话中明确标注"官方文档仍为 v8.2，新版本相关结论待核实"。

5. **重设基线**

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\detect-version.ps1 -Update
```

6. **复跑自检与快速试跑**，用实际结果更新 `workspace-map.md` 中的耗时与输出库信息。

## 4. 冲突时的权威顺序

1. `references/auto-facts.md`（脚本从当前工作区生成）
2. `references/workspace-map.md` 中的人工实测值（且需与 auto-facts 一致）
3. 当前版本官方文档（`core-gcam-<当前版本>/`）
4. 旧版本文档、论文、网络资料

任何一条都不能凌驾于"当前工作区实测"之上。

## 5. 回答用户时的措辞要求

- 版本已变化时，先说一句："当前工作区是 X 版本，知识库原按 Y 版本整理，已按检测结果更新哪些内容、哪些仍需核实。"
- 引用旧版本案例时必须标注："该结论来自 v8，是否适用于当前版本需复核。"
- 不得把旧版本的推荐参数、区域代码、技术名直接当作当前版本的事实。

## 6. 最省事的日常习惯

- 每次迁移或换模型包后：`detect-version.ps1` → `refresh-facts.ps1` → `validate-config.ps1`，三步跑完再开始改情景；
- 只换文件夹、版本未变时，三步都会在几秒内通过，不会浪费时间。
