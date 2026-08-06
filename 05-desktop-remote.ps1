<#
    05-desktop-remote.ps1
    ------------------------------------------------------------------
    Run this ON THE DESKTOP, ELEVATED. Sets up the two ways the laptop reaches
    this machine:

      Mouse Without Borders (PowerToys)  - one cursor + keyboard across BOTH
                                           screens, plus shared clipboard and
                                           file drag-and-drop.
      RustDesk                           - actually SEES this screen in a
                                           window on the laptop.

    These solve different problems and are not substitutes
    ------------------------------------------------------------------
    Mouse Without Borders does NOT stream video. Nothing is encoded, which is
    exactly why it beats streaming for day-to-day use - the GTX 770 never has
    to transcode anything. But it assumes both machines have their own visible
    monitor and you move the cursor across the edge between them. If this box
    has no monitor, MWB's edge-crossing is useless because you cannot see what
    the cursor landed on.

    RustDesk is the opposite trade: it encodes and streams this screen, so you
    can see it from anywhere, at the cost of actual GPU/CPU work per frame.
    It is also the only headless-admin path here, because Windows 11 HOME
    cannot host Remote Desktop - RDP server is Pro-only.

    Install both. Use MWB when you are sitting at both screens, RustDesk when
    you need to see this one from elsewhere.

    Everything here is idempotent - safe to re-run.

    USAGE
        .\05-desktop-remote.ps1                  # both
        .\05-desktop-remote.ps1 -SkipRustDesk    # just Mouse Without Borders
        .\05-desktop-remote.ps1 -Plan            # show what it would do, change nothing
#>
[CmdletBinding()]
param(
    [switch] $SkipPowerToys,
    [switch] $SkipRustDesk,
    [switch] $Plan          # print the plan and exit
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated (right-click PowerShell > Run as administrator)."
}

if ($Plan) {
    Write-Host @"

PLAN - nothing will be changed.

  1. Force every network profile to Private
     (SMB, MWB and RustDesk LAN discovery are all refused on a Public profile)
  2. Firewall, Private profile only:
       TCP 15100-15104          Mouse Without Borders
       TCP/UDP 21115-21119      RustDesk direct + LAN discovery
  3. winget install Microsoft.PowerToys   $(if($SkipPowerToys){'(SKIPPED)'})
  4. winget install RustDesk.RustDesk     $(if($SkipRustDesk){'(SKIPPED)'})
  5. Print this machine's name + IPv4 addresses, and the pairing steps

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

Write-Host "`n=== 1. Network profile -> Private ===" -ForegroundColor Cyan
# Both tools do LAN peer discovery, and Windows blocks that on a Public profile.
Get-NetConnectionProfile | ForEach-Object {
    if ($_.NetworkCategory -ne 'Private') {
        Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private
        Write-Host "  $($_.Name) -> Private"
    } else { Write-Host "  $($_.Name) already Private" }
}

Write-Host "`n=== 2. Firewall (Private profile only) ===" -ForegroundColor Cyan
$rules = @(
    @{ Name='Mouse Without Borders'; Port='15100-15104'; Proto='TCP' }
    # RustDesk only needs inbound rules for direct-IP / LAN mode. If you go
    # through the public rendezvous server it is outbound-only and these are
    # harmless. Opened on Private so they never reach a coffee-shop network.
    @{ Name='RustDesk (TCP)';        Port='21115-21119'; Proto='TCP' }
    @{ Name='RustDesk (UDP)';        Port='21115-21119'; Proto='UDP' }
)
foreach ($r in $rules) {
    $n = "LAN - $($r.Name)"
    if (-not (Get-NetFirewallRule -DisplayName $n -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName $n -Direction Inbound -Action Allow `
            -Protocol $r.Proto -LocalPort $r.Port -Profile Private | Out-Null
        Write-Host "  allowed $($r.Name) $($r.Proto)/$($r.Port)"
    } else { Write-Host "  $($r.Name) already allowed" }
}

if (-not $SkipPowerToys) { Install-App -Id 'Microsoft.PowerToys'  -Label 'PowerToys (Mouse Without Borders)' }
if (-not $SkipRustDesk)  { Install-App -Id 'RustDesk.RustDesk'    -Label 'RustDesk' }

Write-Host "`n=== 3. This machine ===" -ForegroundColor Cyan
$ips = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    Select-Object -ExpandProperty IPAddress
Write-Host "  name : $env:COMPUTERNAME" -ForegroundColor Green
foreach ($ip in $ips) { Write-Host "  ipv4 : $ip" -ForegroundColor Green }

# The laptop is on 192.168.1.201/24. Anything on 192.168.137.x is the Windows
# Internet Connection Sharing subnet, NOT the real LAN - the two machines
# cannot see each other across it.
$lan = $ips | Where-Object { $_ -like '192.168.1.*' }
if (-not $lan) {
    Write-Host "`n  WARNING: no 192.168.1.x address here. The laptop is on 192.168.1.201," -ForegroundColor Yellow
    Write-Host "  so neither tool will find this machine until both are on the same subnet." -ForegroundColor Yellow
    Write-Host "  Run 01-desktop-provision.ps1 (sets 192.168.1.50) or fix DHCP first." -ForegroundColor Yellow
}

Write-Host @"

=== 4. Pair them - do this by hand, it cannot be scripted ===

MOUSE WITHOUT BORDERS  (one cursor across both screens)
  On THIS desktop:
    PowerToys > Mouse Without Borders > Enable > "New key"
    It shows a SECURITY KEY and this machine's name: $env:COMPUTERNAME
  On the LAPTOP:
    PowerToys > Mouse Without Borders > paste the key + $env:COMPUTERNAME > Connect
    Then drag the machine tiles so they match how the screens physically sit -
    that layout is what decides which edge the cursor crosses at.

  Turn on "Use Service" in the MWB settings. Without it MWB cannot touch the
  logon screen or UAC prompts, and since AutoAdminLogon is now off this box
  sits at the lock screen after every reboot - where a non-service MWB is dead.

  If pairing silently fails, check the PowerToys VERSIONS match. The laptop has
  0.100.2; MWB is fussy about talking across different builds.

RUSTDESK  (see this screen on the laptop)
  On THIS desktop:
    Open RustDesk. Note the 9-digit ID.
    Settings > Security > set a PERMANENT password (otherwise the one-time
    password rotates every launch and unattended access is impossible).
    For LAN use, also enable Settings > Network > "Enable direct IP access".
  On the LAPTOP:
    Enter the ID - or, with direct IP access on, just $(if($lan){$lan[0]}else{'<this box IP>'})
    then the permanent password.

  Leave hardware encoding OFF. The GTX 770's NVENC is gen-1 and H.264-only;
  software encode on this CPU is usually the lesser evil.

WANTED THE LAPTOP AS AN EXTRA MONITOR INSTEAD?
  That is a third thing, and neither tool above does it. RustDesk mirrors this
  screen into a window; MWB shares no pixels at all. To genuinely extend this
  desktop onto the laptop panel you need spacedesk (LAN, free) or Miracast via
  the laptop's optional "Wireless Display" feature. Say so and I will script it.

"@ -ForegroundColor Cyan

Write-Host "Done.`n" -ForegroundColor Green
