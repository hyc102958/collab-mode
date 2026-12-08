# 三 AI 协作开发技能（collab-mode）

Antigravity + Codex CLI + DeepSeek 三 AI 协同开发公开 Skill（Windows 便携版）：采用“审美与体验线（Antigravity + DeepSeek）”与“严谨与工程线（Codex CLI）”互斥分工，Antigravity 负责主控、早预览交互与随时介入调整，DeepSeek 负责直接产出中文文案/演示数据/文档及体验精修（支持 `-OutFile` 无损写盘），Codex CLI 负责核心实现、部署与全量严谨审查。

## 前置条件

- Windows PowerShell 5.1 或 PowerShell 7，以及已安装的 Antigravity 和 `agy` CLI。
- 已安装并登录的 Codex CLI。使用 npm 安装时运行 `npm i -g @openai/codex`，然后运行 `codex login`。
- 可访问 GitHub 和 DeepSeek API，并准备 [DeepSeek API Key](https://platform.deepseek.com/api_keys)。本地克隆方式需要 Git。

## Windows 一键安装

在 PowerShell 中运行远程安装命令。

```powershell
irm https://raw.githubusercontent.com/hyc102958/collab-mode/main/install.ps1 | iex
```

也可以克隆仓库，然后双击 `install.cmd` 或运行以下命令。

```powershell
git clone https://github.com/hyc102958/collab-mode.git
cd collab-mode
.\install.cmd
```

默认安装到 `$env:USERPROFILE\.gemini\config\skills\collab-mode`。本地安装可用 `-TargetDir` 指定安装位置，用 `-SkipApiKeyPrompt` 跳过 Key 配置窗口。

## 首次使用

安装程序和首次调用 DeepSeek 时会检查 `DEEPSEEK_API_KEY`。未配置时，交互式 Windows 桌面会显示可切换明文和掩码的输入框。确认后，Key 保存在当前用户的环境变量中，并立即对当前安装或调用进程生效。自动化可以预设 `DEEPSEEK_API_KEY`，并通过 `ask_deepseek.ps1 -NoPrompt` 禁用弹窗。

脚本会从常见安装位置和 PATH 自动发现 `agy` 与 `codex` 的 `.cmd` 或 `.exe`。安装结束后会运行环境体检，查看 CLI 路径和版本、Key 配置状态及 skill 文件状态。`check_env.ps1 -Json` 输出包含 `Ready` 的 JSON，`-PromptApiKey` 可在体检时主动启用输入框。

在 Antigravity 对话中说 **开始协作**。当前对话随即启用协作，后续消息无需重复触发。

## 环境变量

| 变量 | 用途 |
| --- | --- |
| `COLLAB_AGY_PATH`、`COLLAB_CODEX_PATH` | 覆盖自动发现，填写 CLI 的 `.cmd` 或 `.exe` 路径 |
| `COLLAB_CODEX_MODEL` | 指定 Codex 模型。优先级为 `-Model`、环境变量、`~/.codex/config.toml` 顶层 `model`、CLI 默认 |
| `COLLAB_CODEX_USE_USER_CONFIG=1` | 加载 Codex 用户配置，等同于 `-UseUserConfig` |
| `COLLAB_CODEX_FAST=1` | 默认开启 Codex `service_tier=fast` 2 倍速通道，等同于 `-Fast`（默认关闭，按需开启） |
| `COLLAB_WINDOWS_SANDBOX` | 设置 Windows 沙箱实现。支持 `elevated`、`unelevated`、`mxc`，取决于 CLI 版本 |
| `DEEPSEEK_API_KEY` | DeepSeek 密钥。优先读取当前进程，再读取用户环境变量 |
| `COLLAB_DEEPSEEK_MODEL` | DeepSeek 模型，默认 `deepseek-flash` |
| `DEEPSEEK_BASE_URL` | DeepSeek API 基址，默认 `https://api.deepseek.com` |

Windows 沙箱优先使用 `-WindowsSandbox`，其次读取环境变量或用户配置中的 `windows.sandbox`。这些来源均未设置时，由 Codex CLI 决定。CLI 参数及 API 格式见官方文档。 [Codex CLI](https://learn.chatgpt.com/docs/developer-commands?surface=cli) · [DeepSeek Chat Completions](https://api-docs.deepseek.com/api/create-chat-completion/)
