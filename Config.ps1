$version='26.1218.14179.0'
$family='OpenAI.Codex_2p2nqsd0c76g0'
$base=Join-Path $env:LOCALAPPDATA "Packages\$family\LocalCache\Roaming\Codex\web\Codex\executor-plugins\unified-computer-use"
$utf=[Text.UTF8Encoding]::new($false,$true)
function Assert-RegularPath($path){
    $item=Get-Item -Force -LiteralPath $path -ErrorAction Stop
    while($item){
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Link'}
        if($item -is [IO.FileInfo]){$item=$item.Directory}else{$item=$item.Parent}
    }
}
function Get-LatestFolder($root){
    Assert-RegularPath $root
    $dirs=@(Get-ChildItem -LiteralPath $root -Directory -Force | Sort-Object CreationTimeUtc -Descending)
    if(!$dirs.Count -or $dirs[0].Name -cnotmatch '^[0-9a-f]{64}$' -or ($dirs.Count -gt 1 -and $dirs[0].CreationTimeUtc -eq $dirs[1].CreationTimeUtc)){throw 'Ambiguous'}
    Assert-RegularPath $dirs[0].FullName
    return $dirs[0]
}
function Get-ConfigState([string]$text){
    $s=$text.Replace([string][char]13,'').TrimEnd()
    $cfg=($text | ConvertFrom-Json -AsHashtable -ErrorAction Stop).mcpServers.cua_repl
    $pipe=$cfg.env.SKY_CUA_NATIVE_PIPE_DIRECTORY
    if($pipe -cnotmatch 'codex-computer-use-[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'){throw 'Pipe'}
    $clean=$s -creplace ',\n        "USERPROFILE"','' -creplace ',\n      "cwd": "workspace"','' -creplace 'codex-computer-use-[a-f0-9-]{36}', 'codex-computer-use-GUID'
    $digest=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($utf.GetBytes($clean)))
    if($digest -cne '67936F67B09E34B507839740CFC61B3CCE5F8038BDEA75593B927BBBB0E6523D'){throw 'Template'}
    $hasProfile=$cfg.env_vars -ccontains 'USERPROFILE'
    $hasCwd=$cfg.Contains('cwd')
    if(($hasCwd -and $cfg.cwd -cne 'workspace') -or @($cfg.env_vars|Where-Object {$_ -eq 'USERPROFILE'}).Count -gt 1){throw 'Conflict'}
    return @{Profile=$hasProfile;Cwd=$hasCwd}
}
function Repair-GeneratedConfig($root,$folder,$build,[switch]$Live,[hashtable]$Proof){
    if($build -cne $version){return 'OtherVersion'}
    $p=Join-Path $folder '.mcp.json'
    $w=Join-Path $folder 'workspace'
    $meta=Join-Path $folder '.codex-plugin\plugin.json'
    Assert-RegularPath $p
    Assert-RegularPath $meta
    if((Get-FileHash -LiteralPath $meta).Hash -ne '9F398AE9C39F04345AD7A141547B032731C6D99B04DFDF4243C08A605117FF8E'){throw 'Manifest'}
    if((Get-Item -LiteralPath $p -Force).Length -gt 20000){throw 'Size'}
    $created=(Get-Item -Force -LiteralPath $p).CreationTimeUtc
    $bytes=[IO.File]::ReadAllBytes($p)
    $text=$utf.GetString($bytes)
    $state=Get-ConfigState $text
    $exists=Test-Path -LiteralPath $w
    if($exists){
        Assert-RegularPath $w
        if(![IO.Directory]::Exists($w)){throw 'WorkspaceConflict'}
    }
    if($exists -and $state.Profile -and $state.Cwd){return 'Healthy'}
    $new=$text
    $nl=if($text.Contains("`r")){"`r`n"}else{"`n"}
    if(!$state.Profile){$new=$new.Replace('"CODEX_WINDOWS_REGISTERED_CORE"','"CODEX_WINDOWS_REGISTERED_CORE",'+$nl+'        "USERPROFILE"')}
    if(!$state.Cwd){$new=$new -creplace '(\r?\n      \})(\r?\n    \}\r?\n  \}\r?\n\}\s*\z)',('$1,'+$nl+'      "cwd": "workspace"$2')}
    $check=Get-ConfigState $new
    if(!$check.Cwd -or !$check.Profile){throw 'Patch'}
    if($Live){
        $current=Get-CurrentTarget
        if($current.Folder -cne $folder){throw 'Changed'}
    }
    if((Get-LatestFolder $root).FullName -cne $folder){throw 'Changed'}
    $backup=Join-Path $folder '.mcp.json.backup-DotRecovery'
    if(Test-Path -LiteralPath $backup){throw 'AlreadyAttempted'}
    $tmp=Join-Path $folder ('.restore-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try{
        [IO.File]::Copy($p,$backup,$false)
        $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))
        if((Get-FileHash -LiteralPath $backup).Hash -ne $hash){throw 'Backup'}
        if(!$exists){$null=New-Item -ItemType Directory -Path $w -ErrorAction Stop}
        Assert-RegularPath $w
        if($text -cne $new){
            [IO.File]::WriteAllText($tmp,$new,$utf)
            if((Get-FileHash -LiteralPath $p).Hash -ne $hash -or (Get-LatestFolder $root).FullName -cne $folder){throw 'Changed'}
            [IO.File]::Move($tmp,$p,$true)
        }
        if($utf.GetString([IO.File]::ReadAllBytes($p)) -cne $new){throw 'Verify'}
        if($null -ne $Proof){
            $Proof.AllMissing=(!$exists -and !$state.Profile -and !$state.Cwd)
            $Proof.Folder=$folder
            $Proof.Created=$created
            $Proof.Hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($utf.GetBytes($new)))
            $Proof.VerifiedAt=[datetime]::UtcNow
            $Proof.Verified=$true
        }
        return 'Repaired'
    }finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}


