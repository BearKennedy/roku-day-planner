# Packs the app and the screensaver into out/ for sideloading.
# Compress-Archive in Windows PowerShell 5.1 writes "\" in zip paths, which
# Roku can't read, so the entries are added by hand with "/".
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$out = Join-Path $root 'out'
New-Item -ItemType Directory -Force $out | Out-Null

# Only these are packaged, so tests and tooling never reach the TV.
$files = @(Get-Item (Join-Path $root 'manifest'))
foreach ($dir in 'source', 'components', 'images') {
    $files += Get-ChildItem (Join-Path $root $dir) -Recurse -File
}

# The private link is packed only if it looks usable. Never print it, or the
# JSON error, which can quote part of the file.
$configPath = Join-Path $root 'config\config.json'
$link = ''
if (Test-Path $configPath) {
    try { $link = [string](Get-Content $configPath -Raw -Encoding UTF8 | ConvertFrom-Json).icalUrl }
    catch { throw 'config/config.json is not valid JSON. Compare it with config/config.example.json.' }
}
if ($link.Trim() -match '^(https|webcal)://\S+$') {
    $files += Get-Item $configPath
    $mode = 'live calendar; keep both zips private, they contain your link'
} elseif ($link -and $link -notlike 'PASTE_*') {
    throw 'icalUrl in config/config.json should start with https://'
} else {
    $mode = 'sample data; no link in config/config.json yet'
}

# Roku treats an app and a screensaver as different things: a screensaver must
# not contain Main() or a title. So build one zip of each from the same code.
function New-Package($name, $skipFile, $skipSetting) {
    $path = Join-Path $out $name
    if (Test-Path $path) { Remove-Item $path }
    $zip = [System.IO.Compression.ZipFile]::Open($path, 'Create')
    try {
        foreach ($file in $files) {
            $entry = $file.FullName.Substring($root.Length + 1).Replace('\', '/')
            if ($entry -eq $skipFile) { continue }
            if ($entry -eq 'manifest') {
                $lines = Get-Content $file.FullName | Where-Object { $_ -notmatch "^$skipSetting=" }
                $writer = New-Object System.IO.StreamWriter($zip.CreateEntry($entry).Open())
                try { $writer.Write(($lines -join "`n") + "`n") } finally { $writer.Dispose() }
            } else {
                [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entry)
            }
        }
    } finally {
        $zip.Dispose()
    }
    Write-Host "Built out/$name"
}

New-Package 'day-planner.zip' 'source/screensaver.brs' 'screensaver_title'
New-Package 'day-planner-screensaver.zip' 'source/main.brs' 'title'
Write-Host "Using $mode"
