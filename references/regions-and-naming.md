# 区域代码、流域与技术命名

> 全部取自本工作区的实测数据文件：
> `input/gcamdata/inst/extdata/gcam-china/province_names_mappings.csv`、
> `province_and_basin.csv`、`input/extra/delete_invalid_provinces.xml`，以及各 `*_CHINA.xml`。

## 1. 空间层级（与核心 GCAM 的差别）

| 层级 | 本模型的处理 | XML 中的 region 名 |
|---|---|---|
| 全球 | 32 个大区，中国作为一个大区保留 | 其他国家原名（如 `USA`、`India`） |
| 中国全国 | 作为**残差区域**保留 | `China` |
| 省级 | 31 个省级子区域 | 两字母代码：`AH`、`BJ`、`CQ` … |
| 电网 | 6 个电网区域（电力可跨省交易） | `North China Grid` 等英文全名 |
| 流域 | 农业土地利用/生物质按流域划分（12 个中国流域口径） | 流域英文名：`Yangtze`、`HuangHeR` … |

**重要纠正**：本发行包**不存在** `CHN`、`CHN_NORTH`、`CHN_SOUTH`、`CHN_EAST`、`CHN_WEST` 这类代码。
省级代码是 `AH`/`BJ`/`GD` 这样的两字母缩写，全国是 `China`，电网是英文全名。写错 region 名不会报"未知变量"，而是静默不生效或解析告警，务必按本表核对。

## 2. 省份代码表（33 行，其中 HK/MC 被删除）

| 代码 | 省/市 | 所属大区 | 电网区域 |
|---|---|---|---|
| AH | 安徽 | East China | East China Grid |
| BJ | 北京 | North China | North China Grid |
| CQ | 重庆 | Southwest | Central China Grid |
| FJ | 福建 | East China | East China Grid |
| GD | 广东 | South China | China Southern Power Grid |
| GS | 甘肃 | Northwest | Northwest China Grid |
| GX | 广西 | South China | China Southern Power Grid |
| GZ | 贵州 | Southwest | China Southern Power Grid |
| HA | 河南 | South China | Central China Grid |
| HB | 湖北 | South China | Central China Grid |
| HE | 河北 | North China | North China Grid |
| HI | 海南 | South China | China Southern Power Grid |
| HL | 黑龙江 | Northeast | Northeast China Grid |
| HN | 湖南 | South China | Central China Grid |
| JL | 吉林 | Northeast | Northeast China Grid |
| JS | 江苏 | East China | East China Grid |
| JX | 江西 | East China | Central China Grid |
| LN | 辽宁 | Northeast | Northeast China Grid |
| NM | 内蒙古 | North China | North China Grid |
| NX | 宁夏 | Northwest | Northwest China Grid |
| QH | 青海 | Northwest | Northwest China Grid |
| SC | 四川 | Southwest | Central China Grid |
| SD | 山东 | East China | North China Grid |
| SH | 上海 | East China | East China Grid |
| SN | 陕西 | Northwest | Northwest China Grid |
| SX | 山西 | North China | North China Grid |
| TJ | 天津 | North China | North China Grid |
| XJ | 新疆 | Northwest | Northwest China Grid |
| XZ | 西藏 | Southwest | Northwest China Grid |
| YN | 云南 | Southwest | China Southern Power Grid |
| ZJ | 浙江 | East China | East China Grid |
| ~~HK~~ | 香港 | 已删除 | 由 `delete_invalid_provinces.xml` 删除 |
| ~~MC~~ | 澳门 | 已删除 | 由 `delete_invalid_provinces.xml` 删除 |

注意：`SN`=陕西，`SX`=山西；`HB`=湖北，`HE`=河北；`HA`=河南，`HN`=湖南。这些组合极易写混。

## 3. 电网区域（6 个，作为独立 region 出现）

- `North China Grid`
- `Northeast China Grid`
- `East China Grid`
- `Central China Grid`
- `Northwest China Grid`
- `China Southern Power Grid`

电力交易以 supplysector/technology 形式建模，例如 `elec_segments_CHINA.xml` 中的 `electricity trade` 部门，以及技术项 `East China Grid electricity trade`、`China Southern Power Grid electricity trade`。

## 4. 流域（与省份关联的 basin 名）

`province_and_basin.csv` 中共出现 21 个流域名：
`RusCstSE`、`Gobi`、`AmurR`、`ObR`、`BoHai`、`LBalkash`、`ZiyaHe`、`ChinaCst`、`HuangHeR`、`Tarim`、`IndusR`、`Tibet`、`Yangtze`、`XunJiang`、`Hong`、`GangesR`、`SChinaSea`、`Hainan`、`Mekong`、`Salween`、`IrrawaddyR`。

土地利用/水部门的 LandNode 名由「类型 + "_" + 流域名」拼接，例如 `AgroForestLand_HuangHeR`、`CropLand_Yangtze`。

数据陷阱：映射表中 `Yangtze` 同时出现 ID 106 与 107（山东那条为 107），引用流域时不要自己拼 ID。

## 5. 部门（supplysector）命名实测

| 模块文件 | supplysector 名 |
|---|---|
| `elec_segments_CHINA.xml` | `electricity`、`electricity domestic supply`、`electricity trade`、`base load generation`、`intermediate generation`、`peak generation`、`subpeak generation`、`peak electricity`、`subpeak electricity`、`off peak electricity`、`intermediate electricity`、`electricity_net_ownuse`、`elect_td_bld` |
| `industry_CHINA_high_demand.xml` | `other industry`、`other industrial energy use`、`other industrial feedstocks`、`regional iron and steel`、`traded iron and steel`、`FoodDemand_Staples`、`FoodDemand_NonStaples` |
| `transportation_CHINA.xml` | `trn_pass`、`trn_pass_road`、`trn_pass_road_LDV`、`trn_pass_road_LDV_4W`、`trn_freight`、`trn_freight_road`、`trn_aviation_intl`、`trn_shipping_intl` |
| `building_CHINA.xml` | 105 个，按城乡/终端/收入十分位拆分，如 `comm cooling`、`comm heating`、`comm appliances`、`comm lighting`、`comm hot water_cooking`、`resid_urban cooling modern_d1`…`d10`、`resid_rural heating modern_d1`…`d10` |
| `hydrogen_CHINA.xml` | `H2 central production`、`H2 industrial`、`H2 pipeline`、`H2 liquid truck`、`H2 retail delivery`、`H2 retail dispensing`、`H2 wholesale delivery`、`H2 wholesale dispensing` |
| `heat_china.xml` | `district heat`、`base load generation`、`intermediate generation`、`peak generation`、`subpeak generation` |
| `Cstorage_CHINA.xml` | `carbon-storage`（子部门 `onshore carbon-storage`，省级 `resource` 同名） |

## 6. 技术（technology）命名实测

`elec_segments_CHINA.xml` 共 64 个技术名，注意其中**含空格**：

```
coal_base_conv pul, coal_base_conv pul_CCS, coal_base_IGCC, coal_base_IGCC_CCS,
coal_int_conv pul, coal_int_conv pul_CCS, coal_int_IGCC, coal_int_IGCC_CCS,
coal_peak_conv pul, coal_subpeak_conv pul,
gas_base_CC, gas_base_CC_CCS, gas_int_CC, gas_int_CC_CCS,
gas_peak_CC, gas_peak_CC_CCS, gas_peak_steam/CT, gas_subpeak_CC,
gas_subpeak_CC_CCS, gas_subpeak_steam/CT,
biomass_base_conv, biomass_base_conv_CCS, biomass_base_IGCC, biomass_base_IGCC_CCS,
biomass_int_conv, biomass_int_conv_CCS, biomass_int_IGCC, biomass_int_IGCC_CCS,
hydro_base, hydro_int, hydro_peak, CSP_base_storage, geo_base, battery,
electricity, electricity trade, electricity_net_ownuse,
East China Grid electricity trade, Central China Grid electricity trade,
China Southern Power Grid electricity trade, ...
```

命名陷阱：
1. **大小写敏感**：`CCS` 必须大写；`_CC_CCS` 与 `_CC` 是两个技术。
2. **空格与斜杠**：`coal_base_conv pul` 中 `pul` 前是一个空格；`gas_peak_steam/CT` 含 `/`。
3. 省级覆盖文件可能新增/删除技术（如 `A23.elecS_tech_mapping_cool.csv` 派生的煤电 vintage 技术），改名前必须在该 region 实际出现的节点里核对。

## 7. 名称核对命令（PowerShell，可直接复制）

```powershell
# 某个 supplysector 出现在哪些文件
Select-String -Path input\gcamdata\xml\*.xml -Pattern '<supplysector name="electricity"' -List |
  Select-Object -ExpandProperty Path

# 某个技术在哪些文件、哪些 region 下
Select-String -Path input\gcamdata\xml\elec_segments_CHINA.xml -Pattern '<technology name="coal_base_conv pul_CCS"' -Context 0,0

# 列出某文件全部 supplysector
(Select-String -Path input\gcamdata\xml\industry_CHINA_high_demand.xml -Pattern '<supplysector name="([^"]+)"' -AllMatches).Matches.Groups |
  Where-Object { $_.Name -eq '1' } | Select-Object -ExpandProperty Value | Sort-Object -Unique

# 查一个 region 是否存在
Select-String -Path input\gcamdata\xml\socioeconomics_CHINA.xml -Pattern '<region name="HA"'
```

## 8. 全国汇总口径

查询中国总量时，要**同时选中 31 个省级 region + 6 个电网 region + `China`**，再求和。
原因：`China` 是全国值与省级合计之间的残差，单独取 `China` 会严重低估。
