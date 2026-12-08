[CmdletBinding()]
param(
    [string]$Prompt,
    [string]$PromptFile,
    [string]$WorkDir = (Get-Location).Path,
    [ValidateSet('low', 'medium', 'high')]
    [string]$Effort = 'low',
    [ValidateSet('workspace-write', 'read-only')]
    [string]$Sandbox = 'workspace-write',
    [string]$Model,
    [switch]$Fast,
    [string]$ResumeId,
    [switch]$Review,
    [switch]$Uncommitted,
    [string]$Commit,
    [string]$Base,
    [switch]$Ephemeral,
    [switch]$UseUserConfig,
    [ValidateSet('elevated', 'unelevated', 'mxc')]
    [string]$WindowsSandbox
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

try {
    Initialize-CollabUtf8
    if ($PSBoundParameters.ContainsKey('Prompt') -and $PSBoundParameters.ContainsKey('PromptFile')) {
        throw '请在 -Prompt 和 -PromptFile 中选择一个。'
    }
    if ($PromptFile) { $Prompt = Get-Content -LiteralPath $PromptFile -Raw -Encoding UTF8 }
    $hasPrompt = -not [string]::IsNullOrWhiteSpace($Prompt)

    $reviewTarget = @(
        if ($Uncommitted) { '--uncommitted' }
        if ($Commit) { '--commit'; $Commit }
        if ($Base) { '--base'; $Base }
    )
    $isReview = $Review -or $reviewTarget.Count -gt 0
    if ($isReview -and $ResumeId) { throw '请在审查模式和 -ResumeId 中选择一个。' }
    if ($reviewTarget.Count -gt 2 -or ($Uncommitted -and ($Commit -or $Base)) -or
        ($hasPrompt -and $reviewTarget.Count -gt 0)) {
        throw '请只指定一个审查目标或一份自定义审查提示。'
    }
    if ($isReview -and -not $hasPrompt -and $reviewTarget.Count -eq 0) { $reviewTarget = @('--uncommitted') }
    if (-not $isReview -and -not $hasPrompt -and -not $ResumeId) { throw '请通过 -Prompt 或 -PromptFile 提供提示。' }

    $cli = Resolve-CliTool -Name codex
    if (-not $cli.Found) { throw '找不到 Codex CLI。请运行 npm i -g @openai/codex，或设置 COLLAB_CODEX_PATH。' }
    $codexPath = $cli.Path

    if ([string]::IsNullOrWhiteSpace($Model)) { $Model = $env:COLLAB_CODEX_MODEL }
    if ([string]::IsNullOrWhiteSpace($Model)) { $Model = Get-CodexConfiguredModel }

    $effectiveWindowsSandbox = $WindowsSandbox
    if (-not $effectiveWindowsSandbox) { $effectiveWindowsSandbox = $env:COLLAB_WINDOWS_SANDBOX }
    if ([string]::IsNullOrWhiteSpace($effectiveWindowsSandbox)) {
        $configuredSandbox = Get-CodexConfigString -Table 'windows' -Name 'sandbox'
        if ($configuredSandbox -cin 'elevated', 'unelevated', 'mxc') { $effectiveWindowsSandbox = $configuredSandbox }
    }
    if (-not [string]::IsNullOrWhiteSpace($effectiveWindowsSandbox) -and $effectiveWindowsSandbox -notin 'elevated', 'unelevated', 'mxc') {
        throw 'COLLAB_WINDOWS_SANDBOX 必须为 elevated、unelevated 或 mxc。'
    }

    $directory = Get-Item -LiteralPath $WorkDir
    if ($directory -isnot [IO.DirectoryInfo]) { throw '-WorkDir 必须是文件系统目录。' }
    $argsList = @('exec')
    if ($ResumeId) {
        $argsList += 'resume'
    } elseif ($isReview) {
        $argsList += 'review'
    }
    $argsList += @(
        if (-not $UseUserConfig -and $env:COLLAB_CODEX_USE_USER_CONFIG -ne '1') { '--ignore-user-config' }
        '--skip-git-repo-check'
        if (-not [string]::IsNullOrWhiteSpace($Model)) { '-m'; $Model.Trim() }
        '-c'; "model_reasoning_effort=$($Effort.ToLowerInvariant())"
        if ($Fast -or $env:COLLAB_CODEX_FAST -eq '1') { '-c'; 'service_tier=fast' }
        '-c'; 'approval_policy=never'
        '-c'; "sandbox_mode=$($Sandbox.ToLowerInvariant())"
        if (-not [string]::IsNullOrWhiteSpace($effectiveWindowsSandbox)) { '-c'; "windows.sandbox=$($effectiveWindowsSandbox.ToLowerInvariant())" }
        if ($Sandbox -eq 'workspace-write') { '-c'; 'sandbox_workspace_write.network_access=true' }
        if ($Ephemeral) { '--ephemeral' }
        if ($isReview) { $reviewTarget }
        if ($ResumeId) { $ResumeId }
        if ($hasPrompt) { '-' }
    )
    # A .cmd launcher passes arguments through cmd.exe before reaching Codex.
    if ($codexPath -like '*.cmd' -and ($argsList -match '["\r\n&|<>()^%!]')) {
        throw '参数含有 .cmd 启动器无法安全传递的字符。请使用 codex.exe。'
    }

    Push-Location -LiteralPath $directory.FullName
    try {
        $ErrorActionPreference = 'Continue'
        if ($hasPrompt) { $Prompt | & $codexPath @argsList }
        else { '' | & $codexPath @argsList }
        $exitCode = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    exit $exitCode
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
