<#
    Run this ON THE DESKTOP, elevated, after 01-desktop-provision.ps1 and a reboot.

    Installs the services stack. Uses winget, which ships working on a fresh Windows 11 install.
    Every install is opt-in via a switch - run with no switches to see the plan and change nothing.

    Examples:
      .\02-desktop-services.ps1                       # dry run, shows what it would do
      .\02-desktop-services.ps1 -Syncthing -QBit      # just those two
      .\02-desktop-services.ps1 -All
#>
[CmdletBinding()]
param(
    [switch] $Syncthing,
    [switch] $QBit,
    [switch] $Jellyfin,
    [switch] $MinecraftServer,
    [switch] $All,
    [string] $ShareRoot     = 'C:\Shares',
    [string] $MCDir         = 'C:\Servers\neoforge-1.21.1',
    # Matches the loader in the CurseForge instance '121' (measured 2026-08-04).
    [string] $NeoForgeVer   = '21.1.241',
    [int]    $MCMemoryGB    = 6
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated."
}
if ($All) { $Syncthing = $QBit = $Jellyfin = $MinecraftServer = $true }
$any = $Syncthing -or $QBit -or $Jellyfin -or $MinecraftServer

if (-not $any) {
    Write-Host @"

DRY RUN - nothing will be installed. Pass switches to actually install.

  -Syncthing         Syncthing.Syncthing          LAN file sync, WebUI on :8384
  -QBit              qBittorrent.qBittorrent      torrent client, WebUI on :8080
  -Jellyfin          Jellyfin.Server              media server on :8096
  -MinecraftServer   Temurin JDK 21 + NeoForge $NeoForgeVer on :25565
  -All               everything above

"@ -ForegroundColor Cyan
    return
}

function Install-App {
    param([string]$Id, [string]$Label)
    Write-Host "`n--- $Label ---" -ForegroundColor Cyan
    $existing = winget list --id $Id --exact 2>$null | Select-String $Id
    if ($existing) { Write-Host "  already installed"; return }
    winget install --id $Id --exact --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Host "  winget returned $LASTEXITCODE" -ForegroundColor Yellow }
    else { Write-Host "  installed" -ForegroundColor Green }
}

if ($Syncthing) {
    Install-App -Id 'Syncthing.Syncthing' -Label 'Syncthing'
    Write-Host "  WebUI: http://localhost:8384  (pair with the laptop's existing Syncthing)"
}

if ($QBit) {
    Install-App -Id 'qBittorrent.qBittorrent' -Label 'qBittorrent'
    Write-Host "  Enable the WebUI manually once: Tools > Options > Web UI, port 8080."
    Write-Host "  Set the default save path to $ShareRoot\Downloads"
}

if ($Jellyfin) {
    Install-App -Id 'Jellyfin.Server' -Label 'Jellyfin'
    Write-Host "  Setup wizard: http://localhost:8096"
    Write-Host "  Library path: $ShareRoot\Media" -ForegroundColor Yellow
    Write-Host "  LEAVE HARDWARE TRANSCODING OFF - the GTX 770's NVENC is gen-1, H.264 only." -ForegroundColor Yellow
    Write-Host "  Aim for direct play; this CPU will crawl if it has to software-transcode." -ForegroundColor Yellow
}

if ($MinecraftServer) {
    Write-Host "`n--- Java 21 (required by MC 1.21.1) ---" -ForegroundColor Cyan
    Install-App -Id 'EclipseAdoptium.Temurin.21.JDK' -Label 'Temurin JDK 21'

    Write-Host "`n--- NeoForge $NeoForgeVer server ---" -ForegroundColor Cyan
    if (-not (Test-Path $MCDir)) { New-Item -ItemType Directory -Path $MCDir -Force | Out-Null }

    $jar = Join-Path $MCDir "neoforge-$NeoForgeVer-installer.jar"
    $url = "https://maven.neoforged.net/releases/net/neoforged/neoforge/$NeoForgeVer/neoforge-$NeoForgeVer-installer.jar"
    if (-not (Test-Path $jar)) {
        Write-Host "  downloading $url"
        # -4 : the IPv6 path to some CDNs resets on this network (hit this hard with the Win11 ISO).
        & curl.exe -4 -L --fail --retry 3 -o $jar $url
        if ($LASTEXITCODE -ne 0) { throw "NeoForge installer download failed ($LASTEXITCODE)" }
    } else { Write-Host "  installer already present" }

    Push-Location $MCDir
    try {
        Write-Host "  running installer (this takes a few minutes)..."
        & java -jar $jar --installServer
        if ($LASTEXITCODE -ne 0) { throw "NeoForge installServer failed ($LASTEXITCODE)" }
        'eula=true' | Set-Content (Join-Path $MCDir 'eula.txt') -Encoding ascii
        @"
-Xms${MCMemoryGB}G
-Xmx${MCMemoryGB}G
-XX:+UseG1GC
"@ | Set-Content (Join-Path $MCDir 'user_jvm_args.txt') -Encoding ascii
        Write-Host "  server installed, EULA accepted, heap set to ${MCMemoryGB}G" -ForegroundColor Green
    } finally { Pop-Location }

    Write-Host "`n  NOTE: copy server-compatible mods into $MCDir\mods." -ForegroundColor Yellow
    Write-Host "  Client-only mods from instance '121' will crash a dedicated server - not all 80 will carry over." -ForegroundColor Yellow
}

Write-Host "`nDone.`n" -ForegroundColor Green
