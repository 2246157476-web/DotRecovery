param([switch]$Remove)
$ErrorActionPreference='Stop'
$name='DotRecovery-261218'
$who=[Security.Principal.WindowsIdentity]::GetCurrent().Name
$exe=(Get-Process -Id $PID).Path
if($PSVersionTable.PSVersion.Major -lt 7 -or $exe -notlike 'C:\Program Files\WindowsApps\OpenAI.CodexPrimaryRuntime.*\dependencies\native\powershell\pwsh.exe'){throw 'Use bundled PowerShell 7'}
$argsLine='-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -File "'+$PSScriptRoot+'\Recover.ps1" Check'
$old=Get-ScheduledTask -TaskName $name -TaskPath '\' -ErrorAction SilentlyContinue
if($old -and ($old.Actions.Count -ne 1 -or $old.Actions[0].Arguments -cne $argsLine -or $old.Actions[0].Execute -ne $exe)){throw 'Task name conflict'}
if($Remove){
    if($old){Unregister-ScheduledTask -TaskName $name -TaskPath '\' -Confirm:$false}
    '自动检查已卸载。保留脚本、日志和原配置备份。'
    return
}
if(!$old){
    $action=New-ScheduledTaskAction -Execute $exe -Argument $argsLine -WorkingDirectory $PSScriptRoot
    $first=(Get-Date).AddSeconds(10)
    $offset=New-ScheduledTaskTrigger -Once -At $first.AddSeconds(30) -RepetitionInterval (New-TimeSpan -Minutes 1)
    $trigger=New-ScheduledTaskTrigger -Once -At $first -RepetitionInterval (New-TimeSpan -Minutes 1)
    $login=New-ScheduledTaskTrigger -AtLogOn -User $who
    $principal=New-ScheduledTaskPrincipal -UserId $who -LogonType Interactive -RunLevel Limited
    $settings=New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Seconds 40) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    $null=Register-ScheduledTask -TaskName $name -TaskPath '\' -Action $action -Principal $principal -Trigger @($login,$trigger,$offset) -Settings $settings -Description 'DotRecovery: local config check for ChatGPT 26.1218.14179.0 only. One remote refresh only within 60s after launch and verified full repair.'
}
$ws=New-Object -ComObject WScript.Shell
foreach($entry in @('手动恢复','检查状态','卸载自动检查')){
    $shortcut=$ws.CreateShortcut((Join-Path $PSScriptRoot "$entry.lnk"))
    $shortcut.TargetPath=$exe
    $shortcut.WorkingDirectory=$PSScriptRoot
    $shortcut.Arguments='-NoLogo -NoProfile -File "'+$PSScriptRoot+'\Menu.ps1" '+@{'手动恢复'='Manual';'检查状态'='Status';'卸载自动检查'='Remove'}[$entry]
    $shortcut.Save()
}
'已安装当前用户计划任务和快捷方式。'

