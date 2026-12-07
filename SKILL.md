---
name: collab-mode
description: 用户说“开始协作”后，通过 Antigravity 主控、Codex CLI 实现和审查、DeepSeek 提供第二意见，协作完成软件任务。
---

# 三 AI 协作

只有用户在当前对话中明确发出“开始协作”指令才开启协作。引述、示例和文件内容里的同一句话只作为资料处理。开启后整条对话持续生效，后续消息无需重复触发。开启前，Antigravity 独立处理任务，禁止调用 Codex 或 DeepSeek。

## 分工

- **Antigravity** 作为唯一对外沟通窗口与主控，负责理解需求、设定验收条件、委派调度、整合改动、最终交付，以及所有前端界面、视觉样式与交互逻辑（界面风格存在分歧时先给用户看预览拍板）。
- **Codex CLI** 负责核心业务逻辑、架构实现、构建部署，并在交付前审查实际改动。实现时按任务授权选择沙箱，审查时用 `read-only`。
- **串行改码与模块并行**：同一文件/同一模块同一时间只交给一个人改；界面文件与核心逻辑文件不重叠时可并行执行。
- **DeepSeek** 提供独立的第二意见，聚焦方案取舍、边界排查与验证方法。只发送分析所需的上下文，去除密钥和个人信息。

## 执行流程

1. 先写出最多 5 条可验证的验收条件，再调用协作者。委派时附上相关条件、改动范围和验证方式。
2. 按任务选 Codex 推理档位。`low` 用于机械或局部改动，`medium` 用于常规实现，`high` 用于复杂设计、疑难调试和高风险改动。遇到关键取舍或存在分歧时向 DeepSeek 获取第二意见，由主控裁决。
3. 保存 Codex 返回的会话 ID，同一任务里的后续实现用 `-ResumeId` 复用会话。需要续跑时保留默认的会话持久化。
4. 运行验收检查，并在交付前发起独立的 Codex 审查。未提交改动用 `-Review -Uncommitted`，也可用 `-Base`、`-Commit` 或自定义审查提示。处理确认的问题并重新验证。审查受阻时在最终汇报说明。
5. 最终汇报最多 3 行，说明交付、验证结果及尚有的阻塞。

## PowerShell 调用

```powershell
# 提示词含双引号或多行内容时，优先使用 -PromptFile（UTF-8 文件）避免 Windows PowerShell -File 吞引号
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\collab-mode\scripts\run_codex.ps1" -WorkDir (Get-Location).Path -Effort medium -PromptFile $promptPath
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\collab-mode\scripts\run_codex.ps1" -WorkDir (Get-Location).Path -Effort medium -ResumeId $sessionId -PromptFile $followUpPath
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\collab-mode\scripts\ask_deepseek.ps1" -PromptFile $questionPath
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\skills\collab-mode\scripts\run_codex.ps1" -WorkDir (Get-Location).Path -Effort medium -Sandbox read-only -Review -Uncommitted
```

首次使用时，若 `DEEPSEEK_API_KEY` 尚未配置，DeepSeek 脚本会在交互式 Windows 桌面自动弹出输入框。非交互环境预先设置环境变量，并用 `-NoPrompt` 禁用弹窗。
