$ErrorActionPreference='Stop'
. "$PSScriptRoot\Config.ps1"
$src=(Get-LatestFolder $base).FullName
$orig=[IO.File]::ReadAllText((Join-Path $src '.mcp.json'))
$null=Get-ConfigState $orig
$clean=$orig.Replace([string][char]13,'').TrimEnd() -creplace ',\n        "USERPROFILE"','' -creplace ',\n      "cwd": "workspace"',''
$full=$clean.Replace('"CODEX_WINDOWS_REGISTERED_CORE"','"CODEX_WINDOWS_REGISTERED_CORE",'+[char]10+'        "USERPROFILE"') -creplace '(\n      \})(\n    \}\n  \}\n\}\s*\z)',('$1,'+[char]10+'      "cwd": "workspace"$2')
$root=Join-Path $env:TEMP ('DotFixture-'+[guid]::NewGuid().ToString('N'))
$testFolder=Join-Path $root ('b'*64)
$path=Join-Path $testFolder '.mcp.json'
$workspace=Join-Path $testFolder 'workspace'
$bak=Join-Path $testFolder '.mcp.json.backup-DotRecovery'
try{
    $null=New-Item -ItemType Directory -Path "$testFolder\.codex-plugin" -Force
    $testFolder=(Get-LatestFolder $root).FullName
    Copy-Item -LiteralPath "$src\.codex-plugin\plugin.json" -Destination "$testFolder\.codex-plugin\plugin.json"
    foreach($case in 'normal','missing','cwdOnly','profileOnly','directoryOnly','conflict','otherVersion'){
        if(Test-Path $bak){Remove-Item -LiteralPath $bak}
        if(Test-Path $workspace){[IO.Directory]::Delete($workspace)}
        $build=$version
        $data=$full
        switch($case){
            'normal' {$null=New-Item -ItemType Directory -Path $workspace}
            'missing' {$data=$clean}
            'cwdOnly' {$data=$full -creplace ',\n      "cwd": "workspace"',''}
            'profileOnly' {$data=$full -creplace ',\n        "USERPROFILE"',''}
            'conflict' {$data=$full.Replace('"cwd": "workspace"','"cwd": "other"')}
            'otherVersion' {$data=$clean;$build='26.1220.0.0'}
        }
        [IO.File]::WriteAllText($path,$data,$utf)
        $proof=@{}
        try{$status=Repair-GeneratedConfig $root $testFolder $build -Proof $proof}catch{if($_.Exception.Message -ne 'Template'){throw};$status='Conflict'}
        $expect=switch($case){'normal'{'Healthy'};'conflict'{'Conflict'};'otherVersion'{'OtherVersion'};default{'Repaired'}}
        if($status -ne $expect){throw "$case outcome"}
        if($status -eq 'Repaired'){
            if([IO.File]::ReadAllText($bak) -cne $data -or [IO.File]::ReadAllText($path) -cne $full -or !(Test-Path $workspace -PathType Container) -or (Repair-GeneratedConfig $root $testFolder $build) -ne 'Healthy'){throw "$case verify"}
        }elseif((Test-Path $bak) -or [IO.File]::ReadAllText($path) -cne $data -or ((Test-Path $workspace) -ne ($case -eq 'normal'))){throw "$case write"}
        if([bool]$proof.AllMissing -ne ($case -eq 'missing') -or [bool]$proof.Verified -ne ($status -eq 'Repaired')){throw 'proof'}
        "PASS $case $status"
    }
}finally{
    if((Split-Path $root -Parent) -eq $env:TEMP -and (Split-Path $root -Leaf) -match '^DotFixture-[a-f0-9]{32}$'){
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}

