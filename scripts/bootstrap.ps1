[CmdletBinding()]
param(
    [switch]$DeployRules,
    [switch]$DeployLedger,
    [switch]$InstallTools,
    [string[]]$TargetPaths = @(
        "$HOME\.gemini\AGENTS.md",
        "$HOME\.codex\AGENTS.md",
        "$HOME\.dsh\AGENTS.md"
    ),
    [string]$LedgerDir = "$HOME\Projects\Agent会话台账",
    [ValidateSet('skip', 'backup-overwrite', 'append')]
    [string]$ConflictMode = 'skip',
    [switch]$IncludeOptionalTools,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$rulesSource = Join-Path $repoRoot 'AGENTS.md'
$ledgerSource = Join-Path $repoRoot 'scripts\log-turn.ps1'
$toolsManifest = Join-Path $repoRoot 'manifests\tools.json'

if (-not $DeployRules -and -not $DeployLedger -and -not $InstallTools) {
    Write-Output '未指定任何执行动作。可选参数：-DeployRules、-DeployLedger、-InstallTools、-DryRun。'
    Write-Output "示例：powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -DeployRules -DeployLedger -InstallTools -DryRun"
    exit 0
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$utf8Bom = New-Object System.Text.UTF8Encoding($true)

if ($DeployRules) {
    if (-not (Test-Path -LiteralPath $rulesSource)) {
        Write-Error "缺失规则源文件：$rulesSource"
        exit 1
    }
    $ruleText = [System.IO.File]::ReadAllText($rulesSource, $utf8NoBom)
    if ($LedgerDir -ne "$HOME\Projects\Agent会话台账") {
        $ruleText = $ruleText.Replace('$HOME\Projects\Agent会话台账', $LedgerDir)
    }
    $ruleBytes = $utf8NoBom.GetBytes($ruleText)
    if ($ruleBytes.Length -gt 24000) {
        Write-Error "规则文件超过 24,000 字节上限（当前 $($ruleBytes.Length) 字节）。"
        exit 1
    }

    foreach ($target in $TargetPaths) {
        $exists = Test-Path -LiteralPath $target
        if ($exists -and $ConflictMode -eq 'skip') {
            Write-Output "[跳过] 目标规则已存在（ConflictMode=skip）：$target"
            continue
        }
        if ($DryRun) {
            $action = if ($exists) { "按 $ConflictMode 更新" } else { '新建' }
            Write-Output "[DryRun] $action 全局规则（$($ruleBytes.Length) 字节）：$target"
            continue
        }
        $parent = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        if ($exists -and $ConflictMode -eq 'backup-overwrite') {
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $bak = "$target.$stamp.bak"
            Copy-Item -LiteralPath $target -Destination $bak -Force
            Write-Output "[备份] 已备份原文件至：$bak"
        }
        if ($exists -and $ConflictMode -eq 'append') {
            [System.IO.File]::AppendAllText($target, "`n---`n`n$ruleText", $utf8NoBom)
            Write-Output "[追加] 已追加规则至：$target"
        } else {
            [System.IO.File]::WriteAllText($target, $ruleText, $utf8NoBom)
            Write-Output "[写入] 已部署全局规则（$($ruleBytes.Length) 字节）：$target"
        }
    }
}

if ($DeployLedger) {
    $scriptsDir = Join-Path $LedgerDir 'scripts'
    $recordsDir = Join-Path $LedgerDir '会话记录'
    $destScript = Join-Path $scriptsDir 'log-turn.ps1'

    if ($DryRun) {
        Write-Output "[DryRun] 创建台账目录与脚本（UTF-8 with BOM）：$destScript"
    } else {
        New-Item -ItemType Directory -Path $scriptsDir -Force | Out-Null
        New-Item -ItemType Directory -Path $recordsDir -Force | Out-Null
        $scriptText = [System.IO.File]::ReadAllText($ledgerSource, $utf8NoBom)
        [System.IO.File]::WriteAllText($destScript, $scriptText, $utf8Bom)
        Write-Output "[写入] 已部署台账脚本：$destScript"
    }
}

if ($InstallTools) {
    $manifest = Get-Content -LiteralPath $toolsManifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
    foreach ($tool in $manifest.tools) {
        $isOptional = [bool]($tool.PSObject.Properties['optional'] -and $tool.optional)
        if ($isOptional -and -not $IncludeOptionalTools) {
            Write-Output "[跳过] 可选工具（需传 -IncludeOptionalTools）：$($tool.name)"
            continue
        }
        if (Get-Command $tool.check -ErrorAction SilentlyContinue) {
            Write-Output "[已装] $($tool.name)"
            continue
        }
        if ($tool.PSObject.Properties['manual'] -and $tool.manual) {
            Write-Output "[手动] $($tool.name)：$($tool.manual)"
            continue
        }
        if (-not $hasWinget -or -not $tool.PSObject.Properties['winget']) {
            Write-Output "[跳过] 无法通过 winget 自动安装：$($tool.name)"
            continue
        }
        if ($DryRun) {
            Write-Output "[DryRun] 将执行：winget install --id $($tool.winget) -e --accept-source-agreements --accept-package-agreements"
        } else {
            Write-Output "[安装] 正在安装 $($tool.name)（$($tool.winget)）..."
            & winget install --id $tool.winget -e --accept-source-agreements --accept-package-agreements
        }
    }
}
