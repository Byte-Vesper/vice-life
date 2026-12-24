
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path

$dist=Join-Path $root 'dist'
if(!(Test-Path -LiteralPath $dist)){$dist=Join-Path $root 'downloads'}
function Assert-PinnedFile([string]$Path,[string]$Digest) {
    if((Get-FileHash -LiteralPath $Path).Hash -ne $Digest){throw "Unrecognized file $Path"}
}

function Read-ViceArchive([string]$Path,[string]$Prefix='') {
    $zip=[IO.Compression.ZipFile]::OpenRead($Path)
    $files=@{}
    try{
        foreach($item in $zip.Entries){
            $name=$Prefix+$item.FullName
            if($files.ContainsKey($name) -or $name -match '\.\.' -or $name -notmatch '^(VICE-LIFE\.md|resources/(coop-repo|coop-deliveries|dealership|friends-wardrobe|vice-places|vice-change|vice-evening)/(ui/)?[a-zA-Z0-9._-]+)$'){throw "Unexpected path $name"}
            $stream=$item.Open()
            try{$files[$name]=(Get-FileHash -InputStream $stream).Hash}finally{$stream.Dispose()}
        }
    }finally{$zip.Dispose()}
    return $files
}
function Assert-ViceUpgrade($Old,$Next,$Patch,[string]$Scope,[int]$Count){
    if($Patch.Count -ne $Count){throw "Incorrect patch size for $Scope"}
    $copy=@{}
    foreach($key in $Old.Keys){$copy[$key]=$Old[$key]}
    foreach($path in $Patch.Keys){
        if(!$path.StartsWith($Scope) -or $copy[$path] -eq $Patch[$path]){throw "Out of scope or redundant $path"}
        $copy[$path]=$Patch[$path]
    }
    foreach($path in ($copy.Keys + $Next.Keys | Sort-Object -Unique)){
        if($path.StartsWith($Scope) -and $copy[$path] -ne $Next[$path]){throw "Upgrade mismatch $path"}
    }
}


$checks=@(Get-Content -LiteralPath (Join-Path $dist 'SHA256SUMS.txt'))
if($checks.Count -ne 2){throw 'Unexpected checksum count'}
foreach($line in $checks){
    $hash,$name=$line -split '  '
    if($name -notmatch '^[a-zA-Z0-9.-]+\.zip$'){throw 'Invalid checksum path'}
    Assert-PinnedFile (Join-Path $dist $name) $hash
}
$prior=Join-Path $root 'downloads/Vice-Life-0.30.0-alpha.27.zip'
Assert-PinnedFile $prior '573a8103a819e7857f1d427133d1e501267c97a6250aeeec01723e9a65669da4'
$full=Read-ViceArchive (Join-Path $dist 'Vice-Life-0.35.0-alpha.32.zip')
$patch=Read-ViceArchive (Join-Path $dist 'Vice-Life-Alpha-27-to-32.zip')
$manifest=Get-Content -LiteralPath (Join-Path $root 'tests/alpha32-files.json') -Raw | ConvertFrom-Json -AsHashtable
if($full.Count -ne 142 -or $manifest.Count -ne 141){throw 'Incorrect file count'}
foreach($name in @($manifest.Keys)+@('VICE-LIFE.md')){
    Assert-PinnedFile (Join-Path $root $name) $full[$name]
    if($name -ne 'VICE-LIFE.md' -and $manifest[$name] -ne $full[$name]){throw "Unrecognized file $name"}
}
Assert-ViceUpgrade (Read-ViceArchive $prior) $full $patch 'resources/' 101
Write-Output 'PASS Alpha 27 + 101 changed files = all 141 Alpha 32 runtime files. Full ZIP and guide checked against source.'
