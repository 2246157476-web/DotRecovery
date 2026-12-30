param([ValidateSet('Status','Manual','Remove')][string]$Action='Status')
$ErrorActionPreference='Stop'
try{
    if($Action -eq 'Remove'){& "$PSScriptRoot\Setup.ps1" -Remove}
    else{
        & "$PSScriptRoot\Recover.ps1" -Mode $Action
        if($Action -eq 'Status'){
            Get-ScheduledTaskInfo -TaskName DotRecovery-261218 | Format-List LastRunTime,LastTaskResult,NextRunTime
            if(Test-Path "$PSScriptRoot\Recovery.log"){Get-Content "$PSScriptRoot\Recovery.log" -Tail 3}
        }
    }
}finally{if([Environment]::UserInteractive -and ![Console]::IsInputRedirected){$null=Read-Host '按回车关闭'}}
