[CmdletBinding()]
param(
    [switch]$PromptApiKey,
    [switch]$Json,
    [string]$TargetDir = (Join-Path $env:USERPROFILE '.gemini\config\skills\collab-mode')
)

. (Join-Path $PSScriptRoot 'common.ps1')
Initialize-CollabUtf8

$agy = Resolve-CliTool -Name agy
$codex = Resolve-CliTool -Name codex
$keyError = $null
try {
    $hasKey = -not [string]::IsNullOrWhiteSpace((Get-DeepSeekApiKey -AllowPrompt:$PromptApiKey))
} catch {
    $hasKey = $false
    $keyError = '读取或配置 DEEPSEEK_API_KEY 失败。请检查用户环境变量，或在交互式桌面运行。'
}

$missingFiles = @(
    foreach ($relativePath in 'SKILL.md', 'scripts/common.ps1', 'scripts/run_codex.ps1', 'scripts/ask_deepseek.ps1', 'scripts/check_env.ps1') {
        if (-not (Test-Path -LiteralPath (Join-Path $TargetDir $relativePath) -PathType Leaf)) { $relativePath }
    }
)
$report = [pscustomobject]@{
    Agy = $agy
    Codex = $codex
    DeepSeekApiKey = [pscustomobject]@{ Configured = $hasKey; Error = $keyError }
    Skill = [pscustomobject]@{ Installed = ($missingFiles.Count -eq 0); Path = $TargetDir; MissingFiles = $missingFiles }
    Ready = ($agy.Found -and $codex.Found -and $hasKey -and $missingFiles.Count -eq 0)
}

if ($Json) {
    $report | ConvertTo-Json -Depth 5
    return
}

foreach ($tool in @(@{ Name = 'agy'; Status = $agy }, @{ Name = 'codex'; Status = $codex })) {
    if ($tool.Status.Found) {
        $version = if ($tool.Status.Version) { $tool.Status.Version } else { '版本未知' }
        Write-Output "[已找到] $($tool.Name)  $($tool.Status.Path) ($version)"
    } else {
        Write-Output "[未找到] $($tool.Name)"
    }
}
if ($hasKey) { Write-Output '[已配置] DEEPSEEK_API_KEY' }
else { Write-Output '[未配置] DEEPSEEK_API_KEY' }
if ($keyError) { Write-Output $keyError }
if ($report.Skill.Installed) { Write-Output "[已安装] $TargetDir" }
else { Write-Output "[缺少文件] $TargetDir ($($missingFiles -join ', '))" }
if ($report.Ready) { Write-Output '协作环境已就绪。' }
else { Write-Output '协作环境尚有待配置项。' }
