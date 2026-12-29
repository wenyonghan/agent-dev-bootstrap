[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = New-Object System.Collections.Generic.List[string]
$utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)

function Add-Check {
    param([bool]$Ok, [string]$Label, [string]$Detail = '')
    if ($Ok) {
        $msg = "[通过] $Label"
        if ($Detail) { $msg += "（$Detail）" }
        Write-Output $msg
    } else {
        $msg = "[失败] $Label"
        if ($Detail) { $msg += "：$Detail" }
        Write-Output $msg
        $failures.Add("$Label $Detail".Trim())
    }
}

# 1. 确认已删除的旧模板不存在
foreach ($old in @('manifests\mcp.template.json', 'manifests\antigravity-plugins.json')) {
    $p = Join-Path $repoRoot $old
    Add-Check (-not (Test-Path -LiteralPath $p)) "旧模板已移除：$old"
}

# 2. JSON 语法与 tools.json 结构校验
$jsonFiles = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'manifests') -Filter '*.json')
Add-Check ($jsonFiles.Count -gt 0) '找到 manifests JSON 文件' "$($jsonFiles.Count) 个"
foreach ($jf in $jsonFiles) {
    try {
        $raw = [System.IO.File]::ReadAllText($jf.FullName, $utf8Strict)
        $parsed = $raw | ConvertFrom-Json
        Add-Check $true "JSON 语法有效：$($jf.Name)"
        if ($jf.Name -eq 'tools.json') {
            $gCount = @($parsed.groups).Count
            $tCount = @($parsed.tools).Count
            $groupIds = @($parsed.groups | ForEach-Object { $_.id })
            $badRefs = @($parsed.tools | Where-Object { $groupIds -notcontains $_.group })
            Add-Check ($gCount -ge 4 -and $tCount -ge 15 -and $badRefs.Count -eq 0) 'tools.json 分组与引用完整' "groups=$gCount, tools=$tCount"
        }
    } catch {
        Add-Check $false "JSON 语法有效：$($jf.Name)" $_.Exception.Message
    }
}

# 3. .ps1 编码（UTF-8 with BOM）、LF 换行与语法树检查
$psFiles = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'scripts') -Filter '*.ps1')
foreach ($pf in $psFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($pf.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)
    $hasCrlf = $text.Contains("`r`n")
    Add-Check $hasBom "PS1 UTF-8 BOM：$($pf.Name)"
    Add-Check (-not $hasCrlf) "PS1 LF 换行：$($pf.Name)"

    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($pf.FullName, [ref]$tokens, [ref]$parseErrors)
    $errCount = @($parseErrors).Count
    $errMsg = if ($errCount -gt 0) { $parseErrors[0].Message } else { '' }
    Add-Check ($errCount -eq 0) "PS1 语法解析：$($pf.Name)" $errMsg
}

# 4. 非 PS1 文本文件 UTF-8 无 BOM + LF 换行检查
$plainFiles = New-Object System.Collections.Generic.List[System.IO.FileInfo]
foreach ($md in (Get-ChildItem -LiteralPath $repoRoot -Filter '*.md')) { $plainFiles.Add($md) }
foreach ($jf in $jsonFiles) { $plainFiles.Add($jf) }
foreach ($sf in (Get-ChildItem -LiteralPath (Join-Path $repoRoot 'scripts') -Filter '*.sh')) { $plainFiles.Add($sf) }

foreach ($f in $plainFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)
    $hasCrlf = $text.Contains("`r`n")
    Add-Check (-not $hasBom) "UTF-8 无 BOM：$($f.Name)"
    Add-Check (-not $hasCrlf) "LF 换行：$($f.Name)"
}

# 5. 无直角引号检查（通过 Unicode 码点构造正则，避免脚本自身误报）
$cornerPattern = '[' + [char]0x300C + [char]0x300D + [char]0x300E + [char]0x300F + ']'
$allTextFiles = New-Object System.Collections.Generic.List[System.IO.FileInfo]
foreach ($f in $plainFiles) { $allTextFiles.Add($f) }
foreach ($f in $psFiles) { $allTextFiles.Add($f) }
foreach ($f in $allTextFiles) {
    $text = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
    Add-Check ($text -notmatch $cornerPattern) "无直角引号：$($f.Name)"
}

# 6. AGENTS.md 字节预算检查
$agentsPath = Join-Path $repoRoot 'AGENTS.md'
$agentsBytes = (Get-Item -LiteralPath $agentsPath).Length
Add-Check ($agentsBytes -le 24000) 'AGENTS.md 体积 <= 24,000 字节' "$agentsBytes 字节"

# 7. bootstrap.ps1 安全与 DryRun 检查
$bootstrapPs = Join-Path $repoRoot 'scripts\bootstrap.ps1'
function Invoke-ChildPs {
    param([string]$Script, [string[]]$ScriptArgs)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $Script @ScriptArgs *> $null
        return $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
}

$rc = Invoke-ChildPs -Script $bootstrapPs -ScriptArgs @()
Add-Check ($rc -eq 0) 'bootstrap.ps1 无参数安全退出' "exit=$rc"

$rc = Invoke-ChildPs -Script $bootstrapPs -ScriptArgs @('-DeployRules', '-DryRun')
Add-Check ($rc -ne 0) 'bootstrap.ps1 未传 -AgentId 拒绝写入' "exit=$rc"

$rc = Invoke-ChildPs -Script $bootstrapPs -ScriptArgs @('-AgentId', 'agy', '-DeployRules', '-DryRun')
Add-Check ($rc -eq 0) 'bootstrap.ps1 规则 DryRun 放行' "exit=$rc"

$rc = Invoke-ChildPs -Script $bootstrapPs -ScriptArgs @('-ToolGroups', 'cli,shell', '-ConfigureGitBaseline', '-ConfigurePwshProfile', '-CheckEnvironment', '-DryRun')
Add-Check ($rc -eq 0) 'bootstrap.ps1 多开关 DryRun 放行' "exit=$rc"

$rc = Invoke-ChildPs -Script $bootstrapPs -ScriptArgs @('-ToolNames', 'rg,pwsh', '-DryRun')
Add-Check ($rc -eq 0) 'bootstrap.ps1 单项 -ToolNames DryRun 放行' "exit=$rc"

# 8. log-turn.ps1 DryRun 正反例检查
$logPs = Join-Path $repoRoot 'scripts\log-turn.ps1'
$validContent = "做了什么：验证脚本`n结论/决定：全部正常`n关于用户的新事实：公开昵称测试达人`n产出物：无`n踩到的坑：无"
$cases = @(
    @{ Name = '台账正例（含公开昵称）放行'; ExpectZero = $true; Body = $validContent },
    @{ Name = '台账缺段拦截'; ExpectZero = $false; Body = "做了什么：测试`n结论/决定：无`n产出物：无`n踩到的坑：无" },
    @{ Name = '台账超 5 行拦截'; ExpectZero = $false; Body = "$validContent`n多余一行：超限" },
    @{ Name = '台账邮箱拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', 'user@example.com') },
    @{ Name = '台账手机号拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', '13800138000') },
    @{ Name = '台账登录账号拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', '登录账号：demo_user') },
    @{ Name = '台账密码拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', 'password=my_secret_value') },
    @{ Name = '台账 API 密钥拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', 'sk-1234567890abcdef12345678') },
    @{ Name = '台账私钥块拦截'; ExpectZero = $false; Body = $validContent.Replace('测试达人', '-----BEGIN RSA PRIVATE KEY-----') }
)

foreach ($c in $cases) {
    $rc = Invoke-ChildPs -Script $logPs -ScriptArgs @('-Agent', 'agy', '-Content', $c.Body, '-DryRun')
    $ok = if ($c.ExpectZero) { $rc -eq 0 } else { $rc -ne 0 }
    Add-Check $ok $c.Name "exit=$rc"
}

Write-Output ''
if ($failures.Count -gt 0) {
    Write-Output "自检未通过，共 $($failures.Count) 项失败。"
    exit 1
}
Write-Output '自检全部通过。'
exit 0
