#requires -Version 5.0
<#
.SYNOPSIS
    一条命令完成：运行前自检 → 启动 GCAM-China → 保存控制台日志 → 自动诊断结果。

.DESCRIPTION
    等价于手动执行：
      cd exe
      $env:JAVA_HOME=...
      .\gcam.exe -C configuration.xml
    额外提供：预检（缺文件直接拦下，避免白跑 2 小时）、控制台输出落盘、结束后自动跑 diagnose-log.ps1。

    注意：完整运行约 2 小时，脚本会一直占用当前终端。

.PARAMETER Config
    配置文件名（相对 exe/），默认 configuration.xml。

.PARAMETER SkipCheck
    跳过运行前自检（不推荐）。

.PARAMETER DryRun
    只打印将要执行的命令，不真正启动模型（用于确认路径）。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\run-gcam.ps1

.EXAMPLE
    .\run-gcam.ps1 -Config configuration_quicktest.xml -DryRun
#>
param(
    [string]$Config = "configuration.xml",
    [switch]$SkipCheck,
    [switch]$DryRun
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

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Resolve-WorkspaceRoot -StartDir $scriptDir
$exeDir = Join-Path $root "exe"

if (-not [IO.Path]::IsPathRooted($Config)) { $cfgPath = Join-Path $exeDir $Config }
else { $cfgPath = $Config }

if (-not (Test-Path $cfgPath)) {
    Write-Host ("配置文件不存在: " + $cfgPath) -ForegroundColor Red
    exit 1
}

# ---------- Java ----------
$jdk = "D:\jdk-18.0.1.1"
if (Test-Path $jdk) {
    $env:JAVA_HOME = $jdk
    $env:PATH = "$jdk\bin;$jdk\bin\server;$env:PATH"
    Write-Host ("JAVA_HOME = " + $jdk)
} else {
    Write-Host "警告：未找到 D:\jdk-18.0.1.1，将依赖系统已有的 64 位 Java。" -ForegroundColor Yellow
}

# ---------- 预检 ----------
if (-not $SkipCheck) {
    Write-Host ""
    $validator = Join-Path $scriptDir "validate-config.ps1"
    $checkOut = & powershell -NoProfile -ExecutionPolicy Bypass -File $validator -Config $cfgPath 2>&1
    $checkOut | Where-Object { $_ -match "FAIL|结果:" } | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0) {
        Write-Host "预检未通过，已中止（避免白跑）。修复后再运行，或加 -SkipCheck 强制继续。" -ForegroundColor Red
        exit 1
    }
}

# ---------- 输出库提示 ----------
try {
    [xml]$cfg = [xml](Get-Content $cfgPath -Raw)
    $db = ($cfg.Configuration.Files.Value | Where-Object { $_.name -eq "xmldb-location" }).InnerText
    $scenario = ($cfg.Configuration.Strings.Value | Where-Object { $_.name -eq "scenarioName" }).InnerText
    Write-Host ("情景: {0}    输出库: {1}" -f $scenario, $db)
} catch { }

# ---------- 执行 ----------
$leaf = Split-Path -Leaf $cfgPath
$exe = Join-Path $exeDir "gcam.exe"
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$consoleLog = Join-Path $exeDir ("logs\console_" + $stamp + ".txt")

Write-Host ("命令: {0} -C {1}" -f $exe, $leaf)
Write-Host ("控制台日志: " + $consoleLog)

if ($DryRun) {
    Write-Host "DryRun：未启动模型。" -ForegroundColor Cyan
    exit 0
}

Push-Location $exeDir
$sw = [Diagnostics.Stopwatch]::StartNew()
$code = -1
$oldEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"   # 原生程序写到 stderr 的内容不应中断脚本
try {
    & $exe -C $leaf 2>&1 | Tee-Object -FilePath $consoleLog
    $code = $LASTEXITCODE
} finally {
    $sw.Stop()
    $ErrorActionPreference = $oldEap
    Pop-Location
}

Write-Host ""
Write-Host ("退出码: {0}    耗时: {1:N1} 分钟" -f $code, $sw.Elapsed.TotalMinutes)

# ---------- 自动诊断 ----------
$diagnoser = Join-Path $scriptDir "diagnose-log.ps1"
if (Test-Path $diagnoser) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $diagnoser
}

exit $code
