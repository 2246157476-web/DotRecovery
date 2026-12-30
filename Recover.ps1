param([ValidateSet('Check','Manual','Status')][string]$Mode='Check')
$ErrorActionPreference='Stop'
. "$PSScriptRoot\Config.ps1"
. "$PSScriptRoot\Window.ps1"
$log=Join-Path $PSScriptRoot 'Recovery.log'
function Write-Result($message){
    if(Test-Path -LiteralPath $log){
        Assert-RegularPath $log
        if((Get-Content -LiteralPath $log -Tail 1) -like "* | $message"){return}
    }
    Add-Content -LiteralPath $log -Value ("$(Get-Date -Format s) | $message") -Encoding utf8
}
function Get-CurrentTarget{
    $pkg=@(Get-AppxPackage -Name OpenAI.Codex)
    if($pkg.Count -ne 1 -or [string]$pkg[0].Version -cne $version){return}
    $pkg=$pkg[0]
    if($pkg.PackageFamilyName -cne $family -or $pkg.SignatureKind -ne 'Store' -or $pkg.Status -ne 'Ok' -or $pkg.Publisher -ne 'CN=50BDFD77-8903-4850-9FFE-6E8522F64D5B'){throw 'Package'}
    $app=Join-Path $pkg.InstallLocation 'app'
    $sid=[Diagnostics.Process]::GetCurrentProcess().SessionId
    $clients=@(Get-Process ChatGPT -ErrorAction SilentlyContinue | Where-Object {$_.SessionId -eq $sid -and $_.Path -eq "$app\ChatGPT.exe"} | Sort-Object StartTime)
    if(!$clients.Count -or !(Test-Path -LiteralPath $base)){return}
    $dir=Get-LatestFolder $base
    $file=Get-Item -LiteralPath (Join-Path $dir.FullName '.mcp.json') -Force
    if($file.CreationTimeUtc -lt $clients[0].StartTime.ToUniversalTime() -or $dir.CreationTimeUtc -lt $clients[0].StartTime.ToUniversalTime()){return}
    $age=([datetime]::UtcNow-$file.CreationTimeUtc).TotalSeconds
    if($age -lt 5){return}
    [pscustomobject]@{Folder=$dir.FullName;Name=$dir.Name;App=$app;Session=$sid;Born=$file.CreationTimeUtc;Build=[string]$pkg.Version;Start=$clients[0].StartTime.ToUniversalTime();MainId=$clients[0].Id}
}
function Get-Executor($target){
    $list=@(Get-CimInstance Win32_Process -Filter "Name='codex.exe'" | Where-Object {$_.CommandLine -match '(?:^|\s)exec-server\s+(?:.*?\s)?--remote(?:\s|$)'})
    if($list.Count -ne 1){throw 'ExecutorCount'}
    $e=$list[0]
    $parent=Get-Process -Id $e.ParentProcessId
    $proc=Get-Process -Id $e.ProcessId
    $null=$proc.Handle
    if($e.ExecutablePath -ne "$($target.App)\resources\codex.exe" -or $proc.Path -ne $e.ExecutablePath -or $parent.Path -ne "$($target.App)\ChatGPT.exe" -or $parent.StartTime -gt $proc.StartTime -or $parent.SessionId -ne $target.Session -or $proc.SessionId -ne $target.Session -or [math]::Abs(($proc.StartTime-$e.CreationDate).TotalSeconds) -gt 1){throw 'Identity'}
    return $proc
}
function Invoke-ManualRefresh($target,$stamp){
    Add-Type -AssemblyName System.Windows.Forms
    $proc=Get-Executor $target
    if($proc.StartTime.ToUniversalTime() -gt $stamp){return '执行器已在修复后启动，无需再刷新。'}
    $msg="确认没有其他远程任务正在运行？仅停止远程执行器 PID $($proc.Id)，等待 ChatGPT 接管。连接会短暂中断。"
    if([Windows.Forms.MessageBox]::Show($msg,'DotRecovery','YesNo','Warning','Button2') -ne 'Yes'){return '已取消。'}
    $again=Get-CurrentTarget
    if(!$again -or $again.Folder -ne $target.Folder -or (Get-Executor $again).Id -ne $proc.Id -or $proc.HasExited){throw 'Changed'}
    $mark=Join-Path $target.Folder '.DotRecovery-refreshed'
    $null=New-Item -ItemType File -Path $mark -ErrorAction Stop
    $old=$proc.Id
    Stop-Process -InputObject $proc -ErrorAction Stop
    for($i=0;$i -lt 15;$i++){
        Start-Sleep -Seconds 1
        try{$next=Get-Executor $target}catch{continue}
        if($next.Id -ne $old){return "执行器已重新启动，PID $($next.Id)。请在 Dot 验证连接。"}
    }
    return '未确认自动拉起。请检查 ChatGPT 连接，工具不会再停止进程。'
}
$mutex=[Threading.Mutex]::new($false,'Local\DotRecovery-261218')
if(!$mutex.WaitOne(0)){exit 0}
try{
    if(!(Get-Process ChatGPT -ErrorAction SilentlyContinue)){return}
    $t=Get-CurrentTarget
    if(!$t){if($Mode -ne 'Check'){'版本不符或没有本次启动的新配置，未处理。'};return}
    if($Mode -eq 'Status'){
        $s=Get-ConfigState ([IO.File]::ReadAllText((Join-Path $t.Folder '.mcp.json')))
        "USERPROFILE=$($s.Profile) cwd=$($s.Cwd) workspace=$([IO.Directory]::Exists((Join-Path $t.Folder 'workspace')))";return
    }
    $proof=@{}
    $outcome=Repair-GeneratedConfig $base $t.Folder $version -Live -Proof $proof
    $tag=$t.Name.Substring(0,12)
    $backup=Join-Path $t.Folder '.mcp.json.backup-DotRecovery'
    if($outcome -eq 'Repaired'){
        Write-Result "$tag 已修复配置。"
        if($Mode -eq 'Check'){
            $note=Invoke-StartupRefresh $t $proof
            Write-Result "$tag $note"
        }
    }
    if($Mode -eq 'Check'){return}
    if(!(Test-Path -LiteralPath $backup) -or (Test-Path -LiteralPath (Join-Path $t.Folder '.DotRecovery-refreshed'))){'配置完整，无待刷新操作。';return}
    Assert-RegularPath $backup
    $stamp=(Get-Item -LiteralPath $backup -Force).CreationTimeUtc
    $result=Invoke-ManualRefresh $t $stamp
    Write-Result "$tag $result"
    $result
}catch{
    $why=$_.Exception.Message
    if($why -notmatch '^[a-zA-Z]{2,30}$'){$why="Error line $($_.InvocationInfo.ScriptLineNumber)"}
    Write-Result "已安全停止 $why"
    if($Mode -ne 'Check'){Write-Output "未完成 $why"}
    exit 1
}finally{$mutex.ReleaseMutex();$mutex.Dispose()}


