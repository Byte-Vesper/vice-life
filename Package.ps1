# Run from a clean checkout in PowerShell 7 with Node and the Luau CLI available.
[CmdletBinding()]param([string]$OutputDirectory=(Join-Path $PSScriptRoot 'dist'))
$ErrorActionPreference='Stop'
$version=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VERSION')).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+-alpha\.\d+$') {throw 'Unexpected release number'}
& node (Join-Path $PSScriptRoot 'check.mjs')
if ($LASTEXITCODE -ne 0) {throw 'Offline tests failed'}
$runtime=@{
    'vice-places'='CREDITS.txt break-client.luau picnic.luau client.luau evening.luau getaway.luau getaway-client.luau house.luau lane.luau lift.luau one-pin.luau phone.luau pin.luau pin-book.luau resource.toml server.luau shops.luau street.luau street-client.luau sunset-store.luau sunset.luau ui/evening.css ui/evening.js ui/index.html'
    'coop-deliveries'='CREDITS.txt client.luau config.luau mobile.luau resource.toml server.luau sunrise.luau ui/index.html ui/keys.js ui/menu.js ui/style.css ui/vice.css yard.luau'
    'coop-repo'='CREDITS.txt case.luau client.luau dispatch.luau field-server.luau field.luau last-key.luau last-stop.luau owners.luau resource.toml roadside-client.luau roadside.luau server.luau shift.luau sunday.luau transfer.luau ui/board.css ui/board.js ui/index.html white-glove.luau'
    'friends-wardrobe'='KEROSENE-LICENSE NOTICE.md client.luau counter.luau garments.luau models.json resource.toml server.luau ui/garments.js ui/index.html ui/keys.js ui/menu.js ui/models.js ui/style.css ui/vice.css'
    'dealership'='GPL-3.0.txt KEROSENE-LICENSE NOTICE.md client.luau resource.toml server.luau ui/index.html ui/keys.js ui/menu.js ui/style.css ui/vice.css'
}
$entries=@('VICE-LIFE.md')
foreach($mod in ($runtime.Keys | Sort-Object)){
    foreach($file in $runtime[$mod].Split(' ')){$entries+="resources/$mod/$file"}
}
$guide=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VICE-LIFE.md'))
if(-not $guide.Contains("Vice-Life-$version.zip")){throw 'Update the version in the install guide'}
function Write-ViceLifeArchive([string]$BasePath,[string[]]$Entries,[string]$Filename){
    $buffer=[IO.MemoryStream]::new()
    $archive=[IO.Compression.ZipArchive]::new($buffer,[IO.Compression.ZipArchiveMode]::Create,$true)
    try{
        foreach($name in $entries){
            $data=[IO.File]::ReadAllBytes((Join-Path $BasePath $name))
            if(-not $data.Length){throw "Empty file $name"}
            $entry=$archive.CreateEntry($name)
            $entry.LastWriteTime=[DateTimeOffset]::new(2026,12,20,0,0,0,[TimeSpan]::Zero)
            $stream=$entry.Open()
            try{$stream.Write($data,0,$data.Length)}finally{$stream.Dispose()}
        }
    }finally{$archive.Dispose()}
    $buffer.Position=0
    $archive=[IO.Compression.ZipArchive]::new($buffer,[IO.Compression.ZipArchiveMode]::Read,$true)
    try{
        if($archive.Entries.Count -ne $entries.Count){throw 'Incorrect ZIP entry count'}
        foreach($name in $entries){
            $stream=$archive.GetEntry($name).Open()
            try{$hash=(Get-FileHash -InputStream $stream).Hash}finally{$stream.Dispose()}
            if($hash -ne (Get-FileHash -LiteralPath (Join-Path $BasePath $name)).Hash){throw "Mismatch at $name"}
        }
    }finally{$archive.Dispose()}
    $dest=[IO.Directory]::CreateDirectory([IO.Path]::GetFullPath($OutputDirectory)).FullName
    $target=Join-Path $dest $Filename
    $buffer.Position=0
    if((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -InputStream $buffer).Hash){
        throw 'A different ZIP already exists. Use a new version or a clean output directory.'
    }
    [IO.File]::WriteAllBytes($target,$buffer.ToArray())
    $buffer.Dispose()
    Write-Output "Verified $($entries.Count) entries in $target"
    Write-Output (Get-FileHash -LiteralPath $target).Hash
}
Write-ViceLifeArchive $PSScriptRoot $entries "Vice-Life-$version.zip"
$archives=@("Vice-Life-$version.zip")
# Only package changed files from the explicit runtime allowlist.
$baseline=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'tests/upgrade-manifest.json') -Raw | ConvertFrom-Json -AsHashtable
$hashes=@{}
foreach($path in $entries){
    if($path.StartsWith('resources/')){$hashes[$path]=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $path)).Hash}
}
foreach($from in 16..26){
    $prior=$baseline[[string]$from].files
    if(!$prior){throw "Missing baseline for Alpha $from"}
    $patch=@($hashes.Keys | Where-Object { $prior[$_] -ne $hashes[$_] } | Sort-Object)
    $name="Vice-Life-Alpha-$from-to-27.zip"
    Write-ViceLifeArchive $PSScriptRoot $patch $name
    $archives+=$name
}
$lines=foreach($name in $archives){
    (Get-FileHash -LiteralPath (Join-Path $OutputDirectory $name)).Hash.ToLowerInvariant()+"  $name"
}
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'SHA256SUMS.txt'),($lines -join "`n")+"`n",[Text.UTF8Encoding]::new($false))
