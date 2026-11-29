# Builds the browser preview and packs it as build\app-web.zip for the
# server (`heftpilot app-web <zip>`, see docs/verteilung.md).
#
#   powershell -ExecutionPolicy Bypass -File tool\web_bauen.ps1
#
# The ZIP holds the contents of build\web at its top level (index.html,
# main.dart.js, ...), with "/" in its paths: Compress-Archive of Windows
# PowerShell 5 writes "\", which unpacks wrongly on Linux.

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

# --pwa-strategy=none: no service worker is registered at all, so an old
# build cannot stay in the browser. Flutter warns that the option is
# deprecated; without it the build registers a worker that unregisters
# itself and reloads the page once. When the option is gone, drop it here.
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter) { $flutter = 'C:\app\flutter\bin\flutter.bat' }

& $flutter build web --release --no-web-resources-cdn --pwa-strategy=none `
  --base-href /konto/app-vorschau/
if ($LASTEXITCODE -ne 0) { throw "flutter build web ist fehlgeschlagen ($LASTEXITCODE)." }

$web = Join-Path $repo 'build\web'
foreach ($pflicht in 'index.html', 'main.dart.js', 'sqlite3.wasm') {
  if (-not (Test-Path (Join-Path $web $pflicht))) { throw "$pflicht fehlt in build\web." }
}

# Fallback fonts for emoji and symbols (Noto, SIL OFL): Flutter fetches them
# at run time when a text has characters our fonts lack. The preview takes
# them from its own server (web/flutter_bootstrap.js: fontFallbackBaseUrl),
# so they are fetched here once, by the paths the engine asks for, and
# kept in build\schriften for the next build.
$ersatz = Join-Path $web 'fonts\ersatz'
$vorrat = Join-Path $repo 'build\schriften'
$muster = 'noto(coloremoji|sans|sanssymbols|sanssymbols2|sansmath)/v[0-9]+/[A-Za-z0-9_-]+(\.[0-9]+)?\.woff2'
$pfade = [regex]::Matches((Get-Content (Join-Path $web 'main.dart.js') -Raw), $muster) |
  ForEach-Object { $_.Value } | Sort-Object -Unique
if (-not $pfade) { throw 'Keine Schriftpfade in main.dart.js gefunden.' }
foreach ($pfad in $pfade) {
  $ablage = Join-Path $vorrat $pfad
  if (-not (Test-Path $ablage)) {
    New-Item -ItemType Directory -Force (Split-Path $ablage) | Out-Null
    Invoke-WebRequest "https://fonts.gstatic.com/s/$pfad" -OutFile $ablage -UseBasicParsing
  }
  $ziel = Join-Path $ersatz $pfad
  New-Item -ItemType Directory -Force (Split-Path $ziel) | Out-Null
  Copy-Item $ablage $ziel
}
Write-Host "$($pfade.Count) Ersatzschriften in fonts\ersatz"

$zip = Join-Path $repo 'build\app-web.zip'
if (Test-Path $zip) { Remove-Item $zip }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archiv = [System.IO.Compression.ZipFile]::Open($zip, 'Create')
try {
  $basis = (Resolve-Path $web).Path.TrimEnd('\') + '\'
  # debug symbols and the build id are not needed by the browser
  Get-ChildItem $web -Recurse -File |
    Where-Object { $_.Extension -ne '.symbols' -and $_.Name -ne '.last_build_id' } |
    ForEach-Object {
      $name = $_.FullName.Substring($basis.Length).Replace('\', '/')
      [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $archiv, $_.FullName, $name, 'Optimal')
    }
} finally {
  $archiv.Dispose()
}

$groesse = [math]::Round((Get-Item $zip).Length / 1MB, 1)
$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s*(.+)$').Matches[0].Groups[1].Value
Write-Host ""
Write-Host "Fertig: $zip ($groesse MB, Version $version)"
