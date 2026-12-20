# Run from a clean checkout in PowerShell 7 with Node and the Luau CLI available.
[CmdletBinding()]param([string]$OutputDirectory=(Join-Path $PSScriptRoot 'dist'))
$ErrorActionPreference='Stop'
$version=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VERSION')).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+-alpha\.\d+$') {throw 'Unexpected release number'}
& node (Join-Path $PSScriptRoot 'check.mjs')
if ($LASTEXITCODE -ne 0) {throw 'Offline tests failed'}
$runtime=@{
    'coop-deliveries'='client.luau config.luau CREDITS.txt resource.toml server.luau'
    'coop-repo'='case.luau client.luau server.luau field-server.luau field.luau shift.luau resource.toml ui/board.js ui/index.html ui/board.css'
    'friends-wardrobe'='client.luau server.luau garments.luau KEROSENE-LICENSE models.json NOTICE.md resource.toml ui/garments.js ui/index.html ui/menu.js ui/models.js ui/style.css'
    'dealership'='client.luau server.luau catalog.luau KEROSENE-LICENSE GPL-3.0.txt NOTICE.md resource.toml ui/index.html ui/menu.js ui/style.css'
}
$entries=@('VICE-LIFE.md')
foreach($mod in ($runtime.Keys | Sort-Object)){
    foreach($file in $runtime[$mod].Split(' ')){$entries+="resources/$mod/$file"}
}
$guide=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VICE-LIFE.md'))
if(-not $guide.Contains("Vice-Life-$version.zip")){throw 'Update the version in the install guide'}
$buffer=[IO.MemoryStream]::new()
$archive=[IO.Compression.ZipArchive]::new($buffer,[IO.Compression.ZipArchiveMode]::Create,$true)
try{
    foreach($name in $entries){
        $data=[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $name))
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
        if($hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $name)).Hash){throw "Mismatch at $name"}
    }
}finally{$archive.Dispose()}
$dest=[IO.Directory]::CreateDirectory([IO.Path]::GetFullPath($OutputDirectory)).FullName
$target=Join-Path $dest "Vice-Life-$version.zip"
$buffer.Position=0
if((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -InputStream $buffer).Hash){
    throw 'A different ZIP already exists. Use a new version or a clean output directory.'
}
[IO.File]::WriteAllBytes($target,$buffer.ToArray())
$buffer.Dispose()
Write-Output "Verified $($entries.Count) entries in $target"
Write-Output (Get-FileHash -LiteralPath $target).Hash
