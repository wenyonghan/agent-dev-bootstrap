[CmdletBinding()]
param(
    [switch]$DeployRules,
    [switch]$DeployLedger,
    [switch]$InstallTools,
    [string[]]$ToolGroups = @(),
    [string[]]$ToolNames = @(),
    [switch]$IncludeOptionalTools,
    [switch]$ConfigureGitBaseline,
    [switch]$ConfigurePwshProfile,
    [switch]$EnableStarship,
    [switch]$ConfigureVsCodeTerminal,
    [switch]$ConfigureWindowsTerminal,
    [switch]$CheckEnvironment,
    [string[]]$AgentId = @(),
    [string[]]$TargetPaths = @(),
    [string]$LedgerDir = "$HOME\Projects\Agent会话台账",
    [ValidateSet('skip', 'backup-overwrite', 'append')]
    [string]$ConflictMode = 'skip',
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$rulesSource = Join-Path $repoRoot 'AGENTS.md'
$ledgerSource = Join-Path $repoRoot 'scripts\log-turn.ps1'
$toolsManifest = Join-Path $repoRoot 'manifests\tools.json'

$hasAction = (
    $DeployRules -or
    $DeployLedger -or
    $InstallTools -or
    ($ToolGroups.Count -gt 0) -or
    ($ToolNames.Count -gt 0) -or
    $ConfigureGitBaseline -or
    $ConfigurePwshProfile -or
    $ConfigureVsCodeTerminal -or
    $ConfigureWindowsTerminal -or
    $CheckEnvironment
)

if (-not $hasAction) {
    Write-Output '未指定任何可选模块，未修改本机文件。'
    Write-Output '可选模块：'
    Write-Output '  -DeployRules（需配合 -AgentId agy|codex|dsh|vscode 或 -TargetPaths）'
    Write-Output '  -DeployLedger（默认路径 $HOME\Projects\Agent会话台账）'
    Write-Output '  -ToolGroups base,cli,shell,extended 或 -ToolNames pwsh,ripgrep,...（兼容 -InstallTools / -IncludeOptionalTools）'
    Write-Output '  -ConfigureGitBaseline（core.autocrlf=input、core.quotepath=false、core.longpaths=true）'
    Write-Output '  -ConfigurePwshProfile（可选 -EnableStarship，仅以标记区块幂等追加轻量 UTF-8 配置）'
    Write-Output '  -ConfigureVsCodeTerminal / -ConfigureWindowsTerminal（非标 JSON 自动跳过并提示）'
    Write-Output '  -CheckEnvironment（只读检查商店别名、WSL2、SSH 密钥、Git 身份、gh auth 状态）'
    Write-Output '  -DryRun（仅预览不落盘）'
    Write-Output "示例：powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -ToolGroups cli,shell -CheckEnvironment -DryRun"
    exit 0
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$utf8Bom = New-Object System.Text.UTF8Encoding($true)

function Split-ListArgs {
    param([string[]]$Values)
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($raw in $Values) {
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        foreach ($part in ($raw -split ',')) {
            $clean = $part.Trim()
            if (-not [string]::IsNullOrEmpty($clean) -and -not $list.Contains($clean)) {
                $list.Add($clean)
            }
        }
    }
    return $list
}

function Get-StandalonePwshPath {
    $defaultPath = 'C:\Program Files\PowerShell\7\pwsh.exe'
    if (Test-Path -LiteralPath $defaultPath) {
        return $defaultPath
    }
    $cmds = @(Get-Command -Name 'pwsh' -All -ErrorAction SilentlyContinue)
    foreach ($cmd in $cmds) {
        if ($cmd.Source -and ($cmd.Source -notmatch '\\WindowsApps\\')) {
            return $cmd.Source
        }
    }
    return $null
}

function Test-FontInstalled {
    param([string]$MatchText)
    $regPaths = @(
        'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts',
        'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
    )
    foreach ($rp in $regPaths) {
        if (Test-Path -LiteralPath $rp) {
            $props = Get-ItemProperty -LiteralPath $rp -ErrorAction SilentlyContinue
            if ($props) {
                foreach ($p in $props.PSObject.Properties) {
                    if ($p.Name -like "*$MatchText*Nerd*") {
                        return $true
                    }
                }
            }
        }
    }
    $userFontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    if (Test-Path -LiteralPath $userFontDir) {
        $hits = @(Get-ChildItem -LiteralPath $userFontDir -Filter "*$MatchText*Nerd*" -ErrorAction SilentlyContinue)
        if ($hits.Count -gt 0) {
            return $true
        }
    }
    return $false
}

function Get-PropValue {
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $prop = $Object.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $null }
    return $prop.Value
}

function Invoke-GitValue {
    param([string]$Key)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & git config --global --get $Key 2>$null
        if ($LASTEXITCODE -eq 0 -and $out) {
            return ($out | Select-Object -First 1).ToString().Trim()
        }
        return $null
    } finally {
        $ErrorActionPreference = $prev
    }
}

if ($DeployRules) {
    $resolvedTargets = New-Object System.Collections.Generic.List[string]
    $agentMap = @{
        'agy'    = "$HOME\.gemini\AGENTS.md"
        'vscode' = "$HOME\.gemini\AGENTS.md"
        'codex'  = "$HOME\.codex\AGENTS.md"
        'dsh'    = "$HOME\.dsh\AGENTS.md"
    }
    foreach ($id in (Split-ListArgs -Values $AgentId)) {
        $cleanId = $id.ToLowerInvariant()
        if (-not $agentMap.ContainsKey($cleanId)) {
            Write-Error "不支持的 -AgentId 值：$cleanId（可选：agy / codex / dsh / vscode）。"
            exit 1
        }
        $p = $agentMap[$cleanId]
        if (-not $resolvedTargets.Contains($p)) {
            $resolvedTargets.Add($p)
        }
    }
    foreach ($p in $TargetPaths) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and -not $resolvedTargets.Contains($p)) {
            $resolvedTargets.Add($p)
        }
    }
    if ($resolvedTargets.Count -eq 0) {
        Write-Error '拒绝写入：未指定目标 Agent。默认只为当前 Agent 自身配置，请显式传入 -AgentId（agy/codex/dsh/vscode）或 -TargetPaths。'
        exit 1
    }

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

    foreach ($target in $resolvedTargets) {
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

if ($InstallTools -or $ToolGroups.Count -gt 0 -or $ToolNames.Count -gt 0) {
    $manifest = Get-Content -LiteralPath $toolsManifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $validGroups = @($manifest.groups | ForEach-Object { $_.id.ToLowerInvariant() })

    $selectedGroups = New-Object System.Collections.Generic.List[string]
    foreach ($g in (Split-ListArgs -Values $ToolGroups)) {
        $gl = $g.ToLowerInvariant()
        if ($validGroups -notcontains $gl) {
            Write-Error ("不支持的工具分组：$g（可选：" + ($validGroups -join ' / ') + "）。")
            exit 1
        }
        if (-not $selectedGroups.Contains($gl)) { $selectedGroups.Add($gl) }
    }

    $requestedNames = New-Object System.Collections.Generic.List[string]
    foreach ($n in (Split-ListArgs -Values $ToolNames)) {
        $nl = $n.ToLowerInvariant()
        if (-not $requestedNames.Contains($nl)) { $requestedNames.Add($nl) }
    }

    if ($InstallTools -and $selectedGroups.Count -eq 0 -and $requestedNames.Count -eq 0) {
        $selectedGroups.Add('base')
        if ($IncludeOptionalTools) {
            $selectedGroups.Add('extended')
        }
    } elseif ($IncludeOptionalTools -and -not $selectedGroups.Contains('extended')) {
        $selectedGroups.Add('extended')
    }

    $toolsToProcess = New-Object System.Collections.Generic.List[object]
    $matchedNames = New-Object System.Collections.Generic.List[string]
    foreach ($tool in $manifest.tools) {
        $tName = $tool.name.ToLowerInvariant()
        $tGroup = $tool.group.ToLowerInvariant()
        $checkCmd = Get-PropValue $tool 'check'
        $checkAlt = Get-PropValue $tool 'checkAlt'
        $nameHit = $false
        if ($requestedNames.Contains($tName)) {
            $nameHit = $true
            if (-not $matchedNames.Contains($tName)) { $matchedNames.Add($tName) }
        }
        if ($checkCmd -and $requestedNames.Contains($checkCmd.ToLowerInvariant())) {
            $nameHit = $true
            if (-not $matchedNames.Contains($checkCmd.ToLowerInvariant())) { $matchedNames.Add($checkCmd.ToLowerInvariant()) }
        }
        if ($checkAlt -and $requestedNames.Contains($checkAlt.ToLowerInvariant())) {
            $nameHit = $true
            if (-not $matchedNames.Contains($checkAlt.ToLowerInvariant())) { $matchedNames.Add($checkAlt.ToLowerInvariant()) }
        }
        if ($selectedGroups.Contains($tGroup) -or $nameHit) {
            $toolsToProcess.Add($tool)
        }
    }

    foreach ($rn in $requestedNames) {
        if (-not $matchedNames.Contains($rn)) {
            Write-Error "未知的 -ToolNames 值：$rn（请对照 manifests\tools.json）。"
            exit 1
        }
    }

    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
    $failedCount = 0
    foreach ($tool in $toolsToProcess) {
        $tName = $tool.name
        $fontMatch = Get-PropValue $tool 'fontMatch'
        if ($fontMatch) {
            if (Test-FontInstalled -MatchText $fontMatch) {
                Write-Output "[已装] $tName"
                continue
            }
        } else {
            $checkCmd = Get-PropValue $tool 'check'
            $checkAlt = Get-PropValue $tool 'checkAlt'
            $warnAlias = [bool](Get-PropValue $tool 'warnStoreAlias')
            $foundCmd = $null
            if ($checkCmd) { $foundCmd = Get-Command $checkCmd -ErrorAction SilentlyContinue }
            if (-not $foundCmd -and $checkAlt) { $foundCmd = Get-Command $checkAlt -ErrorAction SilentlyContinue }

            if ($warnAlias -and $tName -eq 'pwsh') {
                $standalone = Get-StandalonePwshPath
                if ($standalone) {
                    Write-Output "[已装] $tName（独立版：$standalone）"
                    $firstCmd = @(Get-Command -Name 'pwsh' -All -ErrorAction SilentlyContinue) | Select-Object -First 1
                    if ($firstCmd -and $firstCmd.Source -match '\\WindowsApps\\') {
                        Write-Output "[警告] 当前 PATH 排在最前的 pwsh 仍是商店别名（$($firstCmd.Source)），建议将 C:\Program Files\PowerShell\7 移到 WindowsApps 之前。"
                    }
                    continue
                } elseif ($foundCmd -and $foundCmd.Source -match '\\WindowsApps\\') {
                    Write-Output "[警告] 当前仅检测到微软商店别名（$($foundCmd.Source)），将按独立版继续安装/提示。"
                }
            } elseif ($foundCmd) {
                Write-Output "[已装] $tName"
                continue
            }
        }

        $manualMsg = Get-PropValue $tool 'manual'
        if ($manualMsg) {
            Write-Output "[手动] $tName：$manualMsg"
            continue
        }

        $wingetId = Get-PropValue $tool 'winget'
        if (-not $hasWinget -or -not $wingetId) {
            Write-Output "[跳过] 无法通过 winget 自动安装：$tName"
            continue
        }
        if ($DryRun) {
            Write-Output "[DryRun] 将执行：winget install --id $wingetId -e --accept-source-agreements --accept-package-agreements"
        } else {
            Write-Output "[安装] 正在安装 $tName（$wingetId）..."
            $prev = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            try {
                & winget install --id $wingetId -e --accept-source-agreements --accept-package-agreements
                if ($LASTEXITCODE -ne 0) {
                    Write-Output "[失败] $tName 安装返回退出码：$LASTEXITCODE"
                    $failedCount++
                }
            } finally {
                $ErrorActionPreference = $prev
            }
        }
    }
    if ($failedCount -gt 0) {
        Write-Output "[汇总] 工具安装有 $failedCount 项失败，请按上方提示排查。"
    }
}

if ($ConfigureGitBaseline) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Output '[跳过] 未检测到 git，无法应用 Git 基线配置。'
    } else {
        $items = @(
            @{ Key = 'core.autocrlf'; Value = 'input' },
            @{ Key = 'core.quotepath'; Value = 'false' },
            @{ Key = 'core.longpaths'; Value = 'true' }
        )
        foreach ($item in $items) {
            $cur = Invoke-GitValue -Key $item.Key
            if ($cur -eq $item.Value) {
                Write-Output "[已配] Git $($item.Key)=$($item.Value)"
                continue
            }
            if ($DryRun) {
                $curText = if ($cur) { $cur } else { '未设置' }
                Write-Output "[DryRun] 设置 Git $($item.Key)=$($item.Value)（当前：$curText）"
            } else {
                & git config --global $item.Key $item.Value
                Write-Output "[写入] Git $($item.Key)=$($item.Value)"
            }
        }
    }
}

if ($ConfigurePwshProfile) {
    $profilePath = $null
    $standalonePwsh = Get-StandalonePwshPath
    $pwshToQuery = if ($standalonePwsh) { $standalonePwsh } else { $null }
    if ($pwshToQuery) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $queried = & $pwshToQuery -NoProfile -Command '$PROFILE.CurrentUserCurrentHost' 2>$null
            if ($LASTEXITCODE -eq 0 -and $queried) {
                $profilePath = ($queried | Select-Object -First 1).ToString().Trim()
            }
        } finally {
            $ErrorActionPreference = $prev
        }
    }
    if (-not $profilePath) {
        $docsDir = [Environment]::GetFolderPath('MyDocuments')
        $profilePath = Join-Path $docsDir 'PowerShell\Microsoft.PowerShell_profile.ps1'
    }

    $blockLines = New-Object System.Collections.Generic.List[string]
    $blockLines.Add('# >>> agent-dev-bootstrap >>>')
    $blockLines.Add('[Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false)')
    $blockLines.Add('[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)')
    $blockLines.Add('$OutputEncoding = [System.Text.UTF8Encoding]::new($false)')
    if ($EnableStarship) {
        $blockLines.Add('if (Get-Command starship -ErrorAction SilentlyContinue) {')
        $blockLines.Add('    Invoke-Expression (& starship init powershell)')
        $blockLines.Add('}')
    }
    $blockLines.Add('# <<< agent-dev-bootstrap <<<')
    $blockText = $blockLines -join "`n"

    $markerRegex = '(?s)# >>> agent-dev-bootstrap >>>.*?# <<< agent-dev-bootstrap <<<'
    $exists = Test-Path -LiteralPath $profilePath
    if ($DryRun) {
        $mode = if ($exists) { '幂等更新/追加标记区块' } else { '新建 Profile 并写入标记区块' }
        Write-Output "[DryRun] $mode（Starship=$EnableStarship）：$profilePath"
    } else {
        $parent = Split-Path -Parent $profilePath
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        if ($exists) {
            $orig = [System.IO.File]::ReadAllText($profilePath, $utf8NoBom)
            if ($orig -match $markerRegex) {
                $updated = [regex]::Replace($orig, $markerRegex, $blockText, 1)
            } else {
                $sep = if ($orig.Length -gt 0 -and -not $orig.EndsWith("`n")) { "`n`n" } elseif ($orig.Length -gt 0) { "`n" } else { '' }
                $updated = $orig + $sep + $blockText + "`n"
            }
        } else {
            $updated = $blockText + "`n"
        }
        [System.IO.File]::WriteAllText($profilePath, $updated, $utf8NoBom)
        Write-Output "[写入] 已更新 PowerShell Profile 标记区块：$profilePath"
    }
}

if ($ConfigureVsCodeTerminal) {
    $vsPath = Join-Path $env:APPDATA 'Code\User\settings.json'
    $standalonePwsh = Get-StandalonePwshPath
    if (-not $standalonePwsh) {
        Write-Output '[提示] 尚未检测到独立版 pwsh 7，VS Code 的 PowerShell 配置项可能仍指向旧版或找不到目标。'
    }
    if (-not (Test-Path -LiteralPath $vsPath)) {
        if ($DryRun) {
            Write-Output "[DryRun] 新建 VS Code 设置并写入 terminal.integrated.defaultProfile.windows=PowerShell：$vsPath"
        } else {
            $parent = Split-Path -Parent $vsPath
            if (-not (Test-Path -LiteralPath $parent)) {
                New-Item -ItemType Directory -Path $parent -Force | Out-Null
            }
            $newObj = [ordered]@{ 'terminal.integrated.defaultProfile.windows' = 'PowerShell' }
            $jsonOut = ($newObj | ConvertTo-Json -Depth 10) -replace "`r`n", "`n"
            [System.IO.File]::WriteAllText($vsPath, "$jsonOut`n", $utf8NoBom)
            Write-Output "[写入] 已配置 VS Code 默认终端为 PowerShell：$vsPath"
        }
    } else {
        $raw = [System.IO.File]::ReadAllText($vsPath, $utf8NoBom)
        $parsed = $null
        try {
            $parsed = $raw | ConvertFrom-Json
        } catch {
            Write-Output "[跳过] VS Code settings.json 含注释或非标 JSON，未修改原文件：$vsPath"
            Write-Output '       请手动添加："terminal.integrated.defaultProfile.windows": "PowerShell"'
            $parsed = $null
        }
        if ($null -ne $parsed) {
            $curVal = Get-PropValue $parsed 'terminal.integrated.defaultProfile.windows'
            if ($curVal -eq 'PowerShell') {
                Write-Output "[已配] VS Code 默认终端已是 PowerShell：$vsPath"
            } elseif ($DryRun) {
                $curText = if ($curVal) { $curVal } else { '未设置' }
                Write-Output "[DryRun] 更新 VS Code 默认终端为 PowerShell（当前：$curText）：$vsPath"
            } else {
                if ($null -ne $parsed.PSObject.Properties['terminal.integrated.defaultProfile.windows']) {
                    $parsed.'terminal.integrated.defaultProfile.windows' = 'PowerShell'
                } else {
                    $parsed | Add-Member -NotePropertyName 'terminal.integrated.defaultProfile.windows' -NotePropertyValue 'PowerShell'
                }
                $jsonOut = ($parsed | ConvertTo-Json -Depth 32) -replace "`r`n", "`n"
                [System.IO.File]::WriteAllText($vsPath, "$jsonOut`n", $utf8NoBom)
                Write-Output "[写入] 已更新 VS Code 默认终端为 PowerShell：$vsPath"
            }
        }
    }
}

if ($ConfigureWindowsTerminal) {
    $standalonePwsh = Get-StandalonePwshPath
    if (-not $standalonePwsh) {
        Write-Output '[跳过] 未检测到独立版 pwsh 7（仅检测到商店别名或未安装），请先安装 Microsoft.PowerShell 后再修改 Windows Terminal 默认配置。'
    } else {
        $wtCandidates = New-Object System.Collections.Generic.List[string]
        $pkgRoot = Join-Path $env:LOCALAPPDATA 'Packages'
        if (Test-Path -LiteralPath $pkgRoot) {
            foreach ($dir in (Get-ChildItem -LiteralPath $pkgRoot -Directory -Filter 'Microsoft.WindowsTerminal_*' -ErrorAction SilentlyContinue)) {
                $cand = Join-Path $dir.FullName 'LocalState\settings.json'
                if (Test-Path -LiteralPath $cand) { $wtCandidates.Add($cand) }
            }
        }
        $unpackaged = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json'
        if (Test-Path -LiteralPath $unpackaged) { $wtCandidates.Add($unpackaged) }

        if ($wtCandidates.Count -eq 0) {
            Write-Output '[跳过] 未找到 Windows Terminal settings.json（可能尚未启动过 Windows Terminal 或未安装）。'
        } else {
            foreach ($wtPath in $wtCandidates) {
                $raw = [System.IO.File]::ReadAllText($wtPath, $utf8NoBom)
                $wtObj = $null
                try {
                    $wtObj = $raw | ConvertFrom-Json
                } catch {
                    Write-Output "[跳过] Windows Terminal settings.json 含注释或非标 JSON，未修改原文件：$wtPath"
                    Write-Output '       请在 Windows Terminal 设置 -> 启动 -> 默认配置文件 中手动选择 PowerShell 7。'
                    continue
                }
                $profilesObj = Get-PropValue $wtObj 'profiles'
                $profileList = if ($profilesObj) { Get-PropValue $profilesObj 'list' } else { $null }
                $pwshProfile = $null
                if ($profileList) {
                    foreach ($pf in $profileList) {
                        $src = Get-PropValue $pf 'source'
                        $cmdLine = Get-PropValue $pf 'commandline'
                        if ($src -eq 'Windows.Terminal.PowershellCore') {
                            $pwshProfile = $pf
                            break
                        }
                        if ($cmdLine -and ($cmdLine -match 'pwsh(\.exe)?') -and ($cmdLine -notmatch '\\WindowsApps\\')) {
                            $pwshProfile = $pf
                            break
                        }
                    }
                }
                $guid = if ($pwshProfile) { Get-PropValue $pwshProfile 'guid' } else { $null }
                if (-not $guid) {
                    Write-Output "[跳过] 未在 profiles.list 中找到带 GUID 的 PowerShell 7 配置项：$wtPath"
                    continue
                }
                $curDefault = Get-PropValue $wtObj 'defaultProfile'
                if ($curDefault -eq $guid) {
                    Write-Output "[已配] Windows Terminal 默认配置文件已是 PowerShell 7：$wtPath"
                } elseif ($DryRun) {
                    Write-Output "[DryRun] 将 Windows Terminal defaultProfile 设为 $guid（原值：$curDefault）：$wtPath"
                } else {
                    if ($null -ne $wtObj.PSObject.Properties['defaultProfile']) {
                        $wtObj.defaultProfile = $guid
                    } else {
                        $wtObj | Add-Member -NotePropertyName 'defaultProfile' -NotePropertyValue $guid
                    }
                    $jsonOut = ($wtObj | ConvertTo-Json -Depth 32) -replace "`r`n", "`n"
                    [System.IO.File]::WriteAllText($wtPath, "$jsonOut`n", $utf8NoBom)
                    Write-Output "[写入] 已将 Windows Terminal defaultProfile 设为 PowerShell 7：$wtPath"
                }
            }
        }
    }
}

if ($CheckEnvironment) {
    Write-Output '--- 只读环境与身份检查（已脱敏） ---'
    $pwshCmds = @(Get-Command -Name 'pwsh' -All -ErrorAction SilentlyContinue)
    $standalonePwsh = Get-StandalonePwshPath
    if ($standalonePwsh) {
        Write-Output "[状态] pwsh 独立版：已安装（$standalonePwsh）"
        $firstPwsh = $pwshCmds | Select-Object -First 1
        if ($firstPwsh -and $firstPwsh.Source -match '\\WindowsApps\\') {
            Write-Output "[提示] PATH 首位命中商店别名：$($firstPwsh.Source)"
        }
    } elseif ($pwshCmds.Count -gt 0) {
        Write-Output "[警告] pwsh 仅命中商店别名：$($pwshCmds[0].Source)，建议安装独立版 Microsoft.PowerShell"
    } else {
        Write-Output '[状态] pwsh：未安装'
    }

    $py3 = Get-Command -Name 'python3' -ErrorAction SilentlyContinue
    if ($py3 -and $py3.Source -match '\\WindowsApps\\') {
        Write-Output "[提示] python3 命中微软商店占位符：$($py3.Source)"
    } elseif ($py3) {
        Write-Output "[状态] python3：可用（$($py3.Source)）"
    } else {
        Write-Output '[状态] python3：未在 PATH 中检测到'
    }

    if (Get-Command wsl -ErrorAction SilentlyContinue) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & wsl --status *> $null
            if ($LASTEXITCODE -eq 0) {
                Write-Output '[状态] WSL2：已启用/可用'
            } else {
                Write-Output '[状态] WSL2：命令存在但尚未完成启用或无发行版（按需手动执行 wsl --install）'
            }
        } finally {
            $ErrorActionPreference = $prev
        }
    } else {
        Write-Output '[状态] WSL2：未检测到 wsl 命令（按需手动启用）'
    }

    $sshDir = Join-Path $HOME '.ssh'
    $sshFound = $false
    foreach ($k in @('id_ed25519', 'id_rsa', 'id_ecdsa')) {
        if (Test-Path -LiteralPath (Join-Path $sshDir $k)) {
            $sshFound = $true
            break
        }
    }
    Write-Output ("[状态] SSH 私钥文件：" + $(if ($sshFound) { '已发现（未读取内容）' } else { '未发现（如需使用请手动生成）' }))

    if (Get-Command git -ErrorAction SilentlyContinue) {
        $hasName = [bool](Invoke-GitValue -Key 'user.name')
        $hasEmail = [bool](Invoke-GitValue -Key 'user.email')
        Write-Output ("[状态] Git user.name：" + $(if ($hasName) { '已配置' } else { '未配置' }))
        Write-Output ("[状态] Git user.email：" + $(if ($hasEmail) { '已配置' } else { '未配置' }))
        $ac = Invoke-GitValue -Key 'core.autocrlf'
        $qp = Invoke-GitValue -Key 'core.quotepath'
        $lp = Invoke-GitValue -Key 'core.longpaths'
        Write-Output ("[状态] Git 基线：autocrlf=" + $(if ($ac) { $ac } else { '未设' }) + ", quotepath=" + $(if ($qp) { $qp } else { '未设' }) + ", longpaths=" + $(if ($lp) { $lp } else { '未设' }))
    } else {
        Write-Output '[状态] Git：未安装'
    }

    if (Get-Command gh -ErrorAction SilentlyContinue) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & gh auth status *> $null
            if ($LASTEXITCODE -eq 0) {
                Write-Output '[状态] gh auth：已登录'
            } else {
                Write-Output '[状态] gh auth：未登录'
            }
        } finally {
            $ErrorActionPreference = $prev
        }
    } else {
        Write-Output '[状态] gh：未安装'
    }

    $vsPath = Join-Path $env:APPDATA 'Code\User\settings.json'
    if (Test-Path -LiteralPath $vsPath) {
        try {
            $vsObj = [System.IO.File]::ReadAllText($vsPath, $utf8NoBom) | ConvertFrom-Json
            $vsTerm = Get-PropValue $vsObj 'terminal.integrated.defaultProfile.windows'
            Write-Output ("[状态] VS Code 默认终端：" + $(if ($vsTerm) { $vsTerm } else { '未显式设置' }))
        } catch {
            Write-Output '[状态] VS Code settings.json：存在（含注释或非标 JSON，未解析）'
        }
    } else {
        Write-Output '[状态] VS Code settings.json：不存在'
    }
}
