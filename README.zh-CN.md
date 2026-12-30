# DotRecovery
[English](README.md)

仅适用于 Microsoft Store 版 Windows ChatGPT（OpenAI.Codex）**26.1218.14179.0**。本项目由社区独立开发，未经 OpenAI 官方背书。缺项修复思路参考 [openai/codex#68632](https://github.com/openai/codex/issues/68632)。

**每次启动 ChatGPT 后，第一分钟不要安排电脑任务。** 工具无法证明执行器空闲。即使有子进程，在严格条件下仍可能停止一次远程执行器，导致短暂断线、任务中断或未保存的工作丢失。不能预留这一分钟时请勿安装。

## 安装前

将文件保存在仅受信任用户可写、不参与同步的固定私人目录，先审阅七份脚本。使用当前用户普通权限，保持已配置远程访问的 ChatGPT 运行。在脚本目录打开 PowerShell，检查版本并查找内置 PowerShell 7。

```powershell
Get-AppxPackage OpenAI.Codex | Select-Object Version,SignatureKind
Get-AppxPackage OpenAI.CodexPrimaryRuntime* | ForEach-Object {
    $exe = Join-Path $_.InstallLocation 'dependencies\native\powershell\pwsh.exe'
    if ($_.SignatureKind -eq 'Store' -and (Test-Path -LiteralPath $exe)) { $exe }
}
```

将上面输出的一个完整路径加引号赋给 `$ps7`。安装器仅接受 C 盘标准 WindowsApps 目录内的配套运行时。若没有匹配项、执行策略阻止运行或已有其他安装占用任务名，请停止。不要放宽执行策略。逐条执行下列检查。

```powershell
& $ps7 -NoProfile -File .\TestWindow.ps1
& $ps7 -NoProfile -File .\Test.ps1
& $ps7 -NoProfile -File .\Recover.ps1 Status
```

TestWindow 使用模拟时间和一次性锁，预期 13 项通过。Test 读取本地最新生成的配置和清单，核对指纹并在临时目录测试，预期 7 项通过。发布目录不含模板。状态检查应显示三个字段。若报错、无状态输出或模板不匹配，请停止。同版本在不同电脑上也可能因路径等差异无法匹配，不要修改校验值强行运行。

## 安装与使用

运行一次 `& $ps7 -NoProfile -File .\Setup.ps1`，安装后不要移动目录。任务 DotRecovery-261218 以当前用户受限权限在登录时及约每 30 秒运行。它核对包身份、版本、模板和本次启动唯一最新的 unified-computer-use 生成目录。在原目录备份 .mcp.json，仅补齐 env_vars 中的 USERPROFILE、值为 workspace 的 cwd 和缺失的 workspace 目录。目录创建和同目录原子文件替换是独立步骤。不会修改系统权限或网络设置。

自动刷新要求三项同时缺失、修复验证成功、替换文件稳定、执行器唯一、父进程与会话及创建时间匹配，且启动未满 60 秒。启动锁和配置锁防止重复停止。调度延迟可能错过窗口。由 ChatGPT 自动拉起执行器。第一分钟后可用计算器验证远程截图。

双击“检查状态”查看状态。仍超时时仅在任务空闲时使用“手动恢复”并确认。任务返回 0 不代表远程操作一定可用。脚本不上传数据。请勿公开 Recovery.log、备份、锁文件或快捷方式。

## 卸载

双击“卸载自动检查”，或从原目录用同一运行时执行 `& $ps7 -NoProfile -File .\Setup.ps1 -Remove`。若运行时已移除，可在任务计划程序中仅删除 DotRecovery-261218。确认任务移除后再删除工具目录。已修复的配置、其备份和生成目录内文件会保留。不要跨会话复用旧配置。更新客户端版本后请卸载本工具。
