<#
    desktop-bootstrap.ps1
    ------------------------------------------------------------------
    ONE command, run ON THE DESKTOP, ELEVATED. Does the whole desktop side:

        01-desktop-provision.ps1  ->  reboot  ->  02-desktop-services.ps1

    USAGE
        Right-click PowerShell > Run as administrator, then:
            cd <this folder>
            .\desktop-bootstrap.ps1

        .\desktop-bootstrap.ps1 -Services Syncthing,QBit   # subset
        .\desktop-bootstrap.ps1 -Services None             # provision only
        .\desktop-bootstrap.ps1 -NoReboot                  # stop before rebooting

    Why two stages
    --------------
    01-desktop-provision.ps1 renames the machine, and a rename does not take
    effect until reboot. The SMB share paths, the router's -ComputerName, and
    the laptop's backup target are all \\DESKTOP-SERVICES\..., so installing
    services before the rename settles means half of them point at the old
    name. So: stage 1 provisions and reboots, stage 2 installs services.

    The resume is a logon scheduled task at RunLevel Highest, which the
    unattend's AutoLogon (LogonCount 3) triggers by itself. Nothing to type.
    Stage 2 deletes the task before doing any work, so a failure can never
    turn into a reboot loop.

    Everything is logged to bootstrap-<timestamp>.log next to this script,
    because on this box the display is the thing most likely to be broken.
#>
[CmdletBinding()]
param(
    # Names match 02-desktop-services.ps1's switches. 'None' = provision only.
    [ValidateSet('All','None','Syncthing','QBit','Jellyfin','MinecraftServer','Chrome','Git','DevApps','VisualStudio')]
    [string[]] $Services = @('All'),

    [switch] $NoReboot,

    # 0 = size the Minecraft heap from installed RAM instead of trusting the default.
    [int]    $MCMemoryGB = 0,

    # Internal. Stage 2 is launched by the scheduled task, not by you.
    [ValidateSet(1,2)]
    [int]    $Stage = 1
)

$ErrorActionPreference = 'Stop'
$TaskName = 'desktop-bootstrap-stage2'

$log = Join-Path $PSScriptRoot ("bootstrap-stage{0}-{1}.log" -f $Stage, (Get-Date -Format 'yyyyMMdd-HHmmss'))
try { Start-Transcript -Path $log -Force | Out-Null } catch { }

function Say($msg, $colour = 'Cyan') { Write-Host "`n$msg" -ForegroundColor $colour }

function Require-Admin {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
            ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "Run this elevated (right-click PowerShell > Run as administrator)."
    }
}

function Get-Script($name) {
    $p = Join-Path $PSScriptRoot $name
    if (-not (Test-Path $p)) { throw "Missing $name - run this from the folder that holds the numbered scripts." }
    return $p
}

# 02's default heap is 6 GB, which is more than this era of desktop may even have.
# Give Minecraft at most half of RAM, clamped to a range that actually boots.
function Get-SaneHeapGB {
    $totalGB = [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $heap    = [math]::Floor($totalGB / 2)
    if ($heap -lt 2) { $heap = 2 }
    if ($heap -gt 6) { $heap = 6 }
    Write-Host "  installed RAM ${totalGB} GB -> Minecraft heap ${heap} G"
    return $heap
}

function Remove-ResumeTask {
    if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
        Write-Host "  removed resume task '$TaskName'"
    }
}

function Register-ResumeTask {
    # powershell.exe, not pwsh.exe - PowerShell 7 does not ship with Windows and
    # this is a fresh install.
    $hostExe = (Get-Command powershell.exe -ErrorAction Stop).Source
    $arg     = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Stage 2 -Services {1} -MCMemoryGB {2}' -f `
                   $PSCommandPath, ($Services -join ','), $MCMemoryGB

    Remove-ResumeTask
    $action    = New-ScheduledTaskAction -Execute $hostExe -Argument $arg
    $trigger   = New-ScheduledTaskTrigger -AtLogOn
    # Interactive + Highest: winget needs a user context, and the installs need elevation.
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" `
                     -LogonType Interactive -RunLevel Highest
    $settings  = New-ScheduledTaskSettingsSet -StartWhenAvailable `
                     -ExecutionTimeLimit (New-TimeSpan -Hours 2)

    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings `
        -Description 'Resume desktop-bootstrap after the rename reboot' -Force | Out-Null
    Write-Host "  registered '$TaskName' to run at next logon"
}

function Invoke-Services {
    $svc = Get-Script '02-desktop-services.ps1'

    if ($Services -contains 'None') {
        Say 'Services: skipped (-Services None)' 'Yellow'
        return
    }

    $splat = @{}
    if ($Services -contains 'All') { $splat['All'] = $true }
    else { foreach ($s in $Services) { $splat[$s] = $true } }

    $heap = if ($MCMemoryGB -gt 0) { $MCMemoryGB } else { Get-SaneHeapGB }
    $splat['MCMemoryGB'] = $heap

    Say "Running 02-desktop-services.ps1 ($($splat.Keys -join ', '))"
    & $svc @splat
}

function Show-WhatIsLeft {
    Say 'Desktop side done. What is left, and where.' 'Green'
    Write-Host @"

ON THIS DESKTOP - by hand, cannot be scripted:
  * BIOS: enable "Restore on AC Power Loss" so it returns after an outage.
  * PowerToys > Mouse Without Borders > enable > New key. Note the key + this
    machine's name; you type them on the laptop.
  * qBittorrent: Tools > Options > Web UI, port 8080, save path C:\Shares\Downloads.
  * Jellyfin: http://localhost:8096 wizard, library C:\Shares\Media.
    LEAVE HARDWARE TRANSCODING OFF - the GTX 770's NVENC is gen-1, H.264 only.

ON THE LAPTOP:
  * PowerToys > Mouse Without Borders > paste the key + this machine's name > Connect.
  * .\04-workload-router.ps1 -Setup       (elevated - it edits WSMan TrustedHosts)
  * .\03-laptop-backup.ps1 -DryRun        then -Register for the nightly task.

VERIFY FROM THE LAPTOP:
  Test-NetConnection $env:COMPUTERNAME -Port 445
  dir \\$env:COMPUTERNAME\Backups

"@ -ForegroundColor Cyan
}

# ==================================================================== stage 2
if ($Stage -eq 2) {
    Say '=== desktop-bootstrap STAGE 2 (services) ==='
    Require-Admin
    # Delete the task BEFORE any work, so a crash here does not re-fire forever.
    Remove-ResumeTask
    Write-Host "  machine name is now: $env:COMPUTERNAME"

    Invoke-Services
    Show-WhatIsLeft
    Write-Host "Log: $log`n" -ForegroundColor DarkGray
    try { Stop-Transcript | Out-Null } catch { }
    return
}

# ==================================================================== stage 1
Say '=== desktop-bootstrap STAGE 1 (provision) ==='
Require-Admin

$provision = Get-Script '01-desktop-provision.ps1'
$nameBefore = $env:COMPUTERNAME
Write-Host "  machine name before: $nameBefore"

Say 'Running 01-desktop-provision.ps1'
& $provision

# 01 renames to DESKTOP-SERVICES; that needs a reboot to take effect. Ask the
# registry rather than $env:COMPUTERNAME, which still shows the OLD name in
# this already-started process.
$pending = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' -Name ComputerName).ComputerName
$needsReboot = $pending -ne $nameBefore

if (-not $needsReboot) {
    Say 'No rename pending - continuing straight to services, no reboot needed.' 'Green'
    Invoke-Services
    Show-WhatIsLeft
    Write-Host "Log: $log`n" -ForegroundColor DarkGray
    try { Stop-Transcript | Out-Null } catch { }
    return
}

Say "Rename pending: $nameBefore -> $pending. Stage 2 runs after the reboot." 'Yellow'
Register-ResumeTask

if ($NoReboot) {
    Write-Host @"

  -NoReboot set, so stopping here. Reboot when you are ready; stage 2 fires
  automatically at the next logon. To run it by hand instead:
      .\desktop-bootstrap.ps1 -Stage 2 -Services $($Services -join ',')

"@ -ForegroundColor Yellow
    Write-Host "Log: $log`n" -ForegroundColor DarkGray
    try { Stop-Transcript | Out-Null } catch { }
    return
}

Write-Host "`n  Rebooting in 10 seconds. Stage 2 starts by itself at logon." -ForegroundColor Yellow
Write-Host "  Ctrl+C now to cancel.`n" -ForegroundColor Yellow
try { Stop-Transcript | Out-Null } catch { }
Start-Sleep -Seconds 10
Restart-Computer -Force
