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
    [string] $Peer
)

$ErrorActionPreference = 'Continue'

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

# ---------------------------------------------------------------- identity
Write-Host "`n--- Identity and network ---" -ForegroundColor Cyan
$renamed = $env:COMPUTERNAME -eq 'DESKTOP-SERVICES'
Show 'named DESKTOP-SERVICES' $renamed $env:COMPUTERNAME `
     'Run 01-desktop-provision.ps1 on the DESKTOP (renames + reboots)'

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
$wingetOk = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $wingetOk) {
    Show 'winget available' $false 'not on PATH' 'Open a NEW shell, or reinstall App Installer from the Store'
} else {
    $listed = (& winget list 2>$null) -join "`n"
    foreach ($app in @(
        @{ Id='Microsoft.PowerToys'; Label='PowerToys (Mouse Wo. Borders)'; Fix='Run 05-desktop-remote.ps1 on the DESKTOP' }
        @{ Id='RustDesk';            Label='RustDesk';                     Fix='Run 05-desktop-remote.ps1 on the DESKTOP' }
        @{ Id='Google.Chrome';       Label='Chrome';                       Fix='Run 02-desktop-services.ps1 -Chrome on the DESKTOP' }
        @{ Id='Discord';             Label='Discord';                      Fix='Run 02-desktop-services.ps1 -DevApps on the DESKTOP' }
        @{ Id='Microsoft.VisualStudioCode'; Label='VS Code';               Fix='Run 02-desktop-services.ps1 -DevApps on the DESKTOP' }
        @{ Id='Git.Git';             Label='Git';                          Fix='winget install --id Git.Git -e' }
    )) {
        $found = $listed -match [regex]::Escape($app.Id)
        Show $app.Label $found '' $app.Fix
    }
}

# ---------------------------------------------------------------- shares
Write-Host "`n--- SMB shares ---" -ForegroundColor Cyan
$shares = Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike '*$' }
if ($shares) { foreach ($s in $shares) { Write-Host ("         {0,-12} {1}" -f $s.Name, $s.Path) -ForegroundColor DarkGray } }
foreach ($want in 'Backups','Media','Downloads','Shared') {
    Show "share $want" ([bool]($shares | Where-Object Name -eq $want)) '' `
         'Run 01-desktop-provision.ps1 on the DESKTOP'
}

# ---------------------------------------------------------------- firewall
Write-Host "`n--- Firewall rules (Private profile) ---" -ForegroundColor Cyan
$rules = Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object DisplayName -like 'LAN - *'
foreach ($want in @(
    @{ Name='Mouse Without Borders'; Fix='Run 05-desktop-remote.ps1 on the DESKTOP' }
    @{ Name='RustDesk (TCP)';        Fix='Run 05-desktop-remote.ps1 on the DESKTOP' }
    @{ Name='Syncthing';             Fix='Run 01-desktop-provision.ps1 on the DESKTOP' }
    @{ Name='Jellyfin';              Fix='Run 01-desktop-provision.ps1 on the DESKTOP' }
)) {
    Show "rule: $($want.Name)" ([bool]($rules | Where-Object DisplayName -eq "LAN - $($want.Name)")) '' $want.Fix
}

# ---------------------------------------------------------------- remoting
Write-Host "`n--- PS Remoting (how the router launches things) ---" -ForegroundColor Cyan
$winrm = Get-Service WinRM -ErrorAction SilentlyContinue
Show 'WinRM running' ($winrm.Status -eq 'Running') "$($winrm.Status)/$($winrm.StartType)" `
     'On the DESKTOP, elevated: Enable-PSRemoting -Force'

$credFile = Join-Path $PSScriptRoot '.desktop-cred.xml'
Show 'router credential stored' (Test-Path $credFile) $(if(Test-Path $credFile){'.desktop-cred.xml'}else{'absent'}) `
     'On the LAPTOP, elevated: .\04-workload-router.ps1 -Setup'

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
    $ping = Test-Connection -TargetName $Peer -Count 2 -Quiet -ErrorAction SilentlyContinue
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
