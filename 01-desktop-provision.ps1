<#
    Run this ON THE DESKTOP, elevated, right after Windows finishes installing.
    It turns a fresh Windows 11 Home install into an always-on services box.

    It does NOT install any applications - that is 02-desktop-services.ps1.

    Everything here is idempotent: safe to re-run.
#>
[CmdletBinding()]
param(
    [string] $DesktopIP   = '192.168.1.50',      # static address for this machine
    [string] $Gateway     = '192.168.1.1',       # matches the laptop's gateway
    [string] $DnsServer   = '192.168.1.1',
    [int]    $PrefixLen   = 24,
    [string] $NewName     = 'DESKTOP-SERVICE',
    [string] $ShareRoot   = 'C:\Shares',
    [switch] $SkipStaticIP                        # use if you set a DHCP reservation instead
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated (right-click > Run as administrator)."
}

# NetBIOS caps a computer name at 15 characters. This bit us for real: the
# original default was 'DESKTOP-SERVICES' (16), Windows silently truncated it to
# 'DESKTOP-SERVICE', and then every \\DESKTOP-SERVICES\... reference plus the
# router's -Desktop default failed to resolve, with nothing anywhere saying why.
# Fail loudly instead of shipping a name that will not survive the rename.
if ($NewName.Length -gt 15) {
    throw ("NewName '{0}' is {1} characters. NetBIOS caps at 15, so Windows will " +
           "silently truncate it and every reference by name will break. Pick a shorter name." -f $NewName, $NewName.Length)
}
if ($NewName -notmatch '^[A-Za-z0-9-]+$') {
    throw "NewName '$NewName' has characters NetBIOS will not accept. Use letters, digits and hyphens only."
}

Write-Host "`n=== 1. Power: never sleep ===" -ForegroundColor Cyan
# An always-on box must not sleep, and hibernate just wastes disk on a services machine.
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 15
powercfg /hibernate off
Write-Host "  sleep + hibernate disabled, monitor sleeps after 15 min"

Write-Host "`n=== 2. Static IP ===" -ForegroundColor Cyan
if ($SkipStaticIP) {
    Write-Host "  skipped (using DHCP reservation)"
} else {
    # LinkSpeed is a display STRING ('1 Gbps', '100 Mbps'), so sorting on it lexically ranks
    # '100 Mbps' ABOVE '1 Gbps' and can pick the slow adapter. Speed is the uint64 bits/sec.
    # -Physical also keeps virtual/loopback adapters out of the running.
    $if = Get-NetAdapter -Physical | Where-Object Status -eq 'Up' |
              Sort-Object -Property Speed -Descending | Select-Object -First 1
    if (-not $if) { throw "No physical adapter is Up. Connect Ethernet before running this." }
    Write-Host "  using adapter: $($if.Name) ($($if.LinkSpeed))"
    Get-NetIPAddress -InterfaceIndex $if.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    Remove-NetRoute -InterfaceIndex $if.ifIndex -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue
    New-NetIPAddress -InterfaceIndex $if.ifIndex -IPAddress $DesktopIP `
                     -PrefixLength $PrefixLen -DefaultGateway $Gateway | Out-Null
    Set-DnsClientServerAddress -InterfaceIndex $if.ifIndex -ServerAddresses $DnsServer
    Write-Host "  set to $DesktopIP/$PrefixLen via $Gateway"
}

Write-Host "`n=== 3. Network discovery + private profile ===" -ForegroundColor Cyan
# SMB will not work from the laptop if the network is classified Public.
Get-NetConnectionProfile | ForEach-Object {
    Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private
    Write-Host "  $($_.Name) -> Private"
}
Enable-NetFirewallRule -DisplayGroup 'Network Discovery'      -ErrorAction SilentlyContinue
Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue

Write-Host "`n=== 4. Share folders ===" -ForegroundColor Cyan
$shares = @{
    'Backups'   = "$ShareRoot\Backups"    # robocopy target from the laptop
    'Media'     = "$ShareRoot\Media"      # Jellyfin library
    'Downloads' = "$ShareRoot\Downloads"  # qBittorrent output
    'Shared'    = "$ShareRoot\Shared"     # general dumping ground
}
foreach ($name in $shares.Keys) {
    $path = $shares[$name]
    if (-not (Test-Path $path)) { New-Item -ItemType Directory -Path $path -Force | Out-Null }
    if (-not (Get-SmbShare -Name $name -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $name -Path $path -FullAccess "$env:USERNAME" | Out-Null
        Write-Host "  shared \\$env:COMPUTERNAME\$name  ->  $path"
    } else {
        Write-Host "  \\$env:COMPUTERNAME\$name already exists"
    }
}

Write-Host "`n=== 5. Firewall rules for the service stack ===" -ForegroundColor Cyan
# Opened on the LAN (private profile) only - never Public.
$rules = @(
    @{ Name='Mouse Without Borders'; Port='15100-15104'; Proto='TCP' }
    @{ Name='Syncthing';             Port='22000';       Proto='TCP' }
    @{ Name='Syncthing Discovery';   Port='21027';       Proto='UDP' }
    @{ Name='Syncthing WebUI';       Port='8384';        Proto='TCP' }
    @{ Name='qBittorrent WebUI';     Port='8080';        Proto='TCP' }
    @{ Name='Jellyfin';              Port='8096';        Proto='TCP' }
    @{ Name='Minecraft Server';      Port='25565';       Proto='TCP' }
)
foreach ($r in $rules) {
    $n = "LAN - $($r.Name)"
    if (-not (Get-NetFirewallRule -DisplayName $n -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName $n -Direction Inbound -Action Allow `
            -Protocol $r.Proto -LocalPort $r.Port -Profile Private | Out-Null
        Write-Host "  allowed $($r.Name) $($r.Proto)/$($r.Port)"
    } else { Write-Host "  $($r.Name) already allowed" }
}

Write-Host "`n=== 6. Rename ===" -ForegroundColor Cyan
if ($env:COMPUTERNAME -ne $NewName) {
    Rename-Computer -NewName $NewName -Force
    Write-Host "  renamed to $NewName - REBOOT REQUIRED" -ForegroundColor Yellow
} else { Write-Host "  already named $NewName" }

Write-Host "`nDone. Reboot, then run 02-desktop-services.ps1.`n" -ForegroundColor Green
Write-Host "Also set 'Restore on AC Power Loss' in the BIOS so it comes back after an outage." -ForegroundColor Yellow
