[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Prompt,
    [string]$System = '你是资深软件工程师，负责提供独立的第二意见。聚焦需求、正确性和取舍，指出具体风险与验证方法，用简明中文回答。',
    [string]$Model = $(if ($env:COLLAB_DEEPSEEK_MODEL) { $env:COLLAB_DEEPSEEK_MODEL } else { 'deepseek-flash' }),
    [string]$BaseUrl = $(if ($env:DEEPSEEK_BASE_URL) { $env:DEEPSEEK_BASE_URL } else { 'https://api.deepseek.com' }),
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

try {
    Initialize-CollabUtf8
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
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Method Post -Uri ($BaseUrl.TrimEnd('/') + '/chat/completions') `
            -Headers @{ Authorization = "Bearer $key" } -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 120
    } catch {
        # An API or proxy may echo request details in its response body.
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
            throw "DeepSeek 请求失败（HTTP $([int]$_.Exception.Response.StatusCode)）。"
        }
        throw 'DeepSeek 请求失败。请检查连接及 DEEPSEEK_BASE_URL。'
    }
    $completion = [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray()) | ConvertFrom-Json
    $content = if ($completion.choices) { $completion.choices[0].message.content }
    if ([string]::IsNullOrWhiteSpace($content)) { throw 'DeepSeek 响应中没有回答内容。' }
    Write-Output $content
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
