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
    # Not a service - an OFFLOAD app. Chrome is the RAM hog you want running
    # here instead of on the laptop while it games. 04-workload-router.ps1
    # launches it into this machine's interactive session.
    [switch] $Chrome,
    # Chicken-and-egg: you need git to clone the repo that contains this script.
    # So for the FIRST run, install it by hand:
    #   winget install --id Git.Git -e --silent --accept-package-agreements --accept-source-agreements
    # This switch is here so a rebuild of this box does not hit the same wall.
    [switch] $Git,
    # The rest of the offload set: Discord, VS Code, Claude. Light enough to
    # install unattended, so -All includes them.
    [switch] $DevApps,
    # Visual Studio 2022 Community is tens of GB and takes a long time, so it
    # is deliberately NOT part of -All. Ask for it explicitly.
    [switch] $VisualStudio,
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
# NOTE: -All deliberately excludes -VisualStudio; see the param block.
if ($All) { $Syncthing = $QBit = $Jellyfin = $MinecraftServer = $Chrome = $Git = $DevApps = $true }
$any = $Syncthing -or $QBit -or $Jellyfin -or $MinecraftServer -or $Chrome -or $Git -or
       $DevApps -or $VisualStudio

if (-not $any) {
    Write-Host @"

DRY RUN - nothing will be installed. Pass switches to actually install.

  -Syncthing         Syncthing.Syncthing          LAN file sync, WebUI on :8384
  -QBit              qBittorrent.qBittorrent      torrent client, WebUI on :8080
  -Jellyfin          Jellyfin.Server              media server on :8096
  -MinecraftServer   Temurin JDK 21 + NeoForge $NeoForgeVer on :25565
  -Chrome            Google Chrome - the offload target for gaming sessions
  -Git               Git for Windows (needed to clone this repo here at all)
  -DevApps           Discord + VS Code + Claude
  -VisualStudio      Visual Studio 2022 Community (tens of GB - NOT in -All)
  -All               everything above EXCEPT -VisualStudio

"@ -ForegroundColor Cyan
    return
}

# winget writes the new PATH to the registry, but THIS process keeps the environment block it
# started with. So 'java' is still not on PATH in the same session that just installed the JDK -
# which is why the NeoForge step used to fail immediately after a successful Temurin install.
function Update-PathFromRegistry {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

function Resolve-Java21 {
    Update-PathFromRegistry

    $candidates = @()
    $onPath = Get-Command java.exe -ErrorAction SilentlyContinue
    if ($onPath) { $candidates += $onPath.Source }
    # Adoptium's default layout; covers the case where PATH still hasn't caught up.
    foreach ($root in 'C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Java') {
        if (Test-Path $root) {
            $candidates += Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
                Where-Object Name -like '*21*' |
                ForEach-Object { Join-Path $_.FullName 'bin\java.exe' }
        }
    }

    foreach ($java in ($candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique)) {
        # 'java -version' writes to STDERR, hence the redirect.
        $out = (& $java -version 2>&1 | Out-String)

        # Cover every shape this has ever printed:
        #   openjdk version "21.0.5" 2024-10-15   -> 21   (the -version form)
        #   java version "1.8.0_401"              ->  1   (Java 8 reports 1.8, correctly rejected)
        #   openjdk 21 2023-09-19                 -> 21   (the --version form)
        $major = $null
        if     ($out -match 'version\s+"(\d+)') { $major = [int]$Matches[1] }
        elseif ($out -match 'version\s+(\d+)')  { $major = [int]$Matches[1] }
        elseif ($out -match '(?m)^\S+\s+(\d+)') { $major = [int]$Matches[1] }

        if ($major -eq 21) { return $java }
        Write-Host "  ignoring Java $(if ($null -ne $major) { $major } else { 'unknown' }) at $java (need 21)" -ForegroundColor DarkGray
    }
    return $null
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

if ($Git) {
    Install-App -Id 'Git.Git' -Label 'Git for Windows'
    Write-Host "  open a NEW shell before using git - PATH does not refresh in this one."
}

if ($Chrome) {
    Install-App -Id 'Google.Chrome' -Label 'Google Chrome (offload target)'
    Write-Host "  launch it from the laptop with: .\04-workload-router.ps1 -Run chrome" -ForegroundColor Yellow
    Write-Host "  this box must be LOGGED IN for that to put a window on screen." -ForegroundColor Yellow
}

if ($DevApps) {
    Install-App -Id 'Discord.Discord'            -Label 'Discord'
    Install-App -Id 'Microsoft.VisualStudioCode' -Label 'VS Code'
    # If this ID ever misses, find the current one with: winget search claude
    Install-App -Id 'Anthropic.Claude'           -Label 'Claude'
}

if ($VisualStudio) {
    Write-Host "`n--- Visual Studio 2022 Community ---" -ForegroundColor Cyan
    Write-Host "  This is a very large download and can take well over an hour." -ForegroundColor Yellow
    Install-App -Id 'Microsoft.VisualStudio.2022.Community' -Label 'Visual Studio 2022 Community'
    Write-Host "  Workloads are NOT selected by winget - open the Visual Studio Installer" -ForegroundColor Yellow
    Write-Host "  afterwards and pick what you actually need." -ForegroundColor Yellow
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

    $java = Resolve-Java21
    if (-not $java) {
        throw @"
Java 21 installed but not visible to this session, and no jdk-21 found under
'C:\Program Files\Eclipse Adoptium'. Close this window, open a NEW elevated
PowerShell, and re-run with -MinecraftServer. Everything above is already done.
"@
    }
    Write-Host "  using java: $java" -ForegroundColor DarkGray

    Push-Location $MCDir
    try {
        Write-Host "  running installer (this takes a few minutes)..."
        & $java -jar $jar --installServer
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
