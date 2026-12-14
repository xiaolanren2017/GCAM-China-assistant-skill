# 公开参考配置：检索、取用与留痕

> 目标：编制新情景 XML 时，**先找公开的、可核实的参考配置**，命中就复用其结构与参数写法，
> 而不是从零手写。找不到再退回本地模板。

## 1. 参考优先级（从高到低，不得跳级）

| 级别 | 来源 | 说明 |
|---|---|---|
| P0 | **本工作区已有组件** | `input/policy/`、`input/extra/`、`input/gcamdata/xml/`。同版本、已验证可跑，永远优先 |
| P1 | **同版本官方仓库** | `umd-cgs/gcam-china` 对应 release/tag 的 `input/policy`；`JGCRI/gcam-core` 对应 tag |
| P2 | **同版本官方文档与论文** | GCAM v8.2 文档（本地 `core-gcam-v8.2/`）、GCAM-China v8 文档论文（本地 PDF）中的情景描述与附录 |
| P3 | **其他版本官方配置** | v6/v7/v7.1 的同类组件。可用，但**必须逐项适配**（区域代码、技术名、基准年） |
| P4 | 第三方公开情景（论文补充材料、社区仓库） | 必须能追溯到具体文献/仓库；参数单位与口径要额外核对 |
| P5 | 自行编写 | 仅当 P0–P4 都没有可用参考时 |

**冲突处理**：公开参考与本地实测不一致时，**以本地实测为准**（例如区域代码：公开资料里若写 `CHN`，本包必须改成 `China`/省级两字母码）。

## 2. 什么情况该检索，什么情况别检索

**该检索**（命中概率高、收益大）：
- 气候目标类：净零/碳中和、NDC、2°C/1.5°C、forcing target、carbon cap
- 价格类：碳税、全球统一碳价（UCT）、碳市场链接
- 社会经济类：SSP1–SSP5
- 行业政策：电力（可再生份额、核电激励）、工业（钢铁/水泥）、交通、土地利用/生物质
- 全球/多区域协同政策

**不必检索**（直接本地配方更快）：
- 单个数值参数、单个技术份额、单个省份覆盖
- 输出库改名、截断年份、断点续跑、批量模式配置

## 3. 来源目录（按可用性排序）

| 来源 | 地址 | 可取内容 | 注意 |
|---|---|---|---|
| 本工作区政策库 | `input/policy/`、`input/extra/` | 碳税档位、UCT、净零约束、forcing target、SPA 系列、贸易偏移 | 先 `Select-String` 找同类，再决定是否外网检索 |
| GCAM-China 仓库（按 release） | https://github.com/umd-cgs/gcam-china | `input/policy`、`input/extra` 的情景组件 | **必须切到与本地一致的 release 分支/tag**，不要用 main 覆盖 |
| GCAM-China 发行版 | https://github.com/umd-cgs/gcam-china/releases | 各版本完整包（v6/v7/v7.1/v8） | 跨版本使用时重点核对区域与技术命名 |
| 模型说明与文档论文 | https://umd-cgs.github.io/metarepo_gcam-china/metarepo.html；https://doi.org/10.5194/egusphere-2026-1919 | 情景定义、方法、假设（本地已存 PDF） | 论文给的是**方法与假设**，XML 需自行落地 |
| 核心 GCAM 官方仓库 | https://github.com/JGCRI/gcam-core | `input/policy` 的通用政策组件（碳税、约束、目标寻优） | 区域体系是全球 32 区，不能直接用于省级 |
| 核心 GCAM 文档 | https://jgcri.github.io/gcam-doc/（本地 v8.2 副本） | 政策语法、约束写法、target finder 字段 | 以 v8.2 为准 |
| 社区工具 | https://github.com/rongqizhu/GCAM-China-reporting；https://github.com/jerrysong0128/gcam-hpc-PKU | 结果后处理、HPC 运行 | 不含情景配置 |
| Zenodo 归档 | 各版本 DOI（见 metarepo 页的 DOI 按钮） | 发行快照，可用于确认版本一致性 | 记录 DOI 与版本号 |

## 4. 检索套路（可直接用）

**GitHub 代码检索**（找 XML 片段最快）：

```
repo:umd-cgs/gcam-china path:input/policy "ghgpolicy"
repo:umd-cgs/gcam-china path:input/policy "fixedTax"
repo:JGCRI/gcam-core path:input/policy "constraint year"
repo:umd-cgs/gcam-china "carbon-storage" path:input
```

网页版：https://github.com/search?type=code ，把上面语句粘进搜索框。

**通用检索关键词**（中英文都要试）：

```
GCAM-China scenario carbon tax xml
GCAM-China net zero 2060 input policy
GCAM China provincial carbon constraint github
"policy-target-runner" forcing target GCAM
GCAM-China SSP2 scenario configuration
```

**论文补充材料**：检索论文标题 + `supplementary` / `data availability`，优先找作者公开的 GitHub/Zenodo 链接，而不是二手转载。

## 5. 取用公开配置的适配检查清单（缺一不可）

1. **版本**：参考配置的 GCAM 版本是否与本地（v8.2 基座、GCAM-China v8）一致；
2. **区域代码**：是否用了 `CHN`/其他体系的代码 → 本包必须改为 `China` 或省级两字母码；省级政策是否**完整挂接 31 省**（最常见的坑）；
3. **技术/部门名**：逐条对照 `regions-and-naming.md` 的实测清单，大小写、空格、斜杠都要核；
4. **年份**：基准年 2021、5 年步长；参考配置若从 2020 年起，需要平移；
5. **单位**：排放是 MtC（不是 CO2 质量）；价格是 1975$/GJ；
6. **市场挂接**：`<market>` 名称是否与本地其它政策冲突（同一 market 被两套政策占用会互相污染）；
7. **求解器兼容**：是否依赖旧版的 solver 组件，若用到需确认本地 `cal_broyden_config.xml` 支持；
8. **最小化**：只取需要的子树，不要把整份组件照抄进来。

## 6. 留痕格式（强制）

生成的每个新 XML，文件头必须写清来源，便于日后复核：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!--
  情景: 全国碳税 50→300 元/吨
  来源: 结构参考 https://github.com/umd-cgs/gcam-china/blob/<tag>/input/policy/carbon_tax_0.xml
        参数参考 <论文/报告标题> (DOI/URL)
  适配: 区域代码改为 China + 31 省挂接；税率改为本项目设定；访问日期 2026-12-11
  本地依据: .trae/skills/gcam-china-assistant/references/regions-and-naming.md
-->
```

同时在对话的「② 修改方案」中单列一行：

```
参考来源：<本地文件 / 公开 URL + 版本>；适配点：<改了什么>
```

## 7. 检索失败时怎么写

- 明确说"未找到可核实的公开参考配置"，再说明退回 P0 本地模板；
- 不得编造 URL、DOI 或"官方推荐值"；
- 若用户给了参考链接：先抓取核对版本与结构，再决定是整体复用还是只借结构。

## 8. 离线兜底

本工作区已覆盖的高频情景，无网络也能直接开工：

| 情景类型 | 本地现成文件 |
|---|---|
| 碳税（多档） | `input/policy/carbon_tax_0.xml`、`carbon_tax_10_5.xml`、`15_5`、`20_5`、`25_5` |
| 全球碳价 | `global_uct.xml`、`global_uct_phasein_no_constraint.xml`、`global_uct_spa1/2/5` |
| 净零/碳约束 | `carbon_cap_net_zero_2060_CN.xml`、`ghg_net0_constraint_global.xml` |
| 辐射强迫目标 | `policy_target_*.xml`、`forcing_target_*.xml` |
| 全球森林碳税 | `global_ffict.xml`、`global_ffict_in_constraint.xml` |
| 行业/区域政策 | `spa5_tax.xml`、`spa14_tax.xml`、`regional_uct_spa4.xml`、`states_policy_*.xml` |
| 目标寻优参数 | `policy_target_3p7_spa235.xml`（字段最全的样例） |
