#requires -Version 5.0
<#
.SYNOPSIS
    重新生成知识库的"自动事实"文件 references\auto-facts.md。

.DESCRIPTION
    迁移到新工作区或模型版本变化后运行。会重新采集：
      版本指纹、配置现状、省份/电网/流域清单、关键部门与技术名单、上次运行结论。
    生成物与手写文档冲突时，以 auto-facts.md 为准（它来自当前工作区实测）。

    同时会把新的版本指纹写入 references\version-fingerprint.json。

.PARAMETER Workspace
    工作区根目录（含 exe）。默认自动向上查找。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\refresh-facts.ps1
#>
param(
    [string]$Workspace = ""
)

$ErrorActionPreference = "Stop"

function Resolve-WorkspaceRoot {
    param([string]$StartDir)
    $dir = [IO.DirectoryInfo]$StartDir
    while ($null -ne $dir) {
        if (Test-Path (Join-Path $dir.FullName "exe")) { return $dir.FullName }
        $dir = $dir.Parent
    }
    return $null
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillDir  = Split-Path -Parent $scriptDir
$refDir    = Join-Path $skillDir "references"

if ([string]::IsNullOrWhiteSpace($Workspace)) {
    $root = Resolve-WorkspaceRoot -StartDir $scriptDir
    if ($null -eq $root) { $root = Resolve-WorkspaceRoot -StartDir (Get-Location).Path }
} else { $root = [IO.Path]::GetFullPath($Workspace) }

if ($null -eq $root) {
    Write-Host "未找到工作区（含 exe 的目录）。请用 -Workspace 指定。" -ForegroundColor Red
    exit 1
}

$detectScript = Join-Path $scriptDir "detect-version.ps1"

Write-Host ("工作区: " + $root)
Write-Host "采集版本指纹…"

# 更新基线
& powershell -NoProfile -ExecutionPolicy Bypass -File $detectScript -Workspace $root -Update | Out-Null

# 取结构化事实
$json = & powershell -NoProfile -ExecutionPolicy Bypass -File $detectScript -Workspace $root -Json
$facts = $json | ConvertFrom-Json

$exeDir   = Join-Path $root "exe"
$xmlDir   = Join-Path $root "input\gcamdata\xml"
$chinaDir = Join-Path $root "input\gcamdata\inst\extdata\gcam-china"

function Get-Names {
    param([string]$Path, [string]$Tag)
    if (-not (Test-Path $Path)) { return @() }
    $names = @()
    $ms = Select-String -Path $Path -Pattern ('<' + $Tag + ' name="([^"]+)"') -AllMatches
    foreach ($m in $ms) { foreach ($g in $m.Matches) { $names += $g.Groups[1].Value } }
    return @($names | Sort-Object -Unique)
}

$sb = New-Object System.Text.StringBuilder
function Add-Line { param([string]$Text = "") [void]$sb.AppendLine($Text) }

Add-Line "# 自动事实（由脚本生成，勿手改）"
Add-Line ""
Add-Line ("> 生成时间：{0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
Add-Line ("> 工作区：``{0}``" -f $root)
Add-Line "> 与手写文档冲突时，**以本文件为准**（数据来自当前工作区实测）。"
Add-Line ""
Add-Line "## 1. 版本指纹"
Add-Line ""
Add-Line "| 项 | 值 |"
Add-Line "|---|---|"
Add-Line ("| 核心 GCAM 版本 | {0} |" -f $facts.coreGcamVersion)
Add-Line ("| gcamdata 版本 | {0} |" -f $facts.gcamDataVersion)
Add-Line ("| 起始年 / 基准年 / 末期 | {0} / **{1}** / {2} |" -f $facts.startYear, $facts.baseYear, $facts.endYear)
Add-Line ("| 情景组件数 | {0} |" -f $facts.scenarioComponents)
Add-Line ("| 省份代码数 | {0} |" -f @($facts.provinceCodes).Count)
Add-Line ("| 电网区域数 | {0} |" -f @($facts.gridRegions).Count)
Add-Line ("| 电力技术数 | {0} |" -f $facts.electricityTechCount)
Add-Line ("| 中国省级电力模块 | {0} |" -f $(if ($facts.hasChinaElectricityModule) { "存在" } else { "**缺失**" }))
Add-Line ""

# 配置现状
$cfgPath = Join-Path $exeDir "configuration.xml"
if (Test-Path $cfgPath) {
    try {
        [xml]$cfg = [xml](Get-Content $cfgPath -Raw)
        $bools = $cfg.Configuration.Bools.Value
        Add-Line "## 2. 配置现状（configuration.xml）"
        Add-Line ""
        Add-Line "| 项 | 值 |"
        Add-Line "|---|---|"
        foreach ($n in @("scenarioName", "xmldb-location", "BatchFileName", "policy-target-file")) {
            $v = $null
            $v = ($cfg.Configuration.Strings.Value | Where-Object { $_.name -eq $n }).InnerText
            if (-not $v) { $v = ($cfg.Configuration.Files.Value | Where-Object { $_.name -eq $n }).InnerText }
            Add-Line ("| {0} | {1} |" -f $n, $v)
        }
        foreach ($n in @("CalibrationActive", "BatchMode", "find-path", "createCostCurve", "QuitFirstFailure")) {
            $v = ($bools | Where-Object { $_.name -eq $n }).InnerText
            Add-Line ("| {0} | {1} |" -f $n, $v)
        }
        foreach ($n in @("stop-year", "stop-period", "restart-year")) {
            $v = ($cfg.Configuration.Ints.Value | Where-Object { $_.name -eq $n }).InnerText
            Add-Line ("| {0} | {1} |" -f $n, $v)
        }
        Add-Line ""

        # 缺失组件
        $missing = @()
        foreach ($c in $cfg.Configuration.ScenarioComponents.Value) {
            $rel = $c.InnerText
            $p = [IO.Path]::GetFullPath((Join-Path $exeDir $rel))
            if (-not (Test-Path $p)) { $missing += $rel }
        }
        Add-Line ("缺失的情景组件：**{0}**" -f $(if ($missing.Count -eq 0) { "无" } else { ($missing -join "；") }))
        Add-Line ""
    } catch {
        Add-Line "## 2. 配置现状"
        Add-Line ""
        Add-Line ("configuration.xml 解析失败：{0}" -f $_.Exception.Message)
        Add-Line ""
    }
}

# 区域
$pmPath = Join-Path $chinaDir "province_names_mappings.csv"
if (Test-Path $pmPath) {
    Add-Line "## 3. 省份 / 电网（province_names_mappings.csv）"
    Add-Line ""
    Add-Line "> 映射表含 33 行（含 HK、MC）；``input/extra/delete_invalid_provinces.xml`` 会删除这两个区域，实际建模为 31 个省级区域。"
    Add-Line ""
    Add-Line "| 代码 | 名称 | 大区 | 电网区域 |"
    Add-Line "|---|---|---|---|"
    $rows = Get-Content $pmPath | Where-Object { $_ -and -not $_.StartsWith("#") }
    if ($rows.Count -gt 1) {
        foreach ($r in $rows[1..($rows.Count - 1)]) {
            $f = $r -split ","
            if ($f.Count -ge 6) { Add-Line ("| {0} | {1} | {2} | {3} |" -f $f[0], $f[2], $f[1], $f[5].Trim()) }
        }
    }
    Add-Line ""
}

$pbPath = Join-Path $chinaDir "province_and_basin.csv"
if (Test-Path $pbPath) {
    $rows = Get-Content $pbPath | Where-Object { $_ -and -not $_.StartsWith("#") }
    if ($rows.Count -gt 1) {
        $basins = @($rows[1..($rows.Count - 1)] | ForEach-Object { ($_ -split ",")[1] } | Sort-Object -Unique)
        Add-Line "## 4. 流域（province_and_basin.csv，去重）"
        Add-Line ""
        Add-Line ("共 {0} 个：{1}" -f $basins.Count, ($basins -join "、"))
        Add-Line ""
    }
}

# 部门与技术
Add-Line "## 5. 关键模块的部门（supplysector）"
Add-Line ""
Add-Line "| 文件 | 部门数 | 部门名（截断） |"
Add-Line "|---|---|---|"
$modules = @("elec_segments_CHINA.xml", "industry_CHINA_high_demand.xml", "transportation_CHINA.xml",
             "building_CHINA.xml", "hydrogen_CHINA.xml", "heat_china.xml", "Cstorage_CHINA.xml")
foreach ($f in $modules) {
    $p = Join-Path $xmlDir $f
    if (Test-Path $p) {
        $names = Get-Names -Path $p -Tag "supplysector"
        $show = $names
        if ($show.Count -gt 10) { $show = $show[0..9] }
        Add-Line ("| {0} | {1} | {2}{3} |" -f $f, $names.Count, ($show -join "、"), $(if ($names.Count -gt 10) { " …" } else { "" }))
    } else {
        Add-Line ("| {0} | - | **文件不存在** |" -f $f)
    }
}
Add-Line ""

$elecPath = Join-Path $xmlDir "elec_segments_CHINA.xml"
if (Test-Path $elecPath) {
    $techs = Get-Names -Path $elecPath -Tag "technology"
    Add-Line "## 6. 电力技术清单（elec_segments_CHINA.xml）"
    Add-Line ""
    Add-Line ("共 {0} 个（名称含空格与 ``/``，复制时注意）：" -f $techs.Count)
    Add-Line ""
    $show = $techs
    if ($show.Count -gt 80) { $show = $show[0..79] }
    Add-Line ('```')
    Add-Line ($show -join ", ")
    Add-Line ('```')
    Add-Line ""
}

# 上次运行
$logPath = Join-Path $exeDir "logs\main_log.txt"
Add-Line "## 7. 上次运行"
Add-Line ""
if (Test-Path $logPath) {
    $tail = @(Get-Content $logPath -Tail 300)
    $ok = (($tail -join "`n") -match "Model exiting successfully") -or (($tail -join "`n") -match "All model periods solved correctly")
    $lastPeriod = $null
    foreach ($l in $tail) { if ($l -match "Iterations period\s*(\d+)") { $lastPeriod = $Matches[1] } }
    Add-Line ("| 项 | 值 |")
    Add-Line ("|---|---|")
    Add-Line ("| 日志时间 | {0} |" -f (Get-Item $logPath).LastWriteTime)
    Add-Line ("| 结论 | {0} |" -f $(if ($ok) { "成功" } else { "未成功/未完成" }))
    Add-Line ("| 最后求解期 | {0} |" -f $lastPeriod)
} else {
    Add-Line "尚无 main_log.txt（模型未运行过）。"
}
Add-Line ""

$outPath = Join-Path $refDir "auto-facts.md"
Set-Content -Path $outPath -Value $sb.ToString() -Encoding UTF8

Write-Host ""
Write-Host ("已生成: " + $outPath) -ForegroundColor Green
Write-Host ("版本基线已同步: " + (Join-Path $refDir "version-fingerprint.json"))
Write-Host "下一步：若检测到版本差异，按 references/versioning.md 逐项核对。"
