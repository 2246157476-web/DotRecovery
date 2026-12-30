# DotRecovery
[中文说明](README.zh-CN.md)

Unofficial Windows workaround for **Microsoft Store ChatGPT (OpenAI.Codex) 26.1218.14179.0 only**. Community reference for the missing configuration fields: [openai/codex#68632](https://github.com/openai/codex/issues/68632). The scripts and scheduling logic here are independent. No OpenAI endorsement.

**Leave the first 60 seconds after every ChatGPT launch free of computer tasks.** The tool may stop the remote executor once, disconnecting the session and interrupting active work even if child processes exist. It cannot prove idleness. If you cannot reserve that minute, do not install.

## Before installation

Use a private, non-synced directory writable only by trusted users. Review all seven scripts. Run as the signed-in user, without elevation. Keep ChatGPT open with remote access already configured. In PowerShell, from the script folder, check the package and locate the bundled PowerShell 7:

```powershell
Get-AppxPackage OpenAI.Codex | Select-Object Version,SignatureKind
Get-AppxPackage OpenAI.CodexPrimaryRuntime* | ForEach-Object {
    $exe = Join-Path $_.InstallLocation 'dependencies\native\powershell\pwsh.exe'
    if ($_.SignatureKind -eq 'Store' -and (Test-Path -LiteralPath $exe)) { $exe }
}
```

Set `$ps7` to a quoted path printed above. Setup requires the bundled runtime in the standard WindowsApps location on drive C. If none is listed, policy blocks execution, or another installation owns the task, stop. Do not weaken execution policy. Run each command separately:

```powershell
& $ps7 -NoProfile -File .\TestWindow.ps1
& $ps7 -NoProfile -File .\Test.ps1
& $ps7 -NoProfile -File .\Recover.ps1 Status
```

TestWindow uses synthetic timing and lock data. Test reads the latest local generated template and manifest, checks their fingerprints and uses disposable local fixtures. No templates ship here. Expect 13 and 7 passes respectively and three status flags. A missing status, error or template mismatch means stop. Even on the same version, installation-specific values may change the hash. Do not edit the checks to force a match.

## Install and use

Run `& $ps7 -NoProfile -File .\Setup.ps1` once. Keep the folder in place. The limited interactive task DotRecovery-261218 runs at sign-in and roughly every 30 seconds. It checks the current launch's unique newest generated unified-computer-use folder, package identity, version and template. It backs up .mcp.json beside the original, adds USERPROFILE to env_vars, supplies cwd = workspace and creates the workspace directory only where missing. Same-directory file replacement and directory creation are separate operations. No changes to Windows permissions or network settings.

Automatic refresh requires all three missing together, a verified repair, a stable replacement, one matching remote executor and ChatGPT parent, matching session and timestamps, and less than 60 seconds since launch. Per-launch and per-config locks prevent retries. The scheduler can miss the window. ChatGPT handles respawn. Test with Calculator after the first minute.

Shortcuts: 检查状态 (status), 手动恢复 (manual recovery, confirm only when idle), 卸载自动检查 (uninstall). Review Recovery.log locally. Keep logs, backups, locks and shortcuts private. Scripts do not upload data. A successful task exit does not prove remote control works.

## Remove

Use 卸载自动检查 or run `& $ps7 -NoProfile -File .\Setup.ps1 -Remove` from the same folder with the same runtime. If it was removed, delete only DotRecovery-261218 in Task Scheduler. Verify removal before deleting the tool folder. Generated files, backups and repairs remain. Never reuse a previous session's configuration. Remove this workaround when changing versions.
