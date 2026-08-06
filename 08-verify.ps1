<#
    08-verify.ps1
    ------------------------------------------------------------------
    Read-only health check. Changes NOTHING. Run it on EITHER machine, and on
    both if you want the full picture.

    It answers "what is actually configured right now" instead of "what did we
    intend to configure", which is the question that matters once a setup has
    been half-applied across two machines.

    Elevation is not required. A couple of checks report less detail without it
    and say so rather than failing.

    USAGE
        .\08-verify.ps1
        .\08-verify.ps1 -Peer DESKTOP-SERVICES     # also test reaching the other box
        .\08-verify.ps1 -Peer 192.168.1.50
#>
[CmdletBinding()]
param(
    # Hostname or IP of the OTHER machine, to test connectivity end to end.
    [string] $Peer,

    # Which machine this is. Auto-detected if omitted. This matters: the SMB
    # shares, the service firewall rules and WinRM all belong on the DESKTOP
    # only, so checking for them on the laptop produced a list of "missing"
    # things that were never supposed to be there.
    [ValidateSet('Desktop','Laptop')]
    [string] $Role
)

$ErrorActionPreference = 'Continue'

if (-not $Role) {
    # A battery is the one dependable laptop/desktop discriminator - far more
    # reliable than hostname, which changes, or IP, which depends on DHCP.
    $Role = if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { 'Laptop' } else { 'Desktop' }
    $autoDetected = $true
}

$script:todo = @()
function Need($msg) { $script:todo += $msg }

function Show {
    param([string]$Label, [bool]$Ok, [string]$Detail = '', [string]$FixIf = '')
    $mark = if ($Ok) { '[ ok ]' } else { '[ -- ]' }
    $col  = if ($Ok) { 'Green' } else { 'Yellow' }
    Write-Host ("  {0} {1}" -f $mark, $Label.PadRight(34)) -ForegroundColor $col -NoNewline
    Write-Host $Detail
    if (-not $Ok -and $FixIf) { Need $FixIf }
}

$elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
            ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host "`n================ $env:COMPUTERNAME ================" -ForegroundColor Cyan
Write-Host "  PowerShell $($PSVersionTable.PSVersion)  |  elevated: $elevated"
Write-Host ("  role: {0}{1}" -f $Role, $(if ($autoDetected) { ' (auto-detected)' } else { '' })) -ForegroundColor Cyan
Write-Host "  Checks below are scoped to this role. Pass -Role to override." -ForegroundColor DarkGray

$isDesktop = $Role -eq 'Desktop'

# ---------------------------------------------------------------- identity
Write-Host "`n--- Identity and network ---" -ForegroundColor Cyan
if ($isDesktop) {
    $renamed = $env:COMPUTERNAME -eq 'DESKTOP-SERVICES'
    Show 'named DESKTOP-SERVICES' $renamed $env:COMPUTERNAME `
         'Run 01-desktop-provision.ps1 here (renames + reboots)'
} else {
    Write-Host "  [ -- ] rename check skipped (laptop keeps its own name)" -ForegroundColor DarkGray
}

$ips = Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }
foreach ($ip in $ips) {
    Write-Host ("         {0,-16} {1}" -f $ip.IPAddress, $ip.InterfaceAlias) -ForegroundColor DarkGray
}
$onLan = [bool]($ips | Where-Object { $_.IPAddress -like '192.168.1.*' })
Show 'on the 192.168.1.0/24 LAN' $onLan `
     $(($ips.IPAddress | Where-Object { $_ -like '192.168.1.*' }) -join ' ') `
     'Both machines must sit on 192.168.1.x - run 01-desktop-provision.ps1 or fix DHCP'

# 192.168.137.x is the Windows Internet Connection Sharing subnet, not the LAN.
if ($ips | Where-Object { $_.IPAddress -like '192.168.137.*' }) {
    Write-Host "         note: 192.168.137.x present - that is the ICS subnet, not the real LAN" -ForegroundColor DarkGray
}

$profiles = Get-NetConnectionProfile
$allPrivate = -not ($profiles | Where-Object { $_.NetworkCategory -ne 'Private' })
Show 'every network profile Private' $allPrivate (($profiles.NetworkCategory | Select-Object -Unique) -join ',') `
     'SMB, MWB and RustDesk discovery all fail on a Public profile'

# ---------------------------------------------------------------- power
Write-Host "`n--- Power (an always-on box must not sleep) ---" -ForegroundColor Cyan
$ac = (& powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 2>$null | Select-String 'Current AC Power Setting') -join ''
$noSleep = $ac -match '0x00000000'
Show 'sleep disabled on AC' $noSleep $(if($noSleep){'standby timeout 0'}else{'still sleeps'}) `
     'Run 01-desktop-provision.ps1 on the DESKTOP'

# ---------------------------------------------------------------- apps
Write-Host "`n--- Applications ---" -ForegroundColor Cyan
# Do NOT trust winget for this inventory. winget.exe is often a WindowsApps
# execution-alias stub, and when the App Installer package is not registered for
# the current user - or the shell is 32-bit - it dies with "not a valid
# application for this OS platform". Calling it then reports every app as
# missing, which is worse than not checking at all. The uninstall registry and
# AppX are always readable, so build the inventory from those.
$inventory = New-Object System.Collections.Generic.List[string]
foreach ($root in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                  'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                  'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    foreach ($n in (Get-ItemProperty $root -ErrorAction SilentlyContinue).DisplayName) {
        if ($n) { $inventory.Add([string]$n) }
    }
}
foreach ($n in (Get-AppxPackage -ErrorAction SilentlyContinue).Name) {
    if ($n) { $inventory.Add([string]$n) }
}
$inv = $inventory -join "`n"

# winget's own health is itself a finding: 02 and 05 cannot install without it.
$wingetCmd   = Get-Command winget -ErrorAction SilentlyContinue
$wingetWorks = $false
if ($wingetCmd) {
    try { & winget --version 2>&1 | Out-Null; $wingetWorks = ($LASTEXITCODE -eq 0) } catch { $wingetWorks = $false }
}
Show 'winget usable' $wingetWorks `
     $(if (-not $wingetCmd) { 'not on PATH' } elseif (-not $wingetWorks) { 'present but will not execute' } else { '' }) `
     'winget broken - 02/05 cannot install. Try: Get-AppxPackage Microsoft.DesktopAppInstaller | Reset-AppxPackage, and use 64-bit PowerShell'

foreach ($app in @(
    @{ Pattern='PowerToys';          Label='PowerToys (Mouse Wo. Borders)'; Fix='Run 05-desktop-remote.ps1 on that machine' }
    @{ Pattern='RustDesk';           Label='RustDesk';                      Fix='Run 05-desktop-remote.ps1 on that machine' }
    @{ Pattern='Google Chrome';      Label='Chrome';                        Fix='Run 02-desktop-services.ps1 -Chrome' }
    @{ Pattern='Discord';            Label='Discord';                       Fix='Run 02-desktop-services.ps1 -DevApps' }
    @{ Pattern='Visual Studio Code'; Label='VS Code';                       Fix='Run 02-desktop-services.ps1 -DevApps' }
    @{ Pattern='Syncthing';          Label='Syncthing';                     Fix='Run 02-desktop-services.ps1 -Syncthing' }
)) {
    Show $app.Label ([bool]($inv -match [regex]::Escape($app.Pattern))) '' $app.Fix
}

# git is a CLI tool - ask the shell, not the registry.
$git = Get-Command git -ErrorAction SilentlyContinue
Show 'Git' ([bool]$git) $(if ($git) { (& git --version) } else { '' }) 'winget install --id Git.Git -e'

# ---------------------------------------------------------------- shares
# DESKTOP only. The laptop is the CONSUMER of these shares, not the host, so
# flagging them as missing on the laptop is noise.
Write-Host "`n--- SMB shares ---" -ForegroundColor Cyan
$shares = Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike '*$' }
if ($shares) { foreach ($s in $shares) { Write-Host ("         {0,-12} {1}" -f $s.Name, $s.Path) -ForegroundColor DarkGray } }
if ($isDesktop) {
    foreach ($want in 'Backups','Media','Downloads','Shared') {
        Show "share $want" ([bool]($shares | Where-Object Name -eq $want)) '' 'Run 01-desktop-provision.ps1 here'
    }
} else {
    Write-Host "  [ -- ] share checks skipped - these live on the DESKTOP" -ForegroundColor DarkGray
}

# ---------------------------------------------------------------- firewall
Write-Host "`n--- Firewall rules (Private profile) ---" -ForegroundColor Cyan
$rules = Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object DisplayName -like 'LAN - *'
# Mouse Without Borders needs its ports open on BOTH machines - it is a peer
# protocol, not client/server. Everything else is desktop-side only.
$wantRules = @(
    @{ Name='Mouse Without Borders'; Both=$true;  Fix='Run 05-desktop-remote.ps1 on this machine' }
    @{ Name='RustDesk (TCP)';        Both=$false; Fix='Run 05-desktop-remote.ps1 on the DESKTOP' }
    @{ Name='Syncthing';             Both=$false; Fix='Run 01-desktop-provision.ps1 on the DESKTOP' }
    @{ Name='Jellyfin';              Both=$false; Fix='Run 01-desktop-provision.ps1 on the DESKTOP' }
)
foreach ($want in $wantRules) {
    if (-not $isDesktop -and -not $want.Both) { continue }
    Show "rule: $($want.Name)" ([bool]($rules | Where-Object DisplayName -eq "LAN - $($want.Name)")) '' $want.Fix
}

# ---------------------------------------------------------------- remoting
Write-Host "`n--- PS Remoting (how the router launches things) ---" -ForegroundColor Cyan
if ($isDesktop) {
    # WinRM is only needed on the TARGET. The laptop is the client and needs
    # nothing listening.
    $winrm = Get-Service WinRM -ErrorAction SilentlyContinue
    Show 'WinRM listening (needed here)' ($winrm.Status -eq 'Running') "$($winrm.Status)/$($winrm.StartType)" `
         'Elevated, here: Enable-PSRemoting -Force'
} else {
    Write-Host "  [ ok ] WinRM not needed on the laptop - it is the client" -ForegroundColor Green
    $credFile = Join-Path $PSScriptRoot '.desktop-cred.xml'
    Show 'router credential stored' (Test-Path $credFile) $(if(Test-Path $credFile){'.desktop-cred.xml'}else{'absent'}) `
         'Elevated, here: .\04-workload-router.ps1 -Setup'
}

# ---------------------------------------------------------------- debloat
Write-Host "`n--- Debloat policy ---" -ForegroundColor Cyan
$cc = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -ErrorAction SilentlyContinue
Show 'suggested-app installs blocked' ($cc.DisableWindowsConsumerFeatures -eq 1) '' `
     'Run 07-debloat.ps1 -Profile <M> -Remove -AllUsers -DisableConsumerFeatures'

$winlogon = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction SilentlyContinue
$noPlain = -not $winlogon.PSObject.Properties.Name.Contains('DefaultPassword')
Show 'no cleartext autologon password' $noPlain '' `
     'Remove-ItemProperty on Winlogon\DefaultPassword'

# ---------------------------------------------------------------- peer
if ($Peer) {
    Write-Host "`n--- Reaching $Peer ---" -ForegroundColor Cyan
    # Positional on purpose: Windows PowerShell 5.1 names this parameter
    # -ComputerName, PowerShell 7 renamed it -TargetName. Position 0 works in both.
    $ping = Test-Connection $Peer -Count 2 -Quiet -ErrorAction SilentlyContinue
    Show "ping $Peer" ([bool]$ping) '' 'Same subnet? Firewall? Is the other machine awake?'

    foreach ($p in @(
        @{ Port=445;   What='SMB (file shares)' }
        @{ Port=5985;  What='WinRM (router)' }
        @{ Port=15100; What='Mouse Without Borders' }
    )) {
        $t = Test-NetConnection -ComputerName $Peer -Port $p.Port -InformationLevel Quiet -WarningAction SilentlyContinue -ErrorAction SilentlyContinue
        Show "$Peer`:$($p.Port) $($p.What)" ([bool]$t) ''
    }
}

# ---------------------------------------------------------------- summary
Write-Host "`n================ What is left ================" -ForegroundColor Cyan
if (-not $todo) {
    Write-Host "  Nothing outstanding on this machine.`n" -ForegroundColor Green
} else {
    foreach ($t in ($todo | Select-Object -Unique)) { Write-Host "  * $t" -ForegroundColor Yellow }
    Write-Host ""
}
Write-Host "Manual steps this script cannot detect:" -ForegroundColor DarkGray
Write-Host "  * Mouse Without Borders PAIRING (security key exchanged, tiles arranged)" -ForegroundColor DarkGray
Write-Host "  * MWB 'Use Service' enabled - needed at the lock screen" -ForegroundColor DarkGray
Write-Host "  * RustDesk PERMANENT password set (the one-time one rotates each launch)" -ForegroundColor DarkGray
Write-Host "  * BIOS 'Restore on AC Power Loss'" -ForegroundColor DarkGray
Write-Host ""
