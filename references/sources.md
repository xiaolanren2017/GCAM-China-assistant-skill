# 知识库来源与文件清单

检索/下载时间：**2026-12-11**。所有对外引用应优先使用下列原始出处。

## 1. GCAM-China（UMD-CGS 维护，v8）

| 资料 | 地址 | 本地文件 |
|---|---|---|
| 官方入口 / 下载 / Get Started / 引用格式 | https://umd-cgs.github.io/metarepo_gcam-china/index.html | — |
| 模型说明页（Description / Features / Get Started / Queries） | https://umd-cgs.github.io/metarepo_gcam-china/metarepo.html | — |
| **GCAM-China-v8 模型文档论文**（官方"用户手册"性质的补充文档） | https://doi.org/10.5194/egusphere-2026-1919<br>https://egusphere.copernicus.org/preprints/2026/egusphere-2026-1919/egusphere-2026-1919.pdf | `references/manual/GCAM-China-v8-documentation-paper.pdf`（2.8 MB） |
| 社区指南（英文） | https://umd-cgs.github.io/metarepo_gcam-china/GCAM-China%20community%20guideline_English.pdf | `references/manual/GCAM-China-community-guideline_English.pdf` |
| 代码与发行包 | https://github.com/umd-cgs/gcam-china ；https://github.com/umd-cgs/gcam-china/releases | — |
| 省代码映射权威文件 | https://github.com/umd-cgs/gcam-china/blob/main/input/gcamdata/inst/extdata/gcam-china/province_names_mappings.csv | 本工作区同名 CSV |

论文建议引用格式（模型文档）：

> Xu, S., Liu, Y., Yu, S., et al.: GCAM-China-v8: An Integrated Global-to-Provincial Framework for Assessing China's Energy and Emission Futures, EGUsphere [preprint], https://doi.org/10.5194/egusphere-2026-1919, 2026.

## 2. 核心 GCAM 文档（v8.2，与 GCAM-China v8 的基座版本一致）

官方文档站：https://jgcri.github.io/gcam-doc/ ；文档归档：https://zenodo.org/records/15581183

本地副本位于 `references/core-gcam-v8.2/`，来源为官方仓库 `JGCRI/gcam-doc` 的 `v8.2` 目录：

| 文件 | 覆盖内容 | 本助手用途 |
|---|---|---|
| `user-guide.md` | 配置文件全部字段、批量模式、target finder、ModelInterface | 配置修改与运行的核心依据 |
| `policies.md` | 排放政策、链接市场、能源/土地利用政策、政策成本 | 加碳税/约束/多气体 |
| `policies_examples.md` | 政策 XML 示例 | 生成政策组件骨架 |
| `solver.md` | 求解器算法、参数、solution-info-filter 谓词 | 求解失败调参 |
| `details_inputs.md` | 输入 XML 总体结构 | 定位参数层级 |
| `inputs_supply.md` | 供给侧输入（supplysector/subsector/technology） | 改技术参数 |
| `inputs_demand.md` | 需求侧输入 | 改需求参数 |
| `overview.md` | 模型总体结构 | 概念澄清 |
| `ssp.md` | SSP 情景设定 | 切换 SSP |
| `choice.md` | 离散选择（logit）机制 | 份额/成本参数 |
| `data-system.md` | gcamdata 数据系统入口 | 说明本包**不需要**重跑数据系统 |
| `common_assumptions.md` | 通用假设与单位 | 单位口径核对 |

> 注：文档站当前首页默认显示 v9.1，但本发行包基于 **v8.2**，因此知识库固定使用 `v8.2` 目录下的文本。

## 3. 工作区实测来源（非网络）

| 文件 | 用途 |
|---|---|
| `exe/configuration.xml`、`exe/configuration_china*.xml` | 配置项与默认值 |
| `exe/run-gcam.bat` | 运行入口、`JAVA_HOME` |
| `exe/logs/*` | 成功基线与日志格式 |
| `input/gcamdata/inst/extdata/gcam-china/province_names_mappings.csv` | 省代码 / 电网归属 |
| `input/gcamdata/inst/extdata/gcam-china/province_and_basin.csv` | 省-流域映射 |
| `input/gcamdata/xml/*_CHINA.xml` | 部门与技术名（实测字符串） |
| `input/policy/carbon_tax_0.xml`、`policy_target_3p7_spa235.xml` | 政策组件骨架 |
| `input/solution/cal_broyden_config.xml` | 求解器参数现状 |
| `gcam.exe` 内嵌字符串 | 报错原文核对 |

## 4. 使用边界

- 本知识库只服务于**配置、情景 XML、批处理与运行诊断**；不含 GCAM 源码与 gcamdata 的修改方法。
- 官方文档中的示例数值（税率、初值、容差）是**示例**，不得当作中国情景的推荐参数直接引用。
- 引用模型结果时按官方要求写作 "GCAM-China v8" 并引用上述论文。
