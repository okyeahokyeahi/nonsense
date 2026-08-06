<#
    firstlogon.ps1
    ------------------------------------------------------------------
    Invoked by autounattend.xml (FirstLogonCommands) from
    C:\Windows\Setup\Scripts\firstlogon.ps1 on the very first logon.

    The unattend referenced this file but it did not exist, which makes the
    FirstLogonCommands step fail. This is that missing file.

    SCOPE: get the box REACHABLE, nothing more. The full provision is
    01-desktop-provision.ps1, which you run afterwards.

    Why "reachable" is the only goal here
    -------------------------------------
    This desktop is a 2013-era board with a GTX 770, and the display is the
    known weak point - WinPE only redraws under the cursor at native res.
    Combine that with Windows 11 HOME, which cannot host Remote Desktop, and a
    machine that boots to a broken picture with no remote access is a machine
    you have to walk over to with a monitor. So before anything else: stop it
    sleeping, put it on a Private network, and turn on PS Remoting so the
    laptop can drive it blind.

    Everything here is idempotent and never throws - a first-logon script that
    dies leaves you staring at OOBE, so each step logs and continues.

    Copy this to C:\Windows\Setup\Scripts\ on the USB image (or drop it there
    before first boot) alongside the unattend.
#>
[CmdletBinding()]
param(
    [string] $LogDir = 'C:\Windows\Setup\Scripts'
)

$ErrorActionPreference = 'Continue'

if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
$log = Join-Path $LogDir 'firstlogon.log'

function Log($msg) {
    $line = "[{0:yyyy-MM-dd HH:mm:ss}] {1}" -f (Get-Date), $msg
    Write-Host $line
    try { Add-Content -Path $log -Value $line -Encoding utf8 } catch { }
}

# Each step is wrapped so one failure cannot abort the rest of first logon.
function Step {
    param([string]$Name, [scriptblock]$Body)
    Log "--- $Name"
    try { & $Body; Log "    ok" }
    catch { Log "    FAILED: $($_.Exception.Message)" }
}

Log "==== firstlogon.ps1 starting on $env:COMPUTERNAME as $env:USERNAME ===="

Step 'Power: never sleep, no hibernate' {
    # An always-on box that sleeps is an unreachable box.
    powercfg /change standby-timeout-ac 0   | Out-Null
    powercfg /change hibernate-timeout-ac 0 | Out-Null
    powercfg /change monitor-timeout-ac 15  | Out-Null
    powercfg /hibernate off                 | Out-Null
}

Step 'Network profile -> Private' {
    # SMB and PS Remoting are both refused on a Public profile, and a fresh
    # install classifies everything Public until told otherwise.
    Get-NetConnectionProfile | ForEach-Object {
        Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private -ErrorAction SilentlyContinue
        Log "    $($_.Name) -> Private"
    }
}

Step 'Firewall: discovery + file sharing' {
    Enable-NetFirewallRule -DisplayGroup 'Network Discovery'         -ErrorAction SilentlyContinue
    Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing'  -ErrorAction SilentlyContinue
}

Step 'PS Remoting (headless admin path)' {
    # Win11 Home has no RDP server, so WinRM is how the laptop administers this
    # box when the picture is broken. -SkipNetworkProfileCheck in case the
    # profile flip above has not settled yet.
    Enable-PSRemoting -Force -SkipNetworkProfileCheck -ErrorAction Stop | Out-Null
    Set-Service -Name WinRM -StartupType Automatic -ErrorAction SilentlyContinue
}

Step 'Record addresses for the laptop' {
    # If the display is unusable you still need to know where to connect.
    $addrs = Get-NetIPAddress -AddressFamily IPv4 |
        Where-Object { $_.IPAddress -notlike '127.*' } |
        Select-Object -ExpandProperty IPAddress
    Log "    hostname: $env:COMPUTERNAME"
    foreach ($a in $addrs) { Log "    ipv4    : $a" }
}

Log "==== firstlogon.ps1 done ===="
Log "Next: run 01-desktop-provision.ps1 elevated, then 02-desktop-services.ps1."
Log "Or run desktop-bootstrap.ps1 to do both in one go."
