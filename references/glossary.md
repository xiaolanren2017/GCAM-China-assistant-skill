# GCAM 术语表（面向新手）

> 只解释"改配置时会遇到"的概念。每个词给出：是什么 → 在 XML 里长什么样 → 新手要注意什么。

## 1. 结构层级（从大到小）

```
scenario           一个情景（一个 XML 组件的根节点）
└── world          全球容器
    └── region     区域（China / AH / North China Grid / USA …）
        └── supplysector   部门（如 electricity、trn_pass、comm heating）
            └── subsector  子部门（如 coal、gas、biomass 发电分组）
                └── technology  具体技术（如 coal_base_conv pul_CCS）
```

- **改参数就是沿这条路径走到某个节点，改它的某个子元素**。
- `region` 是政策/区域参数的作用范围；`supplysector` 及以下才是技术经济参数。

## 2. 常见节点与参数

| 术语 | 含义 | 新手注意 |
|---|---|---|
| `supplysector` | 一个产品或服务的供给部门 | 名字必须与模型内一致（大小写、空格敏感） |
| `subsector` | 部门内的竞争分组 | 组内技术按 logit 竞争份额 |
| `technology` | 最末端技术 | 改效率/成本就改到这里 |
| `input-coefficient` | 投入产出系数（每单位产出需要多少投入） | 改它等价于改效率，会影响校准 |
| `share-weight` | 份额权重 | 与 `logit-exponent` 一起决定竞争结果，不要随意动 |
| `logit-exponent` | 离散选择敏感度 | 越大越"唯成本论"，越小越"黏" |
| `CalibrationActive` | 基准年校准开关 | 正常保持 1；关掉会破坏基准年一致性 |
| `calibration` | 用历史数据反推基准年参数 | 校准期是 2021 及以前 |
| `market` | 市场（价格在此出清） | 政策通过"挂接同一市场"生效 |
| `ghgpolicy` | 温室气体政策 | 里面放 `fixedTax`（价格型）或 `constraint`（数量型） |
| `fixedTax` | 固定税率 | `fillout="1"` 表示后续年份沿用 |
| `constraint` | 排放上限 | 单位是 MtC（百万吨碳），负值表示允许负排放 |
| `policy-target-runner` | 目标寻优配置 | 给"目标值"，让模型自己找税率路径 |
| `period` | 模型期序号（1975=1） | `stop-period` 用它；`stop-year` 用年份，更直观 |
| `base year` | 基准年 2021 | 基准年不闭合，后面全错 |
| `trial-value` / `RES` | 求解器内部市场类型 | 日志里出现属正常，不等于报错 |

## 3. 单位与量纲（最容易出错）

| 量 | GCAM 惯用单位 | 提醒 |
|---|---|---|
| 能源 | EJ（艾焦） | 1 EJ ≈ 23.9 Mtoe |
| CO2 | MtC（百万吨碳） | 转 CO2 质量要 × 44/12 ≈ 3.667 |
| 价格 | 1975 美元 / GJ | 与人民币当期价格差几个数量级，不要直接比对 |
| 电力 | EJ 或 TWh（取决于查询） | 看查询定义，别混用 |
| 土地 | thous km² | |
| 水 | km³ | |

> 具体单位以查询（query）定义为准，ModelInterface 结果表头通常会标注。

## 4. 政策与情景术语

| 术语 | 含义 |
|---|---|
| Reference / 基线 | 无额外气候政策的参考情景 |
| SSP1–SSP5 | 共享社会经济路径，改变人口/GDP/需求 |
| 碳税（carbon tax） | 价格型政策，`fixedTax` |
| 碳约束（carbon cap） | 数量型政策，`constraint` |
| 目标寻优（target finder） | 给定气候目标，反解税率路径 |
| 负排放预算（negative emissions budget） | 允许的净负排放总量，日志中常见 `globalnegative_emiss_budget` |
| CCS / BECCS / DAC | 碳捕集封存 / 生物质能+CCS / 直接空气捕集 |
| UCT | 全球统一碳价类政策文件（`input/policy/global_uct*.xml`） |

## 5. 看到这些词不用慌

- `worst_market_log.txt` 里的 `Broyden-linearPrice: -1 ...`：迭代中间状态，不是错误。
- `solver_log.csv`：迭代记录。
- `globalnegative_emiss_budget` 出现在最差市场：该模型配置下的常态观察点。
- 日志中 `Period 21`：第 21 个模型期（不是 2021 年）。
