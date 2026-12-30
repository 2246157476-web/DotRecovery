function Test-Window($t,$proof,$p,$now){
 if(!$t -or !$p -or !$proof.AllMissing -or !$proof.Verified -or $t.Folder -cne $proof.Folder -or $t.Build -cne '26.1218.14179.0'){return $false}
 $age=($now-$t.Start).TotalSeconds
 return ($age -ge 0 -and $age -lt 60 -and $p.ParentId -eq $t.MainId -and $p.ParentBorn -eq $t.Start -and $p.SessionId -eq $t.Session -and $p.Born -ge $t.Start -and $p.Born -le $proof.Created -and $proof.Created -le $proof.VerifiedAt -and $proof.VerifiedAt -le $now)
}
function Get-Stamp($t,$proc){
 $main=Get-Process -Id $t.MainId
 $row=Get-CimInstance Win32_Process -Filter "ProcessId=$($proc.Id)"
 if($main.StartTime.ToUniversalTime() -ne $t.Start -or $main.Path -ne "$($t.App)\ChatGPT.exe" -or $main.SessionId -ne $t.Session -or $row.ParentProcessId -ne $main.Id -or $row.CommandLine -notmatch '\sexec-server\s+(?:.*?\s)?--remote\s+\S+' -or $row.CommandLine -notmatch '\s--environment-id\s+\S+' -or $row.ExecutablePath -ne "$($t.App)\resources\codex.exe" -or $proc.HasExited){throw 'NotRemote'}
 return @{ParentId=$main.Id;ParentBorn=$main.StartTime.ToUniversalTime();Born=$proc.StartTime.ToUniversalTime();SessionId=$proc.SessionId}
}
function Reserve-Once($t){
 $guard=Join-Path $PSScriptRoot "launch-$($t.Start.Ticks)-$($t.MainId).once"
 $mark=Join-Path $t.Folder '.DotRecovery-refreshed'
 if((Test-Path -LiteralPath $guard) -or (Test-Path -LiteralPath $mark)){return $false}
 [IO.File]::Open($guard,'CreateNew','Write','None').Dispose()
 [IO.File]::Open($mark,'CreateNew','Write','None').Dispose()
 return $true
}
function Invoke-StartupRefresh($t,$proof){
 $skip='自动刷新跳过，若仍超时请在空闲时手动恢复。'
 if(!$proof.AllMissing){return "$skip 非三项同时缺失"}
 if(!$proof.Verified){return "$skip 修复未验证"}
 if(([datetime]::UtcNow-$t.Start).TotalSeconds -ge 60){return "$skip 已满60秒"}
 $proc=Get-Executor $t
 $p=Get-Stamp $t $proc
 if(!(Test-Window $t $proof $p ([datetime]::UtcNow))){return "$skip 首次校验失败：父进程、会话或原始生成时间不匹配"}
 # Atomic replacement changes CreationTimeUtc. Retain original five-second settling rule.
 $written=(Get-Item -LiteralPath (Join-Path $t.Folder '.mcp.json') -Force).CreationTimeUtc
 $delay=[math]::Ceiling(5100-([datetime]::UtcNow-$written).TotalMilliseconds)
 if($delay -gt 5200){return "$skip 文件时间异常"}
 if($delay -gt 0){
    if(([datetime]::UtcNow.AddMilliseconds($delay)-$t.Start).TotalSeconds -ge 60){return "$skip 等待文件稳定将超出60秒"}
    Start-Sleep -Milliseconds $delay
 }
 if(([datetime]::UtcNow-$t.Start).TotalSeconds -ge 60){return "$skip 文件稳定后已满60秒"}
 $again=Get-CurrentTarget
 if(!$again){return "$skip 二次身份校验无结果，检查版本、目录及文件年龄"}
 if($again.Born -ne $written){return "$skip 修复后文件被再次替换"}
 if(!$again -or $again.Folder -cne $t.Folder -or $again.Start -ne $t.Start -or $again.MainId -ne $t.MainId -or $again.App -ne $t.App -or $again.Session -ne $t.Session){return "$skip 二次校验时主进程或配置目录变更"}
 $path=Join-Path $t.Folder '.mcp.json'
 Assert-RegularPath $path
 Assert-RegularPath (Join-Path $t.Folder 'workspace')
 if(![IO.Directory]::Exists((Join-Path $t.Folder 'workspace')) -or (Get-FileHash -LiteralPath $path).Hash -ne $proof.Hash){return "$skip 工作目录或修复后哈希不一致"}
 $last=Get-Executor $again
 if($last.Id -ne $proc.Id -or $last.StartTime -ne $proc.StartTime -or $proc.HasExited){return "$skip 执行器已更换或退出"}
 $p=Get-Stamp $again $proc
 if(!(Test-Window $again $proof $p ([datetime]::UtcNow)) -or !(Reserve-Once $again)){return "$skip 最终时间身份不符合或一次性锁已存在"}
 if($proc.HasExited -or !(Test-Window $again $proof $p ([datetime]::UtcNow))){return '已保守跳过，已锁定本次启动。'}
 Stop-Process -InputObject $proc -ErrorAction Stop
 for($i=0;$i -lt 12;$i++){
    Start-Sleep -Seconds 1
    try{$next=Get-Executor $t; $null=Get-Stamp $t $next}catch{continue}
    if($next.Id -ne $proc.Id){return "启动期刷新 $($proc.Id) -> $($next.Id)，未测试远程操作。"}
 }
 return '已停止一次，未确认自动拉起，不会再试。'
}

