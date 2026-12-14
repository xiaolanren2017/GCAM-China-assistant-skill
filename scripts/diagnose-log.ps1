#requires -Version 5.0
<#
.SYNOPSIS
    读取 GCAM-China 运行日志，给出"成功/失败 + 失败期 + 报错签名 + 最差市场 + 下一步"的结论。

.DESCRIPTION
    只读脚本，不改任何文件。默认读取：
      exe/logs/main_log.txt
      exe/logs/worst_market_log.txt
    退出码：0=成功；2=失败；3=未完成/日志缺失。

.PARAMETER Log
    main_log.txt 路径。默认按脚本位置向上定位工作区后取 exe/logs/main_log.txt。

.PARAMETER WorstMarket
    worst_market_log.txt 路径。留空则自动推断。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\diagnose-log.ps1
#>
param(
    [string]$Log = "",
    [string]$WorstMarket = ""
)

function Resolve-WorkspaceRoot {
    param([string]$StartDir)
    $dir = [IO.DirectoryInfo]$StartDir
    while ($null -ne $dir) {
        if (Test-Path (Join-Path $dir.FullName "exe")) { return $dir.FullName }
        $dir = $dir.Parent
    }
    return (Get-Location).Path
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Resolve-WorkspaceRoot -StartDir $scriptDir

if ([string]::IsNullOrWhiteSpace($Log)) { $Log = Join-Path $root "exe\logs\main_log.txt" }
elseif (-not [IO.Path]::IsPathRooted($Log)) { $Log = Join-Path (Get-Location).Path $Log }

if ([string]::IsNullOrWhiteSpace($WorstMarket)) {
    $WorstMarket = Join-Path (Split-Path -Parent $Log) "worst_market_log.txt"
} elseif (-not [IO.Path]::IsPathRooted($WorstMarket)) {
    $WorstMarket = Join-Path (Get-Location).Path $WorstMarket
}

Write-Host "GCAM-China 日志诊断" -ForegroundColor Cyan
Write-Host ("主日志: {0}" -f $Log)

if (-not (Test-Path $Log)) {
    Write-Host "未找到主日志。模型可能还没运行过，或日志路径不对。" -ForegroundColor Yellow
    Write-Host "下一步：cd exe; .\run-gcam.bat，结束后再跑本脚本。"
    exit 3
}

$tailCount = 6000
$lines = @(Get-Content $Log -Tail $tailCount -ErrorAction SilentlyContinue)
$text = $lines -join "`n"
$size = (Get-Item $Log).Length
$mtime = (Get-Item $Log).LastWriteTime

Write-Host ("日志大小: {0:N0} 字节   最后修改: {1}" -f $size, $mtime)
Write-Host ("-" * 70)

# ---------- 结论 ----------
$success = ($text -match "Model exiting successfully") -or ($text -match "All model periods solved correctly")
$failedSolve = $text -match "Model did not solve within set iteration"
$batchAllOk = $text -match "All model runs completed successfully"

$verdict = "未完成"
$exitCode = 3
if ($success -or $batchAllOk) { $verdict = "成功"; $exitCode = 0 }
elseif ($failedSolve) { $verdict = "失败（求解未收敛）"; $exitCode = 2 }

$color = "Yellow"
if ($verdict -eq "成功") { $color = "Green" }
elseif ($verdict -like "失败*") { $color = "Red" }
Write-Host ("结论: " + $verdict) -ForegroundColor $color

# ---------- 最后阶段 ----------
$phaseMarkers = @(
    "Parsing input files",
    "Reading Batch File",
    "Model run beginning",
    "Starting output to XML Database",
    "Model run completed"
)
$lastPhase = $null
foreach ($m in $phaseMarkers) {
    if ($text -match [regex]::Escape($m)) { $lastPhase = $m }
}
Write-Host ("最后阶段: " + $(if ($null -eq $lastPhase) { "（未识别）" } else { $lastPhase }))

# ---------- 失败期 ----------
$periods = @()
foreach ($l in $lines) {
    if ($l -match "Model did not solve within set iteration\s*period\s*(\d+)") { $periods += [int]$Matches[1] }
    elseif ($l -match "Iterations period\s*(\d+)") { $lastPeriod = [int]$Matches[1] }
}
if ($periods.Count -gt 0) {
    $uniq = ($periods | Sort-Object -Unique)
    Write-Host ("失败期(period 序号): " + ($uniq -join ", ") + "    最后尝试到 period: " + $lastPeriod) -ForegroundColor Red
} elseif ($null -ne $lastPeriod) {
    Write-Host ("最后求解 period: " + $lastPeriod + "（无失败记录）")
}

# ---------- 报错签名 ----------
$signatures = @(
    @{ Pattern = "Severe Error: File .*could not be opened"; Advice = "路径错误：核对报错中提到的文件，相对路径以 exe/ 为基准。跑 scripts/validate-config.ps1 可一次列出所有缺失文件。" },
    @{ Pattern = "Could not find global technology for sector:\s*(.+)$"; Advice = "技术名不匹配：用 regions-and-naming.md 第 6–7 节的命令按原字符串检索（大小写、空格、斜杠都敏感）。" },
    @{ Pattern = "Could not open restart file"; Advice = "续跑文件与当前状态维度不一致：清空 exe/restart/ 或把 restart-year/restart-period 改回 -1。" },
    @{ Pattern = "No scenario sets to run!"; Advice = "批量文件里没有可运行情景：检查 <BatchRunner>/<ComponentSet>/<FileSet> 结构。" },
    @{ Pattern = "Scenario setup failed\. Skipping run\."; Advice = "某个批量情景的组件加载失败：看该情景名上方紧邻的报错行。" },
    @{ Pattern = "Could not find an unbreakable item to break the cycle"; Advice = "价格循环依赖：通常由新加的约束/链接市场引起，先撤销最近一次政策改动。" },
    @{ Pattern = "out of memory|OutOfMemory|bad_alloc"; Advice = "内存不足：关闭其他程序；本模型需 8 GB 以上。" }
)
$hit = $false
foreach ($s in $signatures) {
    $m = [regex]::Match($text, $s.Pattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($m.Success) {
        $hit = $true
        $detail = ""
        if ($m.Groups.Count -gt 1 -and $m.Groups[1].Value.Trim().Length -gt 0) { $detail = " -> " + $m.Groups[1].Value.Trim() }
        Write-Host ("命中: " + $s.Pattern + $detail) -ForegroundColor Yellow
        Write-Host ("建议: " + $s.Advice)
    }
}
if (-not $hit) { Write-Host "未命中已知报错签名。" }

# ---------- 最差市场 ----------
if (Test-Path $WorstMarket) {
    $wl = @(Get-Content $WorstMarket -Tail 200 -ErrorAction SilentlyContinue)
    $lastMarketLine = $null
    foreach ($l in $wl) {
        if ($l -match "^\#*\s*Broyden.*linearPrice") { $lastMarketLine = $l }
    }
    if ($null -ne $lastMarketLine) {
        $fields = @($lastMarketLine -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
        $market = $null
        if ($fields.Count -ge 2) { $market = $fields[$fields.Count - 1] }
        if ($exitCode -eq 0) {
            Write-Host ("最后一次迭代的最差市场(仅供参考，不影响成功结论): " + $market) -ForegroundColor DarkGray
        } else {
            Write-Host ("最差市场(末行推断): " + $market) -ForegroundColor Yellow
            Write-Host "若该市场反复出现，把它写进 input/extra/supply_demand_curves.xml，并打开 supplyDemandOutputFileName 的 write-output，重跑后看 SDCurves.csv。"
        }
    }
} else {
    Write-Host "未找到 worst_market_log.txt，跳过最差市场分析。" -ForegroundColor Yellow
}

# ---------- 下一步 ----------
Write-Host ("-" * 70)
if ($exitCode -eq 0) {
    Write-Host "下一步：打开 ModelInterface 查看结果（ModelInterface\run-model-interface.bat），中国总量记得 31 省 + 6 电网 + China 求和。"
} elseif ($exitCode -eq 2) {
    Write-Host "下一步（按顺序）："
    Write-Host "  1) 确认是第几个 period 开始失败，回看该期是否首次引入政策/参数改动；"
    Write-Host "  2) 核对最差市场；"
    Write-Host "  3) 用 stop-year 截断到失败期之前，验证前半程可解；"
    Write-Host "  4) 以上都排除后，才考虑调 input/solution/cal_broyden_config.xml（一次一个参数）。"
} else {
    Write-Host "下一步：日志没有成功/失败结论，说明运行被中断（手工关闭、崩溃或仍在运行）。先看控制台最后输出与 main_log.txt 末尾 30 行。"
}

exit $exitCode
