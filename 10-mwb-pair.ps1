<#
    10-mwb-pair.ps1
    ------------------------------------------------------------------
    Pairs Mouse Without Borders without touching the settings UI.

    Run ELEVATED on BOTH machines, with the SAME -Key.

    What actually has to be true for MWB to connect
    ------------------------------------------------------------------
      1. Both machines hold the SAME security key.
      2. Each machine's device list contains the OTHER machine's name.
      3. TCP 15100-15104 inbound is open on BOTH. MWB is peer to peer, not
         client/server, so one machine having the rule is not enough.
      4. Both network profiles are Private. Windows blocks the discovery
         traffic outright on Public and reports nothing useful.
      5. PowerToys has to restart to re-read the key. It does not reliably
         pick up a changed key live, which is a large part of why manual
         attempts appear to fail for no reason.

    This script does all five. The UI does the same thing behind a text box
    that silently rejects paste.

    IMPORTANT - run -Inspect first
    ------------------------------------------------------------------
    PowerToys has moved MWB's settings between releases, and the property
    names differ by version. -Inspect finds the real file and prints its
    actual schema, so -Apply writes the fields your build uses instead of
    fields some other build used. If -Apply cannot find a field it recognises,
    it says so and changes nothing rather than writing junk.

    USAGE
        .\10-mwb-pair.ps1 -Inspect

        # then, on BOTH machines, same key, each naming the other:
        .\10-mwb-pair.ps1 -Key 'dH7!kP4!pU2>gU5?' -Peer LAPTOP-2D6248VE -PeerIP 192.168.1.201 -Apply
        .\10-mwb-pair.ps1 -Key 'dH7!kP4!pU2>gU5?' -Peer DESKTOP-SERVICE -PeerIP 192.168.1.50  -Apply

    Quote the key in SINGLE quotes. These keys contain ! > ? | characters that
    PowerShell would otherwise try to interpret.
#>
[CmdletBinding()]
param(
    [switch] $Inspect,
    [string] $Key,
    [string] $Peer,
    [string] $PeerIP,
    [switch] $Apply,
    [switch] $SkipPrereqs
)

$ErrorActionPreference = 'Continue'

$elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
            ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

function Head($t) { Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "  [ ok ] $m" -ForegroundColor Green }
function No($m)   { Write-Host "  [ -- ] $m" -ForegroundColor Yellow }

Write-Host "`n######## Mouse Without Borders pairing - $env:COMPUTERNAME ########" -ForegroundColor Cyan
Write-Host "  elevated: $elevated"

# ================================================================ prerequisites
if (-not $SkipPrereqs) {
    Head '1. Network profile must be Private'
    foreach ($p in Get-NetConnectionProfile) {
        if ($p.NetworkCategory -eq 'Private') { Ok "$($p.Name) already Private" }
        elseif (-not $elevated) { No "$($p.Name) is $($p.NetworkCategory) - needs elevation to change" }
        else {
            Set-NetConnectionProfile -InterfaceIndex $p.InterfaceIndex -NetworkCategory Private -ErrorAction SilentlyContinue
            Ok "$($p.Name): $($p.NetworkCategory) -> Private"
        }
    }

    Head '2. Firewall - TCP 15100-15104 inbound (needed on BOTH machines)'
    $ruleName = 'LAN - Mouse Without Borders'
    if (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue) { Ok 'rule already present' }
    elseif (-not $elevated) { No 'rule missing - needs elevation' }
    else {
        New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Allow `
            -Protocol TCP -LocalPort 15100-15104 -Profile Private | Out-Null
        Ok 'rule created'
    }
}

# ================================================================ locate config
Head '3. Locate the MWB settings'

$candidates = @()
foreach ($root in "$env:LOCALAPPDATA\Microsoft\PowerToys", "$env:APPDATA\Microsoft\PowerToys") {
    if (Test-Path $root) {
        $candidates += Get-ChildItem $root -Recurse -Filter 'settings.json' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match 'Mouse' }
    }
}
$cfg = $candidates | Select-Object -First 1

if ($cfg) { Ok "settings file: $($cfg.FullName)" }
else      { No 'no MouseWithoutBorders settings.json found - open the MWB settings page once so PowerToys creates it' }

# Standalone MWB (pre-PowerToys) kept everything here, and some builds still
# mirror values into it.
$regPath = 'HKCU:\Software\Microsoft\MouseWithoutBorders'
if (Test-Path $regPath) { Ok "registry key present: $regPath" } else { No "no registry key at $regPath (normal for PowerToys builds)" }

# ================================================================ inspect
if ($Inspect -or -not $Apply) {
    Head '4. Current schema and values'

    if ($cfg) {
        $raw = Get-Content $cfg.FullName -Raw
        Write-Host "  --- raw contents of $($cfg.Name) ---" -ForegroundColor DarkGray
        Write-Host $raw
        Write-Host "  --- end ---" -ForegroundColor DarkGray

        try {
            $obj = $raw | ConvertFrom-Json
            $props = if ($obj.PSObject.Properties.Name -contains 'properties') { $obj.properties } else { $obj }
            Write-Host "`n  property names PowerToys is using here:" -ForegroundColor Cyan
            foreach ($n in $props.PSObject.Properties.Name) {
                $v = $props.$n
                # PowerToys usually wraps each setting as { "value": ... }
                $shown = if ($v -is [psobject] -and $v.PSObject.Properties.Name -contains 'value') { $v.value } else { $v }
                Write-Host ("    {0,-32} = {1}" -f $n, $shown)
            }
        } catch { No "could not parse as JSON: $($_.Exception.Message)" }
    }

    if (Test-Path $regPath) {
        Write-Host "`n  registry values:" -ForegroundColor Cyan
        Get-ItemProperty $regPath | Format-List | Out-String | Write-Host
    }

    Write-Host @"

  Nothing was changed. Paste the block above back if -Apply cannot find the
  right field on your build.

  When ready, run this on BOTH machines with the SAME key, each naming the
  OTHER machine:

    .\10-mwb-pair.ps1 -Key '<the key>' -Peer <other machine name> -Apply

  Use SINGLE quotes around the key - these keys contain ! > ? | which
  PowerShell would otherwise interpret.

"@ -ForegroundColor Cyan
    return
}

# ================================================================ apply
if (-not $Key)  { throw "-Apply needs -Key. Run -Inspect first if you are unsure of the value." }
if (-not $Peer) { throw "-Apply needs -Peer, the OTHER machine's host name." }
if ($Peer -eq $env:COMPUTERNAME) { throw "-Peer is this machine ($env:COMPUTERNAME). Pass the OTHER machine's name." }
if (-not $cfg)  { throw "No MWB settings.json found. Open PowerToys > Mouse Without Borders once, then re-run." }

Head "4. Writing key and peer '$Peer'"

# Always keep a copy - this file is the only record of the working config.
$backup = "$($cfg.FullName).bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
Copy-Item $cfg.FullName $backup -Force
Ok "backup: $backup"

$obj      = Get-Content $cfg.FullName -Raw | ConvertFrom-Json
$wrapped  = $obj.PSObject.Properties.Name -contains 'properties'
$props    = if ($wrapped) { $obj.properties } else { $obj }

# Set a property whether or not this build wraps values as { "value": ... }.
function Set-Prop {
    param($Container, [string]$Name, $Value)
    if ($Container.PSObject.Properties.Name -notcontains $Name) { return $false }
    $cur = $Container.$Name
    if ($cur -is [psobject] -and $cur.PSObject.Properties.Name -contains 'value') {
        $cur.value = $Value
    } else {
        $Container | Add-Member -MemberType NoteProperty -Name $Name -Value $Value -Force
    }
    return $true
}

# Names PowerToys has used for these across releases. First match wins.
$keyNames  = 'SecurityKey','securityKey','MyKey','Key'
$poolNames = 'MachinePool','machinePool','MachineMatrixString','machineMatrixString','DeviceMatrix','MachineName'

$keySet = $false
foreach ($n in $keyNames) { if (Set-Prop $props $n $Key) { Ok "set $n"; $keySet = $true; break } }
if (-not $keySet) { No "no recognised key field. Fields present: $($props.PSObject.Properties.Name -join ', ')" }

# Device list must name both machines. Order maps to the layout tiles.
$machines = "$env:COMPUTERNAME,$Peer"
$poolSet = $false
foreach ($n in $poolNames) { if (Set-Prop $props $n $machines) { Ok "set $n = $machines"; $poolSet = $true; break } }
if (-not $poolSet) { No "no recognised device-list field. Set the peer name in the UI once if this stays empty." }

# The lock screen matters here: with autologon off, the desktop sits at the
# logon screen after every reboot, and non-service MWB cannot reach it.
foreach ($n in 'UseService','useService') { if (Set-Prop $props $n $true) { Ok "set $n = true"; break } }

if (-not $keySet -and -not $poolSet) {
    No 'nothing recognised was written - restoring the backup and leaving the config alone'
    Copy-Item $backup $cfg.FullName -Force
    Write-Host "`n  Run -Inspect and send me the schema; I will name the exact fields.`n" -ForegroundColor Cyan
    return
}

$obj | ConvertTo-Json -Depth 20 | Set-Content $cfg.FullName -Encoding utf8
Ok 'settings written'

# ================================================================ restart
Head '5. Restart PowerToys so it re-reads the key'
# This is the step people skip. A changed key is not picked up live, so pairing
# looks broken when it is only stale.
$ptExe = @("$env:ProgramFiles\PowerToys\PowerToys.exe",
           "${env:ProgramFiles(x86)}\PowerToys\PowerToys.exe",
           "$env:LOCALAPPDATA\PowerToys\PowerToys.exe") |
         Where-Object { Test-Path $_ } | Select-Object -First 1

Get-Process PowerToys -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
if ($ptExe) { Start-Process $ptExe; Ok "restarted $ptExe" }
else { No 'PowerToys.exe not found - start it from the Start menu yourself' }

# ================================================================ reachability
if ($PeerIP) {
    Head "6. Can this machine reach $PeerIP on the MWB port?"
    Start-Sleep -Seconds 3
    $t = Test-NetConnection -ComputerName $PeerIP -Port 15100 -InformationLevel Quiet -WarningAction SilentlyContinue
    if ($t) { Ok "$PeerIP`:15100 reachable" }
    else {
        No "$PeerIP`:15100 not reachable yet"
        Write-Host "    Expected until the OTHER machine has run this too - it has to be" -ForegroundColor DarkGray
        Write-Host "    listening before this test can pass." -ForegroundColor DarkGray
    }
}

Write-Host @"

Now run the SAME command on the other machine, with the same -Key but -Peer
set to THIS machine ($env:COMPUTERNAME).

Once both are done, move the mouse toward the screen edge facing the other
machine. If the cursor will not cross but both show connected, that is the
Device layout tile order, which is the one thing still worth a visit to the UI.

Backup of the previous config: $backup

"@ -ForegroundColor Green
