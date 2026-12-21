
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path

$dist=Join-Path $root 'dist'
if(!(Test-Path -LiteralPath $dist)){$dist=Join-Path $root 'downloads'}
$baseline=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'upgrade-manifest.json') -Raw | ConvertFrom-Json -AsHashtable
function Assert-PinnedFile([string]$Path,[string]$Digest) {
    if((Get-FileHash -LiteralPath $Path).Hash -ne $Digest){throw "Unrecognized file $Path"}
}

function Read-ViceArchive([string]$Path,[string]$Prefix='') {
    $zip=[IO.Compression.ZipFile]::OpenRead($Path)
    $files=@{}
    try{
        foreach($item in $zip.Entries){
            $name=$Prefix+$item.FullName
            if($files.ContainsKey($name) -or $name -match '\.\.' -or $name -notmatch '^(VICE-LIFE\.md|resources/(coop-repo|coop-deliveries|dealership|friends-wardrobe|vice-places)/(ui/)?[a-zA-Z0-9._-]+)$'){throw "Unexpected path $name"}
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
if($checks.Count -ne 5){throw 'Unexpected checksum count'}
foreach($line in $checks){
    $hash,$name=$line -split '  '
    if($name -notmatch '^[a-zA-Z0-9.-]+\.zip$'){throw 'Invalid checksum path'}
    Assert-PinnedFile (Join-Path $dist $name) $hash
}
$full=Read-ViceArchive (Join-Path $dist 'Vice-Life-0.23.0-alpha.20.zip')
if($full.Count -ne 77){throw 'Incorrect package size'}
$cases=@(
    @{from=16;pkg='0.19.0-alpha.16';size=17;digest='5b5ab7c4de9117b33db6548e803f2408fd5778761c6f13f3bc2fd493634c48b9'},
    @{from=17;pkg='0.20.0-alpha.17';size=15;digest='4ed93f8ef72dc724b217a3b1cae6c927f57a1ca7d0d01d01df2fe5408bda82db'},
    @{from=18;pkg='0.21.0-alpha.18';size=8;digest='7454e34345202bfecdbd8a48f64c3e4b519b5bd7340453548a53951da367823b'},
    @{from=19;pkg='0.22.0-alpha.19';size=4;digest='0263e53d88204c913587a6dd2aaedb5c27b38b9129e08e7a8082eadc516d7701'}
)
foreach($case in $cases){
    $from=$case.from
    $old=Join-Path $root "../alpha-$from/dist/Vice-Life-$($case.pkg).zip"
    $record=$baseline[[string]$from]
    if($record.archive -ne $case.digest){throw "Wrong baseline for Alpha $from"}
    $prior=$record.files
    if(Test-Path -LiteralPath $old){
        Assert-PinnedFile $old $case.digest
        $source=Read-ViceArchive $old
        if($source.Count -ne $prior.Count){throw "Wrong entry count for Alpha $from"}
        foreach($k in $source.Keys){if($source[$k] -ne $prior[$k]){throw "Baseline mismatch $k"}}
        $prior=$source
    }
    $patch=Read-ViceArchive (Join-Path $dist "Vice-Life-Alpha-$from-to-20.zip")
    if($patch.Keys | Where-Object { -not $_.StartsWith('resources/vice-places/') -and $_ -notin @('resources/coop-deliveries/resource.toml','resources/coop-deliveries/server.luau') }){throw 'Unexpected resource change'}
    Assert-ViceUpgrade $prior $full $patch 'resources/' $case.size
    Write-Output "PASS: Alpha $from + $($case.size) files = all 76 runtime files in Alpha 20."
}
