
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
if($checks.Count -ne 12){throw 'Unexpected checksum count'}
foreach($line in $checks){
    $hash,$name=$line -split '  '
    if($name -notmatch '^[a-zA-Z0-9.-]+\.zip$'){throw 'Invalid checksum path'}
    Assert-PinnedFile (Join-Path $dist $name) $hash
}
$full=Read-ViceArchive (Join-Path $dist 'Vice-Life-0.30.0-alpha.27.zip')
if($full.Count -ne 84){throw 'Incorrect package size'}
$cases=@(
    @{from=16;pkg='0.19.0-alpha.16';size=44;digest='5b5ab7c4de9117b33db6548e803f2408fd5778761c6f13f3bc2fd493634c48b9'},
    @{from=17;pkg='0.20.0-alpha.17';size=43;digest='4ed93f8ef72dc724b217a3b1cae6c927f57a1ca7d0d01d01df2fe5408bda82db'},
    @{from=18;pkg='0.21.0-alpha.18';size=36;digest='7454e34345202bfecdbd8a48f64c3e4b519b5bd7340453548a53951da367823b'},
    @{from=19;pkg='0.22.0-alpha.19';size=36;digest='0263e53d88204c913587a6dd2aaedb5c27b38b9129e08e7a8082eadc516d7701'},
    @{from=20;pkg='0.23.0-alpha.20';size=36;digest='3300935677623abc9e538d51497333db7632c113dcd219ab967893c4fe9caa1b'},
    @{from=21;pkg='0.24.0-alpha.21';size=34;digest='b30db755fd284998be0a5547ec2f156ce38d49d5dc8f26432875d84538161781'},
    @{from=22;pkg='0.25.0-alpha.22';size=32;digest='642c4edc590fcf56649db17f393cecd40a3195ec78b8526cb19a04164877c771'},
    @{from=23;pkg='0.26.0-alpha.23';size=30;digest='871e008d5f6bb28e18af90a427ee701e8782b005b61280ee9f47457f3c09ef8b'},
    @{from=24;pkg='0.27.0-alpha.24';size=25;digest='fea529dbff150cbd445b5475bde42a4421930936ddc27796e8b65029233d7ca2'},
    @{from=25;pkg='0.28.0-alpha.25';size=21;digest='ee09aaeb4bce78fffe3cff91bcdf8094c9687b7fe44e096955d7c4bc99f72013'},
    @{from=26;pkg='0.29.0-alpha.26';size=7;digest='3602e96b708b7cd7c00f5e59be9ec09ce77dfdbea8017172dc28d8bde50ef2f6'}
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
    $patch=Read-ViceArchive (Join-Path $dist "Vice-Life-Alpha-$from-to-27.zip")
    if($patch.Keys | Where-Object { -not $_.StartsWith('resources/vice-places/') -and $_ -notin @('resources/friends-wardrobe/client.luau','resources/friends-wardrobe/resource.toml','resources/friends-wardrobe/ui/menu.js','resources/friends-wardrobe/ui/style.css','resources/coop-repo/roadside.luau','resources/coop-repo/roadside-client.luau','resources/coop-repo/resource.toml','resources/coop-repo/client.luau','resources/coop-repo/shift.luau','resources/coop-repo/transfer.luau','resources/coop-repo/field.luau','resources/coop-repo/field-server.luau','resources/coop-repo/ui/board.js','resources/coop-repo/ui/board.css','resources/coop-deliveries/mobile.luau','resources/coop-deliveries/resource.toml','resources/coop-deliveries/yard.luau','resources/coop-deliveries/client.luau','resources/coop-deliveries/server.luau','resources/dealership/resource.toml','resources/dealership/ui/index.html','resources/dealership/ui/menu.js','resources/dealership/ui/style.css') }){throw 'Unexpected resource change'}
    Assert-ViceUpgrade $prior $full $patch 'resources/' $case.size
    Write-Output "PASS: Alpha $from + $($case.size) files = all 83 runtime files in Alpha 27."
}
