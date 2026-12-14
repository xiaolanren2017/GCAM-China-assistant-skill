#requires -Version 5.0
<#
.SYNOPSIS
    GCAM-China 配置自检：在正式运行前核对 configuration.xml 的路径、开关与配套文件。

.DESCRIPTION
    检查项：
      1. 配置文件可被解析为合法 XML
      2. <Files> 中所有路径（相对 exe/ 解析）是否存在
      3. <ScenarioComponents> 中所有组件文件是否存在（-Deep 时额外校验 XML 合法性）
      4. BatchMode=1 时 BatchFileName 是否存在且结构含 <BatchRunner>
      5. find-path=1 时 policy-target-file 是否存在且 target-type 合法
      6. createCostCurve=1 时成本曲线输出字段是否存在
      7. xmldb-location 的父目录是否存在
      8. debug-region 是否在 socioeconomics_CHINA.xml 中真实存在
      9. restart-period / restart-year 启用时 restart 文件与状态

    退出码：0 = 全部通过（可能有 WARN）；1 = 存在 FAIL。

.PARAMETER Config
    配置文件路径。默认使用工作区 exe/configuration.xml。

.PARAMETER Deep
    逐条解析 ScenarioComponents 的 XML 合法性（较慢，约十几秒）。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\validate-config.ps1

.EXAMPLE
    .\validate-config.ps1 -Config .\exe\configuration_ssp2.xml -Deep
#>
param(
    [string]$Config = "",
    [switch]$Deep
)

$ErrorActionPreference = "Stop"

function Resolve-WorkspaceRoot {
    param([string]$StartDir)
    $dir = [IO.DirectoryInfo]$StartDir
    while ($null -ne $dir) {
        if (Test-Path (Join-Path $dir.FullName "exe")) { return $dir.FullName }
        $dir = $dir.Parent
    }
    return (Get-Location).Path
}

$scriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$root       = Resolve-WorkspaceRoot -StartDir $scriptDir
if ([string]::IsNullOrWhiteSpace($Config)) { $Config = Join-Path $root "exe\configuration.xml" }
elseif (-not [IO.Path]::IsPathRooted($Config)) { $Config = Join-Path (Get-Location).Path $Config }

$configDir = Split-Path -Parent ([IO.Path]::GetFullPath($Config))
# 路径基准：GCAM 以工作目录（通常是 exe/）解析相对路径；配置文件放在别处时仍以 exe/ 为基准
if (Test-Path (Join-Path $configDir "gcam.exe")) { $exeDir = $configDir }
else { $exeDir = Join-Path $root "exe" }

$results = New-Object System.Collections.Generic.List[object]
function Add-Result {
    param([string]$Level, [string]$Item, [string]$Message)
    $results.Add([pscustomobject]@{ Level = $Level; Item = $Item; Message = $Message })
}

Write-Host "GCAM-China 配置自检" -ForegroundColor Cyan
Write-Host ("配置: {0}" -f $Config)
Write-Host ("工作目录(路径基准): {0}" -f $exeDir)
Write-Host ("-" * 70)

# ---------- 1. 解析配置 ----------
if (-not (Test-Path $Config)) {
    Add-Result "FAIL" "配置" "文件不存在: $Config"
    $results | Format-Table -AutoSize -Wrap
    exit 1
}
try {
    [xml]$cfg = [xml](Get-Content $Config -Raw)
} catch {
    Add-Result "FAIL" "配置" "XML 解析失败: $($_.Exception.Message)"
    $results | Format-Table -AutoSize -Wrap
    exit 1
}
Add-Result "PASS" "配置" "XML 解析通过"

function Resolve-CfgPath {
    param([string]$Rel)
    if ([string]::IsNullOrWhiteSpace($Rel)) { return $null }
    if ([IO.Path]::IsPathRooted($Rel)) { return $Rel }
    return [IO.Path]::GetFullPath((Join-Path $exeDir $Rel))
}

# ---------- 2. <Files> ----------
$fileNodes = @($cfg.Configuration.Files.Value)
$fileMap = @{}
foreach ($n in $fileNodes) { $fileMap[$n.name] = $n }

foreach ($n in $fileNodes) {
    $p = Resolve-CfgPath $n.InnerText
    if ($null -eq $p) { continue }
    $outputNames = @("xmldb-location", "restart", "xmlDebugFileName", "climatFileName",
                     "costCurvesOutputFileName", "supplyDemandOutputFileName",
                     "batchCSVOutputFile", "flow-graph", "dependencyGraphName",
                     "landAllocatorGraphName")
    $conditionalNames = @("BatchFileName", "policy-target-file")

    if (-not (Test-Path $p)) {
        if ($outputNames -contains $n.name) {
            # 输出类只要求父目录存在；文件本身在运行后才生成
            $parent = Split-Path -Parent $p
            if (Test-Path $parent) { Add-Result "PASS" ("Files/" + $n.name) ($n.InnerText + "（父目录存在）") }
            else { Add-Result "WARN" ("Files/" + $n.name) ("父目录不存在: " + $parent) }
        } elseif ($conditionalNames -contains $n.name) {
            Add-Result "WARN" ("Files/" + $n.name) ("文件不存在: " + $n.InnerText + "（仅对应开关启用时才致命）")
        } else {
            Add-Result "FAIL" ("Files/" + $n.name) ("引用文件不存在: " + $n.InnerText)
        }
    } else {
        Add-Result "PASS" ("Files/" + $n.name) $n.InnerText
    }
}

# ---------- 3. ScenarioComponents ----------
$comps = @($cfg.Configuration.ScenarioComponents.Value)
$missing = New-Object System.Collections.Generic.List[string]
foreach ($c in $comps) {
    $p = Resolve-CfgPath $c.InnerText
    if (-not (Test-Path $p)) { $missing.Add(("{0} -> {1}" -f $c.name, $c.InnerText)); continue }
    if ($Deep) {
        try {
            $st = New-Object System.Xml.XmlReaderSettings
            $st.MaxCharactersInDocument = [long]::MaxValue
            $st.DtdProcessing = [System.Xml.DtdProcessing]::Ignore
            $rd = [System.Xml.XmlReader]::Create($p, $st)
            while ($rd.Read()) { }
            $rd.Close()
        } catch {
            $raw = Get-Content $p -Raw
            # GCAM 的 XML 解析器比标准解析器宽松：组件里常见未转义的 "&&"（如 cal_broyden_config.xml），
            # 标准 XML 会报 "分析 EntityName 时出错"，但 GCAM 能正常读入，故仅告警。
            if ($raw -match '&(?!amp;|lt;|gt;|quot;|apos;|#\d+;|#x[0-9A-Fa-f]+;)') {
                Add-Result "WARN" ("XML/" + $c.name) ($c.InnerText + " 含未转义 &（GCAM 可解析，严格 XML 校验失败）")
            } else {
                $missing.Add(("{0} -> {1} (XML 非法: {2})" -f $c.name, $c.InnerText, $_.Exception.Message))
            }
        }
    }
}
if ($comps.Count -eq 0) {
    Add-Result "FAIL" "ScenarioComponents" "未配置任何情景组件"
} elseif ($missing.Count -gt 0) {
    Add-Result "FAIL" "ScenarioComponents" ("{0}/{1} 条异常:" -f $missing.Count, $comps.Count)
    foreach ($m in $missing) { Add-Result "FAIL" "  └" $m }
} else {
    Add-Result "PASS" "ScenarioComponents" ("{0} 条组件文件均存在{1}" -f $comps.Count, $(if ($Deep) { "且 XML 合法" } else { "" }))
}

# ---------- 4~6. 开关与配套文件 ----------
function Get-Bool {
    param([string]$Name)
    $node = $cfg.Configuration.Bools.Value | Where-Object { $_.name -eq $Name }
    if ($null -eq $node) { return $null }
    return ($node.InnerText.Trim() -eq "1")
}

$batchMode = Get-Bool "BatchMode"
if ($batchMode -eq $true) {
    $bn = $fileMap["BatchFileName"]
    if ($null -eq $bn) {
        Add-Result "FAIL" "BatchMode" "BatchMode=1 但未配置 BatchFileName"
    } else {
        $bp = Resolve-CfgPath $bn.InnerText
        if (-not (Test-Path $bp)) {
            Add-Result "FAIL" "BatchMode" ("BatchMode=1 但批量文件不存在: " + $bn.InnerText)
        } else {
            try {
                [xml]$bx = [xml](Get-Content $bp -Raw)
                if ($null -eq $bx.BatchRunner) { Add-Result "WARN" "BatchMode" "批量文件根节点不是 <BatchRunner>" }
                else { Add-Result "PASS" "BatchMode" ("批量文件可用: " + $bn.InnerText) }
            } catch {
                Add-Result "FAIL" "BatchMode" ("批量文件 XML 非法: " + $_.Exception.Message)
            }
        }
    }
} else {
    if ($batchMode -eq $null) { Add-Result "WARN" "BatchMode" "配置中未出现该开关（默认按 0 处理）" }
    else { Add-Result "PASS" "BatchMode" "=0，忽略 BatchFileName" }
}

$findPath = Get-Bool "find-path"
$validTargetTypes = @("concentration", "forcing", "stabilization", "kyoto-forcing", "rcp-forcing",
                      "temperature", "cumulative-emissions")
if ($findPath -eq $true) {
    $tn = $fileMap["policy-target-file"]
    if ($null -eq $tn) {
        Add-Result "FAIL" "find-path" "find-path=1 但未配置 policy-target-file"
    } else {
        $tp = Resolve-CfgPath $tn.InnerText
        if (-not (Test-Path $tp)) {
            Add-Result "FAIL" "find-path" ("policy-target-file 不存在: " + $tn.InnerText)
        } else {
            try {
                [xml]$tx = [xml](Get-Content $tp -Raw)
                $tt = $tx."policy-target-runner"."target-type"
                if ($validTargetTypes -contains $tt) { Add-Result "PASS" "find-path" ("target-type=" + $tt) }
                else { Add-Result "FAIL" "find-path" ("target-type 非法或缺失: '" + $tt + "'，可选: " + ($validTargetTypes -join " / ")) }
            } catch {
                Add-Result "FAIL" "find-path" ("policy-target-file XML 非法: " + $_.Exception.Message)
            }
        }
    }
} elseif ($findPath -eq $false) {
    $tn = $fileMap["policy-target-file"]
    if ($null -ne $tn -and -not (Test-Path (Resolve-CfgPath $tn.InnerText))) {
        Add-Result "WARN" "find-path" "find-path=0，但 policy-target-file 指向的文件不存在（当前不影响运行）"
    } else {
        Add-Result "PASS" "find-path" "=0，忽略 policy-target-file"
    }
}

$cc = Get-Bool "createCostCurve"
if ($cc -eq $true) {
    if ($null -eq $fileMap["costCurvesOutputFileName"]) {
        Add-Result "FAIL" "createCostCurve" "createCostCurve=1 但未配置 costCurvesOutputFileName"
    } else {
        Add-Result "PASS" "createCostCurve" "已配置输出文件；注意模型会被多次重跑，耗时成倍增加"
    }
} elseif ($cc -eq $false) {
    Add-Result "PASS" "createCostCurve" "=0"
}

# ---------- 7. xmldb-location 父目录 ----------
$dbn = $fileMap["xmldb-location"]
if ($null -eq $dbn) {
    Add-Result "FAIL" "xmldb-location" "未配置输出数据库路径"
} else {
    $dbp = Resolve-CfgPath $dbn.InnerText
    $dbParent = Split-Path -Parent $dbp
    if (Test-Path $dbParent) {
        Add-Result "PASS" "xmldb-location" ("父目录存在: " + $dbParent)
    } else {
        Add-Result "FAIL" "xmldb-location" ("父目录不存在，写库阶段才会失败: " + $dbParent)
    }
}

# ---------- 8. debug-region ----------
$dr = ($cfg.Configuration.Strings.Value | Where-Object { $_.name -eq "debug-region" })
if ($null -eq $dr) {
    Add-Result "WARN" "debug-region" "未配置 debug-region"
} else {
    $region = $dr.InnerText.Trim()
    $soc = Join-Path $exeDir "..\input\gcamdata\xml\socioeconomics_CHINA.xml"
    if (Test-Path $soc) {
        $hit = Select-String -Path $soc -Pattern ('<region name="' + [regex]::Escape($region) + '"') -Quiet
        if ($hit) { Add-Result "PASS" "debug-region" $region }
        else { Add-Result "WARN" "debug-region" ("'" + $region + "' 未在 socioeconomics_CHINA.xml 中找到，调试输出可能为空") }
    } else {
        Add-Result "WARN" "debug-region" "找不到 socioeconomics_CHINA.xml，跳过区域校验"
    }
}

# ---------- 9. restart ----------
function Get-Int {
    param([string]$Name)
    $node = $cfg.Configuration.Ints.Value | Where-Object { $_.name -eq $Name }
    if ($null -eq $node) { return $null }
    $v = 0
    if ([int]::TryParse($node.InnerText.Trim(), [ref]$v)) { return $v }
    return $null
}
$rp = Get-Int "restart-period"
$ry = Get-Int "restart-year"
$restartNode = $fileMap["restart"]
if (($null -ne $rp -and $rp -gt 0) -or ($null -ne $ry -and $ry -gt 0)) {
    if ($null -eq $restartNode) {
        Add-Result "FAIL" "restart" "已启用续跑但未配置 restart 路径"
    } else {
        $rbase = Resolve-CfgPath $restartNode.InnerText
        $rdir = Split-Path -Parent $rbase
        $found = @()
        if (Test-Path $rdir) { $found = @(Get-ChildItem $rdir -Filter ((Split-Path -Leaf $rbase) + "*") -ErrorAction SilentlyContinue) }
        if ($found.Count -gt 0) {
            Add-Result "PASS" "restart" ("找到 {0} 个续跑文件，最大: {1}" -f $found.Count, ($found | Sort-Object LastWriteTime | Select-Object -Last 1).Name)
        } else {
            Add-Result "FAIL" "restart" ("已启用续跑但目录内无续跑文件: " + $rdir)
        }
    }
} else {
    Add-Result "PASS" "restart" "未启用续跑"
}

# ---------- 汇总 ----------
Write-Host ""
$results | Format-Table -AutoSize -Property Level, Item, Message | Out-String -Width 160 | Write-Host

$fail = @($results | Where-Object { $_.Level -eq "FAIL" })
$warn = @($results | Where-Object { $_.Level -eq "WARN" })
Write-Host ("结果: PASS={0}  WARN={1}  FAIL={2}" -f @($results | Where-Object { $_.Level -eq "PASS" }).Count, $warn.Count, $fail.Count)

if ($fail.Count -gt 0) {
    Write-Host "存在阻断性问题，先修复再运行模型。" -ForegroundColor Red
    exit 1
}
Write-Host "自检通过，可以运行: cd exe; .\run-gcam.bat" -ForegroundColor Green
exit 0
