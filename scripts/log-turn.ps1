[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Agent,

    [Parameter(Mandatory = $true, Position = 1)]
    [ValidateNotNullOrEmpty()]
    [string]$Content,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$normalized = ($Content -replace "\r\n", "`n") -replace "\r", "`n"
$lines = @($normalized -split "`n" | Where-Object { $_.Trim().Length -gt 0 })

if ($lines.Count -gt 5) {
    Write-Error "拦截：会话记录超过 5 行（当前 $($lines.Count) 行）。请精简至 5 行以内。"
    exit 1
}

$requiredSections = @(
    '做了什么',
    '结论/决定',
    '关于用户的新事实',
    '产出物',
    '踩到的坑'
)

$missing = New-Object System.Collections.Generic.List[string]
foreach ($section in $requiredSections) {
    $escaped = [regex]::Escape($section)
    if ($normalized -notmatch "(?m)^\s*$escaped\s*[:：]") {
        $missing.Add($section)
    }
}

if ($missing.Count -gt 0) {
    Write-Error ("拦截：缺少必填段落：" + ($missing -join '、') + "。没有内容请填 '无'。")
    exit 1
}

$blockedRules = @(
    @{ Name = '电子邮箱'; Pattern = '(?i)[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' },
    @{ Name = '手机号'; Pattern = '(?<!\d)1[3-9]\d{9}(?!\d)' },
    @{ Name = '登录账号/凭据标签'; Pattern = '(?i)(登录账号|登陆账号|用户名|账户名|登录邮箱|密码|口令|密钥|私钥|password|passwd|pwd|api[_-]?key|access[_-]?key|secret[_-]?key|client[_-]?secret|access[_-]?token|refresh[_-]?token|id[_-]?token|auth[_-]?token|token)\s*[:=：]\s*\S+' },
    @{ Name = 'Bearer 令牌'; Pattern = '(?i)(?<![A-Za-z0-9_])bearer\s+[A-Za-z0-9._\-+/=]{8,}' },
    @{ Name = '私钥块'; Pattern = '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' },
    @{ Name = 'API 密钥格式'; Pattern = '(?<![A-Za-z0-9_])(sk-[A-Za-z0-9_\-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_\-]{20,}|AKIA[0-9A-Z]{16})(?![A-Za-z0-9_])' },
    @{ Name = 'JWT 令牌'; Pattern = '(?<![A-Za-z0-9_])eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{5,}(?![A-Za-z0-9_])' }
)

foreach ($rule in $blockedRules) {
    if ($normalized -match $rule.Pattern) {
        Write-Error "拦截：检测到疑似敏感信息（$($rule.Name)）。严禁写入登录账号、手机号、邮箱、密码、token 和密钥。"
        exit 1
    }
}

$ledgerRoot = Split-Path -Parent $PSScriptRoot
$recordsDir = Join-Path $ledgerRoot '会话记录'
$now = Get-Date
$dateStamp = $now.ToString('yyyy-MM-dd')
$timeStamp = $now.ToString('HH:mm:ss')
$recordFile = Join-Path $recordsDir "$dateStamp.md"

$entry = "## $timeStamp | $Agent`n`n" + ($lines -join "`n") + "`n`n"

if ($DryRun) {
    Write-Output "校验通过（DryRun，未写入）：$recordFile"
    Write-Output $entry.TrimEnd()
    exit 0
}

if (-not (Test-Path -LiteralPath $recordsDir)) {
    New-Item -ItemType Directory -Path $recordsDir -Force | Out-Null
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
if (-not (Test-Path -LiteralPath $recordFile)) {
    $header = "# $dateStamp 会话记录`n`n"
    [System.IO.File]::WriteAllText($recordFile, $header, $utf8NoBom)
}

[System.IO.File]::AppendAllText($recordFile, $entry, $utf8NoBom)
Write-Output "已写入会话台账：$recordFile"
