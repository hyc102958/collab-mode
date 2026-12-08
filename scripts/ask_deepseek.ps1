[CmdletBinding()]
param(
    [string]$Prompt,
    [string]$System = '你是资深软件工程师，负责提供独立的第二意见。聚焦需求、正确性和取舍，指出具体风险与验证方法，用简明中文回答。',
    [string]$Model = $(if ($env:COLLAB_DEEPSEEK_MODEL) { $env:COLLAB_DEEPSEEK_MODEL } else { 'deepseek-flash' }),
    [string]$BaseUrl = $(if ($env:DEEPSEEK_BASE_URL) { $env:DEEPSEEK_BASE_URL } else { 'https://api.deepseek.com' }),
    [switch]$NoPrompt,
    [string]$PromptFile,
    [string]$OutFile
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

try {
    Initialize-CollabUtf8
    if ($PSBoundParameters.ContainsKey('Prompt') -and $PSBoundParameters.ContainsKey('PromptFile')) {
        throw '请在 -Prompt 和 -PromptFile 中选择一个。'
    }
    if ($PromptFile) { $Prompt = Get-Content -LiteralPath $PromptFile -Raw -Encoding UTF8 }
    if ([string]::IsNullOrWhiteSpace($Prompt)) { throw '请通过 -Prompt 或 -PromptFile 提供问题内容。' }

    $parsedUri = $null
    if (-not [Uri]::TryCreate($BaseUrl, [UriKind]::Absolute, [ref]$parsedUri)) {
        throw 'DEEPSEEK_BASE_URL 不是有效的绝对 URL。'
    }
    $isLoopback = $parsedUri.IsLoopback
    if ($parsedUri.Scheme -ne 'https' -and -not ($parsedUri.Scheme -eq 'http' -and $isLoopback)) {
        throw '为保护 API Key，DEEPSEEK_BASE_URL 必须使用 https://（仅本机回环地址允许 http://）。'
    }

    $key = Get-DeepSeekApiKey -AllowPrompt:(-not $NoPrompt)
    if (-not $key) { throw '未配置 DEEPSEEK_API_KEY。请设置环境变量，或在交互式桌面运行以打开配置窗口。' }

    $body = @{
        model = $Model
        messages = @(
            @{ role = 'system'; content = $System }
            @{ role = 'user'; content = $Prompt }
        )
        stream = $false
    } | ConvertTo-Json -Depth 4 -Compress
    $uriBuilder = [UriBuilder]::new($parsedUri)
    $uriBuilder.Path = $uriBuilder.Path.TrimEnd('/') + '/chat/completions'
    $requestUri = $uriBuilder.Uri.AbsoluteUri
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Method Post -Uri $requestUri `
            -Headers @{ Authorization = "Bearer $key" } -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 120
    } catch {
        # An API or proxy may echo request details in its response body.
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
            throw "DeepSeek 请求失败（HTTP $([int]$_.Exception.Response.StatusCode)）。"
        }
        throw 'DeepSeek 请求失败。请检查连接及 DEEPSEEK_BASE_URL。'
    }
    try {
        $completion = [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray()) | ConvertFrom-Json
    } catch {
        throw 'DeepSeek 响应不是有效的 JSON。'
    }
    $content = if ($completion.choices) { $completion.choices[0].message.content }
    if ([string]::IsNullOrWhiteSpace($content)) { throw 'DeepSeek 响应中没有回答内容。' }
    if (-not [string]::IsNullOrWhiteSpace($OutFile)) {
        $resolvedOut = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutFile)
        $outDir = Split-Path -Path $resolvedOut -Parent
        if (-not [string]::IsNullOrWhiteSpace($outDir)) {
            [void][IO.Directory]::CreateDirectory($outDir)
        }
        [IO.File]::WriteAllText($resolvedOut, $content, [Text.UTF8Encoding]::new($false))
    }
    Write-Output $content
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
