$ErrorActionPreference='Stop'
. "$PSScriptRoot\Window.ps1"
$time=[datetime]::UtcNow.AddSeconds(-23)
$t=@{Start=$time;MainId=111;Session=1;Folder='demo';Build='26.1218.14179.0'}
$proof=@{Verified=$true;AllMissing=$true;Folder='demo';Created=$time.AddSeconds(6);VerifiedAt=$time.AddSeconds(18)}
$p=@{Born=$time.AddSeconds(5);ParentId=111;ParentBorn=$time;SessionId=1}
foreach($case in 'fresh','lastSecond','at60','late','wrongParent','reusedPid','partial','notVerified','differentConfig','newVersion','differentSession','newExecutor'){
 $a=$t.Clone();$b=$proof.Clone();$c=$p.Clone();$sec=23
 switch($case){
 'lastSecond' {$sec=59.9}
 'at60' {$sec=60}
 'late' {$sec=61}
 'wrongParent' {$c.ParentId=222}
 'reusedPid' {$c.ParentBorn=$time.AddSeconds(-1)}
 'partial' {$b.AllMissing=$false}
 'notVerified' {$b.Verified=$false}
 'differentConfig' {$b.Folder='other'}
 'newVersion' {$a.Build='27.0'}
 'differentSession' {$c.SessionId=2}
 'newExecutor' {$c.Born=$time.AddSeconds(20)}
 }
 if((Test-Window $a $b $c $time.AddSeconds($sec)) -ne ($case -in 'fresh','lastSecond')){throw $case}
 "PASS $case"
}
$test=Join-Path $env:TEMP ('DotWindow-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $test
try{
 Copy-Item -LiteralPath "$PSScriptRoot\Window.ps1" -Destination $test
 . "$test\Window.ps1"
 $t.Folder=$test
 if(!(Reserve-Once $t) -or (Reserve-Once $t)){throw 'repeat'}
 $t.Folder=(New-Item -ItemType Directory -Path "$test\other").FullName
 if(Reserve-Once $t){throw 'repeat launch'}
 $t.Folder=$test;$t.MainId=222
 if(Reserve-Once $t){throw 'repeat config'}
 "PASS single-use locks"
}finally{
 if((Split-Path $test -Parent) -eq $env:TEMP -and (Split-Path $test -Leaf) -match '^DotWindow-[a-f0-9]{32}$'){Remove-Item -LiteralPath $test -Recurse -Force}
}
