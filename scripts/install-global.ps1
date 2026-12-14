#requires -Version 5.0
<#
.SYNOPSIS
    把本助手安装（或更新）为全局技能：%USERPROFILE%\.trae-cn\skills\gcam-china-assistant

.DESCRIPTION
    全局技能对所有工作区可见，适合"模型包放在不同磁盘/文件夹"的情况。
    全局副本是快照：修改工作区内的助手后，需要重新运行本脚本同步。

    注意：全局模式下脚本无法靠"向上查找 exe"定位工作区，
    因此运行 validate/run/detect 等脚本前，请先 cd 到 GCAM 工作区根目录，或用 -Workspace 指定。

.PARAMETER Target
    目标目录。默认 %USERPROFILE%\.trae-cn\skills\gcam-china-assistant。

.PARAMETER Force
    已存在时覆盖（会先备份为 gcam-china-assistant.bak_时间戳）。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\install-global.ps1 -Force
#>
param(
    [string]$Target = "",
    [switch]$Force
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillDir  = Split-Path -Parent $scriptDir

if ([string]::IsNullOrWhiteSpace($Target)) {
    $Target = Join-Path $env:USERPROFILE ".trae-cn\skills\gcam-china-assistant"
}

if (-not (Test-Path (Join-Path $skillDir "SKILL.md"))) {
    Write-Host ("未找到 SKILL.md，安装中止: " + $skillDir) -ForegroundColor Red
    exit 1
}

Write-Host ("源目录: " + $skillDir)
Write-Host ("目标:   " + $Target)

if (Test-Path $Target) {
    if (-not $Force) {
        Write-Host "目标已存在。加 -Force 覆盖（会自动备份旧版本）。" -ForegroundColor Yellow
        exit 2
    }
    $backup = $Target + ".bak_" + (Get-Date -Format "yyyyMMdd_HHmmss")
    Move-Item $Target $backup
    Write-Host ("已备份旧版本: " + $backup) -ForegroundColor Yellow
}

$parent = Split-Path -Parent $Target
if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

Copy-Item $skillDir -Destination $Target -Recurse -Force

# 清理机器相关生成物，避免把当前机器的实测结果带到全局
$staleFacts = Join-Path (Join-Path $Target "references") "auto-facts.md"
if (Test-Path $staleFacts) { Remove-Item $staleFacts -Force }
Get-ChildItem (Join-Path $Target "references") -Filter "*.bak" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue

$ok = Test-Path (Join-Path $Target "SKILL.md")
$count = @(Get-ChildItem $Target -Recurse -File).Count
Write-Host ""
if ($ok) {
    Write-Host ("安装完成：{0} 个文件" -f $count) -ForegroundColor Green
    Write-Host "说明："
    Write-Host "  1) 重启 Trae 或重新打开工作区后，技能列表中会出现 gcam-china-assistant（全局）；"
    Write-Host "  2) 运行脚本前先 cd 到 GCAM 工作区根目录，或使用 -Workspace 参数；"
    Write-Host "  3) 修改了工作区内的助手后，重新执行本脚本同步到全局。"
} else {
    Write-Host "安装失败：目标目录中缺少 SKILL.md" -ForegroundColor Red
    exit 1
}
