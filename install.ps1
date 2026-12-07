[CmdletBinding()]
param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE '.gemini\config\skills\collab-mode'),
    [switch]$SkipApiKeyPrompt
)

& {
    param([string]$SourceDir, [string]$Destination, [switch]$SkipPrompt)

    $ErrorActionPreference = 'Stop'
    $temporaryDir = $null
    try {
        if (-not $SourceDir -or -not (Test-Path -LiteralPath (Join-Path $SourceDir 'SKILL.md') -PathType Leaf)) {
            $tempRoot = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName
            $tempName = 'collab-mode-' + [guid]::NewGuid().ToString('N')
            $temporaryDir = (New-Item -Path $tempRoot -Name $tempName -ItemType Directory).FullName
            $zipPath = Join-Path $temporaryDir 'main.zip'
            $expandedDir = Join-Path $temporaryDir 'extracted'
            $archiveUrl = 'https://github.com/hyc102958/collab-mode/archive/refs/heads/main.zip'
            Invoke-WebRequest -Uri $archiveUrl -OutFile $zipPath -UseBasicParsing -TimeoutSec 120
            Expand-Archive -LiteralPath $zipPath -DestinationPath $expandedDir
            $SourceDir = Join-Path $expandedDir 'collab-mode-main'
        }

        $files = @('SKILL.md', 'README.md', 'LICENSE', 'scripts/common.ps1', 'scripts/run_codex.ps1',
                   'scripts/ask_deepseek.ps1', 'scripts/check_env.ps1')
        foreach ($file in $files) {
            if (-not (Test-Path -LiteralPath (Join-Path $SourceDir $file) -PathType Leaf)) {
                throw "安装包缺少文件 $file。"
            }
        }

        $sourcePath = (Get-Item -LiteralPath $SourceDir).FullName
        $targetPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
        if ($sourcePath.TrimEnd('\') -ne $targetPath.TrimEnd('\')) {
            [void][IO.Directory]::CreateDirectory((Join-Path $targetPath 'scripts'))
            foreach ($file in $files) {
                Copy-Item -LiteralPath (Join-Path $sourcePath $file) -Destination (Join-Path $targetPath $file) -Force
            }
        }

        & (Join-Path $targetPath 'scripts/check_env.ps1') -TargetDir $targetPath -PromptApiKey:(-not $SkipPrompt)
    } finally {
        if ($temporaryDir -and (Test-Path -LiteralPath $temporaryDir -PathType Container)) {
            $resolvedTemp = Get-Item -LiteralPath $temporaryDir -Force
            if ($resolvedTemp.Parent.FullName.TrimEnd('\') -eq $tempRoot.TrimEnd('\') -and
                $resolvedTemp.Name -eq $tempName -and
                -not ($resolvedTemp.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                Remove-Item -LiteralPath $resolvedTemp.FullName -Recurse -Force
            }
        }
    }
} -SourceDir $PSScriptRoot -Destination $TargetDir -SkipPrompt:$SkipApiKeyPrompt
