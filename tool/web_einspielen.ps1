# Builds the browser preview (tool\web_bauen.ps1) and installs it on the
# server: copies build\app-web.zip into the home directory there, moves it
# into the folder the server's tool reads (sudo, the folder is not the
# user's), and runs `heftpilot app-web` in the server's compose project.
#
#   powershell -ExecutionPolicy Bypass -File tool\web_einspielen.ps1
#   powershell -ExecutionPolicy Bypass -File tool\web_einspielen.ps1 -OhneBauen
#   powershell -ExecutionPolicy Bypass -File tool\web_einspielen.ps1 -OhneBauen -Alt
#
# Where to, from the environment (not in the repo, which is public):
#   HEFTPILOT_SERVER_SSH   user@host of the server, e.g. ich@mein-server
#   HEFTPILOT_SERVER_PFAD  folder with einspielen\ and heftpilot-server\
#                          on the server, e.g. /srv/heftpilot
# Set once, e.g.: setx HEFTPILOT_SERVER_SSH "ich@mein-server"
# Needs once on the server: the folder einspielen/ owned by the user, and a
# sudoers entry (NOPASSWD) for exactly the call at the end of the script
# (docker compose -f <pfad>/heftpilot-server/compose.yaml run --rm werkzeug
# app-web /einspielen/app-web.zip). With -Alt the old way runs: the zip goes
# to the home directory and ssh -t asks for the sudo password.

param([switch]$OhneBauen, [switch]$Alt)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot

$ziel = $env:HEFTPILOT_SERVER_SSH
$pfad = $env:HEFTPILOT_SERVER_PFAD
if (-not $ziel -or -not $pfad) {
  throw 'HEFTPILOT_SERVER_SSH und HEFTPILOT_SERVER_PFAD setzen (siehe Kopf des Skripts).'
}
$pfad = $pfad.TrimEnd('/')

if (-not $OhneBauen) {
  & (Join-Path $PSScriptRoot 'web_bauen.ps1')
  if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw 'Bauen ist fehlgeschlagen.' }
}
$zip = Join-Path $repo 'build\app-web.zip'
if (-not (Test-Path $zip)) { throw "$zip fehlt - erst bauen." }

Write-Host "Kopiere app-web.zip nach $ziel ..."
if ($Alt) {
  # old way: into the home directory, then moved with sudo (asks for the password)
  & scp $zip "${ziel}:~/app-web.zip"
  if ($LASTEXITCODE -ne 0) { throw "scp ist fehlgeschlagen ($LASTEXITCODE)." }
  Write-Host 'Spiele ein ...'
  $befehl = "sudo mv ~/app-web.zip $pfad/einspielen/app-web.zip && " +
    "cd $pfad/heftpilot-server && " +
    "docker compose run --rm werkzeug app-web /einspielen/app-web.zip"
  & ssh -t $ziel $befehl
} else {
  # the folder einspielen/ belongs to the user, and sudoers allows exactly this
  # one call without a password (the arguments must match the entry exactly)
  & scp $zip "${ziel}:$pfad/einspielen/app-web.zip"
  if ($LASTEXITCODE -ne 0) { throw "scp ist fehlgeschlagen ($LASTEXITCODE)." }
  Write-Host 'Spiele ein ...'
  $befehl = "sudo -n /usr/bin/docker compose -f $pfad/heftpilot-server/compose.yaml " +
    "run --rm werkzeug app-web /einspielen/app-web.zip"
  & ssh $ziel $befehl
  if ($LASTEXITCODE -ne 0) {
    Write-Host 'Fehlgeschlagen. Fehlt der sudoers-Eintrag oder gehoert einspielen/ nicht dem Benutzer? Mit -Alt geht der alte Weg mit Passwort.'
  }
}
if ($LASTEXITCODE -ne 0) { throw "Einspielen ist fehlgeschlagen ($LASTEXITCODE)." }

Write-Host ''
Write-Host 'Fertig: die Vorschau unter /konto/app-vorschau/ ist neu.'
