<#
    12-kvm-deskflow.ps1
    ------------------------------------------------------------------
    Installs Deskflow, a software KVM, and prints the exact role-specific
    setup. Run ELEVATED on BOTH machines. Defaults to a dry run.

    What this is, and why over RustDesk
    ------------------------------------------------------------------
    Deskflow shares ONE keyboard + mouse + clipboard across both computers,
    like a dual-monitor setup: the cursor crosses the screen edge onto the
    other machine with near-zero latency. It is the maintained successor to
    Barrier / Input Leap, and it pairs by approving a TLS certificate
    FINGERPRINT - no high-entropy key typed into a paste-hostile box, which is
    exactly what made Mouse Without Borders miserable.

    This does NOT replace or remove RustDesk. Keep RustDesk for remote
    ADMINISTRATION - seeing the desktop when you cannot look at its screen.
    Deskflow is the daily driver for seamless control; RustDesk is the
    break-glass remote view. They coexist fine.

    THE ONE REQUIREMENT (read this before installing)
    ------------------------------------------------------------------
    A software KVM shares INPUT, not PIXELS. Each machine draws its own
    screen. So the desktop needs ITS OWN MONITOR for this to be useful - the
    cursor crosses onto the desktop's display, and you look at that display.
    If the desktop is headless (no monitor), Deskflow gives you nothing to
    look at, and RustDesk (a video stream) remains the right tool. Do not
    install this expecting it to help a monitor-less desktop.

    Roles
    ------------------------------------------------------------------
      SERVER  = the machine whose keyboard/mouse you want to use for both.
                That is the LAPTOP (your primary seat).
      CLIENT  = the machine being controlled. That is the DESKTOP.
    The script auto-detects: a battery means laptop => Server.

    USAGE
        .\12-kvm-deskflow.ps1                 # dry run - shows the plan
        .\12-kvm-deskflow.ps1 -Install        # install Deskflow (elevated)
        .\12-kvm-deskflow.ps1 -Install -Role Server
        .\12-kvm-deskflow.ps1 -Install -Role Client
#>
[CmdletBinding()]
param(
    [switch] $Install,
    [ValidateSet('Server','Client','Auto')]
    [string] $Role = 'Auto'
)

$ErrorActionPreference = 'Stop'

function Test-Admin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------------------------------------------------------------- resolve role
if ($Role -eq 'Auto') {
    # A battery is the reliable laptop/desktop tell. Laptop drives => Server.
    $isLaptop = [bool](Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    $Role = if ($isLaptop) { 'Server' } else { 'Client' }
    $auto = ' (auto-detected)'
} else { $auto = '' }

$otherRole = if ($Role -eq 'Server') { 'Client' } else { 'Server' }
$thisIs    = if ($Role -eq 'Server') { 'LAPTOP (drives both)' } else { 'DESKTOP (is driven)' }

Write-Host "`n######## Deskflow KVM setup - $env:COMPUTERNAME ########" -ForegroundColor Cyan
Write-Host "  role: $Role$auto  -  this machine is the $thisIs"

# ---------------------------------------------------------------- plan
Write-Host "`n=== Plan ===" -ForegroundColor Cyan
Write-Host "  1. winget install Microsoft.VCRedist.2015+.x64   (Deskflow needs it)"
Write-Host "  2. winget install Deskflow.Deskflow"
Write-Host "  3. Open TCP 24800 inbound on the Private profile (Deskflow's port)"
Write-Host "  4. Launch Deskflow and print the $Role setup steps"

if (-not $Install) {
    Write-Host @"

DRY RUN - nothing installed. Re-run elevated with -Install to proceed.

REMINDER: a KVM needs the DESKTOP to have its own monitor. If it is headless,
this will not help - keep using RustDesk instead.

"@ -ForegroundColor Cyan
    return
}

if (-not (Test-Admin)) { throw "Run elevated to install and open the firewall port." }

function Install-App {
    param([string]$Id, [string]$Label)
    Write-Host "`n--- $Label ---" -ForegroundColor Cyan
    $existing = winget list --id $Id --exact 2>$null | Select-String $Id
    if ($existing) { Write-Host "  already installed"; return }
    winget install --id $Id --exact --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Host "  winget returned $LASTEXITCODE" -ForegroundColor Yellow }
    else { Write-Host "  installed" -ForegroundColor Green }
}

Install-App -Id 'Microsoft.VCRedist.2015+.x64' -Label 'Visual C++ Redistributable'
Install-App -Id 'Deskflow.Deskflow'            -Label 'Deskflow'

# ---------------------------------------------------------------- firewall
Write-Host "`n--- Firewall (Deskflow TCP 24800, Private only) ---" -ForegroundColor Cyan
$n = 'LAN - Deskflow'
if (-not (Get-NetFirewallRule -DisplayName $n -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName $n -Direction Inbound -Action Allow `
        -Protocol TCP -LocalPort 24800 -Profile Private | Out-Null
    Write-Host "  allowed TCP/24800"
} else { Write-Host "  already allowed" }

# ---------------------------------------------------------------- launch
Write-Host "`n--- Launch ---" -ForegroundColor Cyan
$exe = @("$env:ProgramFiles\Deskflow\deskflow.exe",
         "${env:ProgramFiles(x86)}\Deskflow\deskflow.exe") |
       Where-Object { Test-Path $_ } | Select-Object -First 1
if ($exe) { Start-Process $exe; Write-Host "  started $exe" -ForegroundColor Green }
else { Write-Host "  launch Deskflow from the Start menu (installer path not found to auto-launch)" -ForegroundColor Yellow }

# ---------------------------------------------------------------- steps
Write-Host "`n=== Set up THIS machine as the $Role ===" -ForegroundColor Cyan
if ($Role -eq 'Server') {
    Write-Host @"

  In Deskflow on this LAPTOP:
    1. Choose "Use this computer's keyboard and mouse" (this is the SERVER).
    2. Enable "Start Deskflow after logging in" in settings - this is what
       gives you auto-reconnect after a reboot or a network blip.
    3. Arrange the screen layout so the DESKTOP tile is on the side its
       monitor physically sits - that edge is where the cursor will cross.
    4. When the desktop connects, Deskflow shows a FINGERPRINT on both
       machines. Confirm they match, then approve. That is the whole pairing -
       no key to type.

"@ -ForegroundColor Cyan
} else {
    Write-Host @"

  In Deskflow on this DESKTOP:
    1. Choose "Use another computer's mouse and keyboard" (this is the CLIENT).
    2. It should auto-detect the laptop (SERVER) on the LAN. If not, enter the
       laptop's IP or name.
    3. Enable "Start Deskflow after logging in" for auto-reconnect.
    4. Approve the FINGERPRINT when prompted (verify it matches the laptop's).

  NOTE: you only see the benefit if this desktop has its own monitor - the
  cursor crosses onto THIS screen. Headless? Close Deskflow and use RustDesk.

"@ -ForegroundColor Cyan
}

Write-Host "Do the same on the other machine with -Role $otherRole. RustDesk is untouched." -ForegroundColor Green
