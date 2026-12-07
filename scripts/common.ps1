function Initialize-CollabUtf8 {
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    [Console]::InputEncoding = $utf8
    [Console]::OutputEncoding = $utf8
    $global:OutputEncoding = $utf8
}

function Resolve-CliTool {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('codex', 'agy')]
        [string]$Name
    )

    $result = [pscustomobject]@{ Found = $false; Path = $null; Version = $null }
    $override = [Environment]::GetEnvironmentVariable("COLLAB_$($Name.ToUpperInvariant())_PATH")
    $installDirectories = @(
        if ($env:APPDATA) { Join-Path $env:APPDATA 'npm' }
        if ($env:USERPROFILE) { Join-Path $env:USERPROFILE '.npm-global' }
        if ($env:LOCALAPPDATA) {
            Join-Path $env:LOCALAPPDATA "$Name\bin"
            Join-Path $env:LOCALAPPDATA "Programs\$Name\bin"
            Join-Path $env:LOCALAPPDATA "Programs\$Name"
            if ($Name -eq 'agy') {
                Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\bin'
                Join-Path $env:LOCALAPPDATA 'Programs\Antigravity'
            }
        }
    )
    $pathEntries = @(
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path
    ) -join ';'

    $candidates = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($override)) {
        $candidates.Add([Environment]::ExpandEnvironmentVariables($override.Trim().Trim('"')))
    }
    $invalidChars = [IO.Path]::GetInvalidPathChars()
    foreach ($entry in @($installDirectories) + ($pathEntries -split ';')) {
        if ([string]::IsNullOrWhiteSpace($entry)) { continue }
        $directory = [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"'))
        if ([string]::IsNullOrWhiteSpace($directory) -or $directory.IndexOfAny($invalidChars) -ge 0) { continue }
        foreach ($extension in '.cmd', '.exe') {
            try {
                $candidates.Add([IO.Path]::Combine($directory, "$Name$extension"))
            } catch {
                continue
            }
        }
    }
    foreach ($cmd in @(Get-Command -Name "$Name.cmd", "$Name.exe", $Name -CommandType Application -All -ErrorAction SilentlyContinue)) {
        if ($cmd.Path) { $candidates.Add($cmd.Path) }
    }

    foreach ($candidate in $candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate) -or $candidate.IndexOfAny($invalidChars) -ge 0) { continue }
        if ($candidate -notmatch '\.(cmd|exe)$') { continue }
        try {
            if (-not [IO.File]::Exists($candidate)) { continue }
            $fullPath = [IO.Path]::GetFullPath($candidate)
        } catch {
            continue
        }
        $result.Found = $true
        $result.Path = $fullPath
        try {
            $versionOutput = & $result.Path --version 2>$null
            if ($LASTEXITCODE -eq 0) {
                $result.Version = $versionOutput | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
                    Select-Object -First 1
            }
        } catch {
            # The executable can be discovered even if its version probe fails.
        }
        break
    }
    return $result
}

function Get-CodexConfigString {
    param([string]$Table, [string]$Name)

    if (-not $env:USERPROFILE) { return $null }
    $path = Join-Path $env:USERPROFILE '.codex\config.toml'
    try {
        $config = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
    } catch [IO.IOException], [UnauthorizedAccessException] {
        return $null
    }

    # Tokenize strings and comments before scanning lines so embedded TOML examples
    # in multiline instructions cannot be mistaken for settings or table headers.
    $tokens = @'
(?s)(?<multiline>"""(?:\\.|"(?!"")|[^"\\])*"""|'''(?:'(?!'')|[^'])*''')|"(?:\\.|[^"\\\r\n])*"|'[^'\r\n]*'|(?<comment>\#[^\r\n]*)
'@
    $config = [regex]::Replace($config, $tokens.Trim(), {
        param($token)
        if ($token.Groups['multiline'].Success) { return '<multiline>' }
        if ($token.Groups['comment'].Success) { return '' }
        return $token.Value
    })
    $key = [regex]::Escape($Name)
    $assignment = '^\s*(?:{0}|"{0}"|''{0}'')\s*=\s*(?:"(?<value>[^"\\]+)"|''(?<value>[^'']+)'')\s*$' -f $key
    $currentTable = ''
    foreach ($line in $config -split '\r?\n') {
        if ($line -cmatch '^\s*\[\s*(?:windows|"windows"|''windows'')\s*\]\s*$') {
            $currentTable = 'windows'
        } elseif ($line -match '^\s*\[') {
            $currentTable = '<other>'
        } elseif ($currentTable -ceq $Table -and $line -cmatch $assignment) {
            return $Matches['value']
        } elseif ($Table -ceq 'windows' -and $currentTable -eq '' -and
                  $line -cmatch ('^\s*(?:windows|"windows"|''windows'')\s*\.\s*' + $assignment.Substring(1))) {
            return $Matches['value']
        }
    }
    return $null
}

function Get-CodexConfiguredModel {
    Get-CodexConfigString -Table '' -Name 'model'
}

function Show-CollabDeepSeekKeyDialog {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $form = New-Object System.Windows.Forms.Form
    try {
        $form.Text = '配置 DeepSeek API Key'
        $form.ClientSize = New-Object System.Drawing.Size(420, 165)
        $form.AutoScaleMode = 'Dpi'
        $form.FormBorderStyle = 'FixedDialog'
        $form.StartPosition = 'CenterScreen'
        $form.TopMost = $true
        $form.MaximizeBox = $false
        $form.MinimizeBox = $false

        $label = New-Object System.Windows.Forms.Label
        $label.Text = '请输入 DeepSeek API Key，或在以下页面获取。'
        $label.AutoSize = $true
        $label.Location = New-Object System.Drawing.Point(12, 12)

        $link = New-Object System.Windows.Forms.LinkLabel
        $link.Text = 'https://platform.deepseek.com/api_keys'
        $link.AutoSize = $true
        $link.Location = New-Object System.Drawing.Point(12, 35)
        $link.Add_LinkClicked({ Start-Process 'https://platform.deepseek.com/api_keys' })

        $inputBox = New-Object System.Windows.Forms.TextBox
        $inputBox.Location = New-Object System.Drawing.Point(12, 62)
        $inputBox.Width = 396
        $inputBox.UseSystemPasswordChar = $true

        $show = New-Object System.Windows.Forms.CheckBox
        $show.Text = '显示/隐藏'
        $show.AutoSize = $true
        $show.Location = New-Object System.Drawing.Point(12, 90)
        $show.Add_CheckedChanged({ $inputBox.UseSystemPasswordChar = -not $show.Checked })

        $ok = New-Object System.Windows.Forms.Button
        $ok.Text = '确定'
        $ok.Location = New-Object System.Drawing.Point(252, 128)
        $ok.DialogResult = 'OK'
        $ok.Enabled = $false
        $inputBox.Add_TextChanged({ $ok.Enabled = -not [string]::IsNullOrWhiteSpace($inputBox.Text) })

        $cancel = New-Object System.Windows.Forms.Button
        $cancel.Text = '取消'
        $cancel.Location = New-Object System.Drawing.Point(333, 128)
        $cancel.DialogResult = 'Cancel'

        $form.Controls.AddRange(@($label, $link, $inputBox, $show, $ok, $cancel))
        $form.AcceptButton = $ok
        $form.CancelButton = $cancel
        $form.ActiveControl = $inputBox
        if ($form.ShowDialog() -eq 'OK') { return $inputBox.Text.Trim() }
        return $null
    } finally {
        $form.Dispose()
    }
}

function Get-DeepSeekApiKey {
    param([switch]$AllowPrompt)

    $key = $env:DEEPSEEK_API_KEY
    if (-not [string]::IsNullOrWhiteSpace($key)) { return $key.Trim() }

    $key = [Environment]::GetEnvironmentVariable('DEEPSEEK_API_KEY', 'User')
    if (-not [string]::IsNullOrWhiteSpace($key)) { return $key.Trim() }

    if (-not $AllowPrompt) { return $null }
    if (-not [Environment]::UserInteractive -or [Environment]::GetCommandLineArgs() -match '^[-/]NonI(?:nteractive)?$' -or
        [System.Diagnostics.Process]::GetCurrentProcess().SessionId -eq 0) {
        throw '当前为非交互环境，无法打开配置窗口。请设置 DEEPSEEK_API_KEY 环境变量。'
    }

    if ([Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA') {
        $key = Show-CollabDeepSeekKeyDialog
    } else {
        $dialogCode = ${function:Show-CollabDeepSeekKeyDialog}.ToString()
        $childCode = @"
`$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new(`$false)
`$value = & {
$dialogCode
}
if (`$value) { [Console]::WriteLine(`$value) }
"@
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childCode))
        $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $key = & $powershell -NoProfile -STA -ExecutionPolicy Bypass -EncodedCommand $encoded
        if ($LASTEXITCODE -ne 0) { throw '无法打开 DeepSeek 配置窗口。请设置 DEEPSEEK_API_KEY 环境变量。' }
        $key = ($key | Select-Object -First 1)
    }
    if (-not [string]::IsNullOrWhiteSpace($key)) {
        $key = $key.Trim()
        try {
            [Environment]::SetEnvironmentVariable('DEEPSEEK_API_KEY', $key, 'User')
        } catch {
            throw '无法写入用户环境变量 DEEPSEEK_API_KEY。请检查权限或手动设置。'
        }
        $env:DEEPSEEK_API_KEY = $key
        return $key
    }
    return $null
}
