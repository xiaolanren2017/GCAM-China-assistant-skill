#requires -Version 5.0
<#
.SYNOPSIS
    把当前助手打包成一个可迁移的 .skill（zip）文件，便于复制到其他文件夹或其他电脑。

.DESCRIPTION
    输出：<工作区根目录>\gcam-china-assistant.skill
    内容：SKILL.md + references/（含官方手册 PDF）+ scripts/ 全量打包。

    迁移后：
      - 解压到 <新工作区>\.trae\skills\gcam-china-assistant\
      - 或解压到 %USERPROFILE%\.trae-cn\skills\gcam-china-assistant\（全局技能）

.PARAMETER Output
    输出路径。默认工作区根目录下的 gcam-china-assistant.skill。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\.trae\skills\gcam-china-assistant\scripts\export-skill.ps1
#>
param(
    [string]$Output = ""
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
$skillDir  = Split-Path -Parent $scriptDir          # …\gcam-china-assistant
$root      = Resolve-WorkspaceRoot -StartDir $scriptDir

if (-not (Test-Path (Join-Path $skillDir "SKILL.md"))) {
    Write-Host ("未找到 SKILL.md，打包中止: " + $skillDir) -ForegroundColor Red
    exit 1
}

if ([string]::IsNullOrWhiteSpace($Output)) { $Output = Join-Path $root "gcam-china-assistant.skill" }
elseif (-not [IO.Path]::IsPathRooted($Output)) { $Output = Join-Path (Get-Location).Path $Output }

if (Test-Path $Output) { Remove-Item $Output -Force }

# 先复制到临时目录，确保压缩包内保留 gcam-china-assistant\ 顶层文件夹
$tmpRoot = Join-Path ([IO.Path]::GetTempPath()) ("gcamskill_" + [Guid]::NewGuid().ToString("N"))
$tmpSkill = Join-Path $tmpRoot "gcam-china-assistant"
New-Item -ItemType Directory -Path $tmpSkill -Force | Out-Null

try {
    Get-ChildItem $skillDir -Force | Where-Object { $_.Name -ne ".git" -and $_.Extension -ne ".bak" } | ForEach-Object {
        Copy-Item $_.FullName -Destination $tmpSkill -Recurse -Force
    }
    # 排除机器相关的生成物：auto-facts 由目标机器重新生成
    $staleFacts = Join-Path (Join-Path $tmpSkill "references") "auto-facts.md"
    if (Test-Path $staleFacts) { Remove-Item $staleFacts -Force }
    # Compress-Archive 只认 .zip，先压成 zip 再改名为 .skill
    $tmpZip = Join-Path $tmpRoot "skill.zip"
    Compress-Archive -Path $tmpSkill -DestinationPath $tmpZip -CompressionLevel Optimal
    Move-Item $tmpZip $Output -Force
} finally {
    Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

$size = (Get-Item $Output).Length
Write-Host "打包完成" -ForegroundColor Green
Write-Host ("文件: {0}" -f $Output)
Write-Host ("大小: {0:N0} 字节 ({1:N1} MB)" -f $size, ($size / 1MB))
Write-Host ""
Write-Host "迁移方法（详见 references/migration.md）："
Write-Host "  1) 复制该文件到目标电脑，重命名为 .zip 并解压；"
Write-Host "  2) 把解压出的 gcam-china-assistant 文件夹放到："
Write-Host "     <GCAM工作区>\.trae\skills\gcam-china-assistant\"
Write-Host "     或 %USERPROFILE%\.trae-cn\skills\gcam-china-assistant\（全局）"
Write-Host "  3) 打开目标工作区，用 validate-config.ps1 复检路径。"
