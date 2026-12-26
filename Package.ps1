# Run from a clean checkout in PowerShell 7 with Node and the Luau CLI available.
[CmdletBinding()]param([string]$OutputDirectory=(Join-Path $PSScriptRoot 'dist'))
$ErrorActionPreference='Stop'
$version=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VERSION')).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+-alpha\.\d+$') {throw 'Unexpected release number'}
& node (Join-Path $PSScriptRoot 'check.mjs')
if ($LASTEXITCODE -ne 0) {throw 'Offline tests failed'}
$manifest=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'tests/alpha33-files.json') -Raw | ConvertFrom-Json -AsHashtable
$entries=@('VICE-LIFE.md')+@($manifest.Keys | Sort-Object)
foreach($name in $manifest.Keys){if((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $name)).Hash -ne $manifest[$name]){throw "Unreviewed resource $name"}}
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
$prior=Join-Path $PSScriptRoot 'downloads/Vice-Life-0.35.0-alpha.32.zip'
if((Get-FileHash -LiteralPath $prior).Hash -ne '0719090eb0f390fa897b80d786a94a963732f197666adee8e2837c9158496f91'){throw 'Unknown Alpha 32 archive'}
$zip=[IO.Compression.ZipFile]::OpenRead($prior)
$patch=@{}
foreach($path in $manifest.Keys){$patch[$path]=$true}
try {
    foreach($entry in $zip.Entries){
        $path=$entry.FullName
        if($path -eq 'VICE-LIFE.md'){continue}
        if(!$manifest.Contains($path)){throw "Upgrade would leave an obsolete file at $path"}
        $s=$entry.Open()
        try {if((Get-FileHash -InputStream $s).Hash -eq $manifest[$path]){$patch.Remove($path)}} finally {$s.Dispose()}
    }
} finally {$zip.Dispose()}
$name='Vice-Life-Alpha-32-to-33.zip'
Write-ViceLifeArchive $PSScriptRoot @($patch.Keys | Sort-Object) $name
$archives+=$name
$lines=foreach($name in $archives){
    (Get-FileHash -LiteralPath (Join-Path $OutputDirectory $name)).Hash.ToLowerInvariant()+"  $name"
}
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'SHA256SUMS.txt'),($lines -join "`n")+"`n",[Text.UTF8Encoding]::new($false))
