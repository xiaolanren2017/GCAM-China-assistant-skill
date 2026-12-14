#requires -Version 5.0
<#
.SYNOPSIS
    检测当前 GCAM-China 工作区的模型版本与关键结构，并与知识库基线比对。

.DESCRIPTION
    迁移到新文件夹/新电脑后先运行本脚本：
      - 一致：可正常使用现有知识库
      - 不一致：按提示执行 refresh-facts.ps1 刷新知识库，必要时重新获取对应版本官方文档

    检测项：核心 GCAM 版本（gcam.exe 字符串）、gcamdata 版本（DESCRIPTION）、基准年/末期
    （modeltime.xml）、情景组件数、省份数与电网区域（province_names_mappings.csv）、
    电力技术数（elec_segments_CHINA.xml）。

    退出码：0=一致；2=存在差异/无法确认；1=工作区定位失败。

.PARAMETER Workspace
    工作区根目录（含 exe 的目录）。默认从脚本位置向上查找。

.PARAMETER Update
    把当前检测结果写入知识库基线 references/version-fingerprint.json（旧文件备份为 .bak）。

.PARAMETER Json
    以 JSON 输出检测结果（供其他脚本调用），不做比对。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\detect-version.ps1
#>
param(
    [string]$Workspace = "",
    [switch]$Update,
    [switch]$Json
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

if ([string]::IsNullOrWhiteSpace($Workspace)) {
    $root = Resolve-WorkspaceRoot -StartDir $scriptDir
    if ($null -eq $root) { $root = Resolve-WorkspaceRoot -StartDir (Get-Location).Path }
} else {
    $root = [IO.Path]::GetFullPath($Workspace)
}

if ($null -eq $root -or -not (Test-Path (Join-Path $root "exe"))) {
    Write-Host "未找到含 exe 目录的工作区根目录。请用 -Workspace 指定。" -ForegroundColor Red
    exit 1
}

$exeDir   = Join-Path $root "exe"
$xmlDir   = Join-Path $root "input\gcamdata\xml"
$chinaDir = Join-Path $root "input\gcamdata\inst\extdata\gcam-china"

function Get-CoreVersion {
    $exe = Join-Path $exeDir "gcam.exe"
    if (Test-Path $exe) {
        $bytes = [IO.File]::ReadAllBytes($exe)
        $ascii = [Text.Encoding]::ASCII.GetString($bytes)
        $m = [regex]::Match($ascii, 'gcam-v(\d+\.\d+)')
        if ($m.Success) { return $m.Groups[1].Value }
    }
    return $null
}

function Get-DataVersion {
    $d = Join-Path $root "input\gcamdata\DESCRIPTION"
    if (Test-Path $d) {
        $m = [regex]::Match((Get-Content $d -Raw), '(?m)^Version:\s*([0-9.]+)')
        if ($m.Success) { return $m.Groups[1].Value }
    }
    return $null
}

$facts = [ordered]@{}
$facts["workspace"] = $root
$facts["detectedAt"] = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$facts["coreGcamVersion"] = Get-CoreVersion
$facts["gcamDataVersion"] = Get-DataVersion

# modeltime
$mtPath = Join-Path $xmlDir "modeltime.xml"
if (Test-Path $mtPath) {
    try {
        [xml]$mt = [xml](Get-Content $mtPath -Raw)
        $mtNode = $mt.scenario.modeltime
        $facts["baseYear"]  = [int]$mtNode.SelectSingleNode("final-calibration-year").InnerText
        $facts["endYear"]   = [int]$mtNode.SelectSingleNode("end-year").InnerText
        $facts["startYear"] = [int]$mtNode.SelectSingleNode("start-year").InnerText
    } catch { }
}

# 配置与组件
$cfgPath = Join-Path $exeDir "configuration.xml"
if (Test-Path $cfgPath) {
    try {
        [xml]$cfg = [xml](Get-Content $cfgPath -Raw)
        $facts["scenarioComponents"] = @($cfg.Configuration.ScenarioComponents.Value).Count
        $facts["batchMode"] = (($cfg.Configuration.Bools.Value | Where-Object { $_.name -eq "BatchMode" }).InnerText)
        $facts["scenarioName"] = ($cfg.Configuration.Strings.Value | Where-Object { $_.name -eq "scenarioName" }).InnerText
        $facts["xmldbLocation"] = ($cfg.Configuration.Files.Value | Where-Object { $_.name -eq "xmldb-location" }).InnerText
    } catch { }
}

# 省份与电网
$pmPath = Join-Path $chinaDir "province_names_mappings.csv"
if (Test-Path $pmPath) {
    $rows = Get-Content $pmPath | Where-Object { $_ -and -not $_.StartsWith("#") }
    if ($rows.Count -gt 1) {
        $data = $rows[1..($rows.Count - 1)]
        $facts["provinceCodes"] = @($data | ForEach-Object { ($_ -split ",")[0] } | Sort-Object -Unique)
        $facts["gridRegions"] = @($data | ForEach-Object { ($_ -split ",")[5] } | Sort-Object -Unique)
    }
}

# 电力技术
$elecPath = Join-Path $xmlDir "elec_segments_CHINA.xml"
$facts["hasChinaElectricityModule"] = (Test-Path $elecPath)
if (Test-Path $elecPath) {
    $matches = Select-String -Path $elecPath -Pattern '<technology name="([^"]+)"' -AllMatches
    $techs = @()
    foreach ($m in $matches) { foreach ($g in $m.Matches) { $techs += $g.Groups[1].Value } }
    $facts["electricityTechCount"] = @($techs | Sort-Object -Unique).Count
}

if ($Json) {
    $facts | ConvertTo-Json -Depth 5
    exit 0
}

# ---------- 基线比对 ----------
$baselinePath = Join-Path $skillDir "references\version-fingerprint.json"
$baseline = $null
if (Test-Path $baselinePath) {
    try { $baseline = Get-Content $baselinePath -Raw | ConvertFrom-Json } catch { }
}

Write-Host "GCAM-China 版本检测" -ForegroundColor Cyan
Write-Host ("工作区: " + $root)
Write-Host ("核心 GCAM: {0}    gcamdata: {1}    基准年: {2}    末期: {3}" -f $facts["coreGcamVersion"], $facts["gcamDataVersion"], $facts["baseYear"], $facts["endYear"])
Write-Host ("情景组件: {0}    省份(映射表): {1}    电网: {2}    电力技术: {3}" -f $facts["scenarioComponents"], @($facts["provinceCodes"]).Count, @($facts["gridRegions"]).Count, $facts["electricityTechCount"])
Write-Host ("-" * 78)

if ($Update) {
    if (Test-Path $baselinePath) { Copy-Item $baselinePath ($baselinePath + ".bak") -Force }
    $facts | ConvertTo-Json -Depth 5 | Set-Content -Path $baselinePath -Encoding UTF8
    Write-Host ("已更新知识库基线: " + $baselinePath) -ForegroundColor Green
    Write-Host "提示：若同时更换了模型大版本，请按 references/versioning.md 重新获取对应版本官方文档。"
    exit 0
}

if ($null -eq $baseline) {
    Write-Host "知识库尚无版本基线。执行 -Update 建立基线。" -ForegroundColor Yellow
    exit 2
}

$checks = @(
    @{ Key = "coreGcamVersion";  Label = "核心 GCAM 版本" },
    @{ Key = "gcamDataVersion";  Label = "gcamdata 版本" },
    @{ Key = "baseYear";         Label = "基准年" },
    @{ Key = "endYear";          Label = "末期年份" },
    @{ Key = "scenarioComponents"; Label = "情景组件数" },
    @{ Key = "electricityTechCount"; Label = "电力技术数" }
)

$diff = 0
foreach ($c in $checks) {
    $old = $baseline.($c.Key)
    $new = $facts[$c.Key]
    $status = "一致"
    $color = "Green"
    if ($null -eq $new) { $status = "无法确认"; $color = "Yellow"; $diff++ }
    elseif ("$old" -ne "$new") { $status = "不同"; $color = "Red"; $diff++ }
    Write-Host ("{0,-16} 基线={1,-12} 当前={2,-12} {3}" -f $c.Label, "$old", "$new", $status) -ForegroundColor $color
}

# 省份集合比对
$oldProv = @($baseline.provinceCodes)
$newProv = @($facts["provinceCodes"])
if ($oldProv.Count -gt 0 -and $newProv.Count -gt 0) {
    $added   = @($newProv | Where-Object { $oldProv -notcontains $_ })
    $removed = @($oldProv | Where-Object { $newProv -notcontains $_ })
    if ($added.Count -eq 0 -and $removed.Count -eq 0) {
        Write-Host ("{0,-16} {1} 个省份，集合一致" -f "省份代码", $newProv.Count) -ForegroundColor Green
    } else {
        $diff++
        Write-Host ("{0,-16} 新增: {1}   移除: {2}" -f "省份代码", ($added -join ","), ($removed -join ",")) -ForegroundColor Red
    }
}

Write-Host ("-" * 78)
if ($diff -eq 0) {
    Write-Host "知识库与当前工作区版本一致，可直接使用。" -ForegroundColor Green
    exit 0
}

Write-Host ("检测到 {0} 项差异：知识库可能对应另一个模型版本。" -f $diff) -ForegroundColor Red
Write-Host "下一步（按顺序）："
Write-Host "  1) 运行 scripts\refresh-facts.ps1 重新生成 references\auto-facts.md（区域/部门/技术清单随之更新）"
Write-Host "  2) 阅读 references\versioning.md，按新版本核对基准年、区域体系、技术命名"
Write-Host "  3) 如核心 GCAM 大版本变化，重新下载对应版本的官方文档到 references\core-gcam-<版本>\"
Write-Host "  4) 全部核对后执行 detect-version.ps1 -Update 更新基线"
exit 2
