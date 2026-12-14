# 情景配方手册（可直接复制）

> 每条配方 = 目标 → 改哪个文件 → XML 片段 → 怎么验证 → 风险。
> 所有片段均以本工作区实测结构为准；`X` 表示按 `regions-and-naming.md` 替换。
> 通用纪律：一次只做一条；先快速试跑（`stop-year=2050`）再全期运行。
>
> **编新情景前**：若该情景在网上可能有公开配置（碳税、净零、NDC、SSP、行业政策等），
> 先按 `public-references.md` 的优先级检索并复用，再回到本手册做适配。

## R1 只跑到 2050（快速验证，省一半时间）

- 文件：`exe/configuration_quicktest.xml`（由 `configuration.xml` 复制）
- 改动：

```xml
<Value name="stop-year">2050</Value>
```

- 验证：日志末尾 `All model periods solved correctly.`
- 风险：`stop-period` 是序号不是年份，**优先用 `stop-year`**；输出库务必另起名字。

## R2 切换到某个 SSP

- 文件：`exe/configuration.xml` 的 `<ScenarioComponents>` 中替换这几条（以 SSP1 为例，来自 `configuration_china_ssp1.xml` 实测）：

```xml
<Value name = "socioeconomics">../input/gcamdata/xml/socioeconomics_SSP1.xml</Value>
<Value name = "transportation">../input/gcamdata/xml/transportation_UCD_SSP1.xml</Value>
<Value name="bld">../input/gcamdata/xml/building_SSP1.xml</Value>
<Value name="aglu">../input/gcamdata/xml/ag_prodchange_ssp1_IRR_MGMT.xml</Value>
```

- 更省事的做法：直接 `gcam.exe -C configuration_china_ssp1.xml`（模板已配好，但输出库名与其他模板相同，先确认不会被覆盖）。
- 风险：只换 socioeconomics 不换需求侧组件，会造成人口/GDP 与终端需求不一致。

## R3 全国净零碳约束（数量型政策）

参考 `input/policy/carbon_cap_net_zero_2060_CN.xml`（实测含 **32 个世界区域 + 31 省**，共 63 个 region，**不含 6 个电网区域**）。

骨架：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<scenario name="NetZero60_RW">
  <world>
    <region name="China">
      <ghgpolicy name="CO2_CN">
        <market>China</market>
        <constraint year="2050">1065.3</constraint>
        <constraint year="2060">0.1</constraint>
        <constraint year="2065">-0.1</constraint>
      </ghgpolicy>
    </region>
    <!-- 31 个省：只挂接同一市场，不重复写 constraint -->
    <region name="AH"><ghgpolicy name="CO2_CN"><market>China</market></ghgpolicy></region>
    <region name="BJ"><ghgpolicy name="CO2_CN"><market>China</market></ghgpolicy></region>
    <!-- …其余省份同理，缺一个省就等于该省不受约束 -->
  </world>
</scenario>
```

- 验证：`worst_market_log.txt` 不应长期卡在 `CO2_CN`；结果库中全国排放应在约束年内贴住目标。
- 风险：
  1. 漏挂省份 → 约束"看起来生效但排放超目标"；
  2. `constraint` 单位是 **MtC**（百万吨碳），不是 CO2 质量；
  3. 该文件不含电网区域，若你要把电网区域排放也纳入，需要自行确认口径，不要想当然。
- 追加位置：`configuration.xml` 的 `</ScenarioComponents>` 前（`solver` 之后也可以，但建议紧跟 `delete_china` 之后、`solver` 之前）。

## R4 全国碳税（价格型政策）

参考 `input/policy/carbon_tax_0.xml` 的标准写法：**只在一个 region 给税率，其他 region 只挂接同一个 market**。

```xml
<?xml version="1.0" encoding="UTF-8"?>
<scenario name="carbon_tax_50">
  <world>
    <region name="China">
      <ghgpolicy name="CO2_CN">
        <market>China</market>
        <fixedTax year="2025" fillout="1">50</fixedTax>
      </ghgpolicy>
    </region>
    <region name="AH"><ghgpolicy name="CO2_CN"><market>China</market></ghgpolicy></region>
    <region name="BJ"><ghgpolicy name="CO2_CN"><market>China</market></ghgpolicy></region>
    <!-- …31 省全部挂接 -->
  </world>
</scenario>
```

- 递增税率（每 5 年一档）：

```xml
<fixedTax year="2025">50</fixedTax>
<fixedTax year="2030">100</fixedTax>
<fixedTax year="2040">200</fixedTax>
<fixedTax year="2050" fillout="1">300</fixedTax>
```

- 风险：现成的 `global_uct*.xml`、`spa5_tax.xml` 只覆盖 **32 个世界区域**，其中中国只有 `China` 一个 region，**省级子区域没有挂接**。直接拿来当"中国碳税"用，省里不会响应。要么改用含省份的文件，要么按上面骨架补挂接。

## R5 覆盖某个省的某个参数（通用定位法）

1. 定位目标节点：

```powershell
Select-String -Path input\gcamdata\xml\*.xml -Pattern '<region name="AH">' -List | Select-Object -ExpandProperty Path
Select-String -Path input\gcamdata\xml\elec_segments_CHINA.xml -Pattern 'pass-through-sector name="base load generation"' -Context 0,12
```

2. 复制"最小子树"到 `input/extra/ah_override.xml`，只保留要改的层级。下面是**已在本包真实文件里出现过的合法覆盖写法**（来自 `delete_invalid_provinces.xml` 对西藏的覆盖）：

```xml
<scenario>
  <world>
    <region name="XZ">
      <supplysector name="trn_pass_road_LDV_4W">
        <absolute-cost-logit>
          <base-value>0.06</base-value>
        </absolute-cost-logit>
      </supplysector>
    </region>
  </world>
</scenario>
```

3. 追加到配置并快速试跑。
- 风险：覆盖节点必须与原始层级完全一致；改 `logit`/`share-weight` 类竞争参数会改变基线，需保留一份未改基线作对比。

## R6 新增一个可对比的情景（不改坏基线）

三个动作一起做：

```xml
<Value name="scenarioName">CarbonTax50</Value>
<Value write-output="1" append-scenario-name="0" name="xmldb-location">../output/db_carbontax50</Value>
```

- 验证：运行后 `output/` 下出现新库，旧库时间戳不变。
- 风险：`scenarioName` 也写进结果库，批量模式下作为文件名前缀；命名不要含空格和中文。

## R7 批量跑多个情景

1. 在 `exe/` 下新建 `batch_demo.xml`：

```xml
<BatchRunner>
  <ComponentSet name="Policy">
    <FileSet name="_ref"></FileSet>
    <FileSet name="_tax50">
      <Value name="ctax">../input/policy/carbon_tax_0.xml</Value>
    </FileSet>
  </ComponentSet>
</BatchRunner>
```

2. 配置中改：

```xml
<Value name="BatchFileName">batch_demo.xml</Value>
<Value name="BatchMode">1</Value>
```

- 验证：日志出现 `All model runs completed successfully`；结果库名带 FileSet 后缀。
- 风险：本包默认的 `batch_ag.xml` **不存在**，别直接把 `BatchMode` 改成 1；多 `ComponentSet` 会做**全排列**，情景数会爆炸。

## R8 查看结果并做全国合计

1. `ModelInterface/run-model-interface.bat` → File → DB Open → 选库；
2. 选 `GCAM China` 组查询；
3. 中国总量：31 省 + 6 电网区域 + `China` 全选后求和；
4. 导出：Ctrl+C 粘贴到 Excel（表头需自己补）。

## R9 运行失败后的一键诊断

```powershell
powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\diagnose-log.ps1
```

输出：成功/失败结论、失败期、命中的报错签名、最差市场、下一步建议。

## R10 断点续跑（省时间的高级用法）

1. 第一次：`stop-year=2050`，正常跑完；
2. 第二次：把 `stop-year` 改回 `-1`，并设置 `restart-year=2050`；
3. 两次必须使用**同一套** ScenarioComponents，否则价格语义不一致。
- 风险：日志出现 `Could not open restart file: ... expected: ...` 说明状态维度不匹配，应清空 `exe/restart/` 重跑。
