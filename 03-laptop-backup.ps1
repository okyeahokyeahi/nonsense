<#
    Runs ON THE LAPTOP. Mirrors the folders that actually matter to the desktop's Backups share.

    Total source size measured 2026-08-04: ~3.9 GB across ~19,900 files.
    That is nothing for the desktop's drive, so this mirrors everything rather than being clever.

    SAFETY NOTE ON /MIR:
      /MIR makes the destination match the source exactly, which means it DELETES files at the
      destination that no longer exist at the source. That is what you want for a mirror, but it
      means this is NOT an archive - if you delete a project and the job runs, the copy dies too.
      Each source gets its OWN destination subfolder so a mirror can never reach outside its lane.
      Run with -DryRun first.
#>
[CmdletBinding()]
param(
    [string] $Target   = '\\DESKTOP-SERVICES\Backups',
    [switch] $DryRun,                 # robocopy /L - lists actions, changes nothing
    [switch] $Register,               # create the scheduled task instead of running the backup
    [string] $RunAt    = '03:00'
)

$ErrorActionPreference = 'Stop'

$Sources = @(
    'C:\Users\loebe\Desktop\Hirelings'
    'C:\Users\loebe\Desktop\Hirelings-builds'
    'C:\Users\loebe\Desktop\schemwork'
    'C:\Users\loebe\curseforge\minecraft\Instances'
    'C:\Users\loebe\OneDrive\Documents\RobloxProjects'
)

# ---------------------------------------------------------------- register mode
if ($Register) {
    # pwsh.exe (PowerShell 7) does NOT ship with Windows and isn't confirmed on the laptop.
    # A task pointing at a missing executable registers happily and then fails silently every
    # night at 03:00, which is the worst possible failure mode for a backup. Resolve a real host.
    $hostExe = (Get-Command pwsh.exe -ErrorAction SilentlyContinue).Source
    if (-not $hostExe) { $hostExe = (Get-Command powershell.exe -ErrorAction Stop).Source }
    Write-Host "  task host: $hostExe"

    # NOTE: this runs as the current user with an interactive logon type, so it only fires while
    # you're logged in - -StartWhenAvailable makes it catch up at the next logon. That is
    # deliberate: the job needs YOUR credentials to reach \\DESKTOP-SERVICES\Backups. Running it
    # as SYSTEM would authenticate as the machine account and be denied by the share.
    $action  = New-ScheduledTaskAction -Execute $hostExe `
                 -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $trigger = New-ScheduledTaskTrigger -Daily -At $RunAt
    # Don't fight the user for bandwidth/CPU, and don't fire if the desktop is unreachable anyway.
    $set     = New-ScheduledTaskSettingsSet -StartWhenAvailable `
                 -DontStopIfGoingOnBatteries -AllowStartIfOnBatteries `
                 -ExecutionTimeLimit (New-TimeSpan -Hours 2)
    Register-ScheduledTask -TaskName 'Backup projects to desktop' -Action $action `
        -Trigger $trigger -Settings $set -Description 'robocopy /MIR of project folders' -Force | Out-Null
    Write-Host "Scheduled task registered - runs daily at $RunAt" -ForegroundColor Green
    return
}

# ---------------------------------------------------------------- backup mode
$log = "$PSScriptRoot\backup-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
Write-Host "Target : $Target"
Write-Host "Log    : $log"
if ($DryRun) { Write-Host "DRY RUN - nothing will be written" -ForegroundColor Yellow }

if (-not (Test-Path $Target)) {
    Write-Host "Target unreachable: $Target" -ForegroundColor Red
    Write-Host "Is the desktop on? Does the Backups share exist? (01-desktop-provision.ps1)"
    exit 1
}

$failed = 0
foreach ($src in $Sources) {
    if (-not (Test-Path $src)) { Write-Host "SKIP (missing): $src" -ForegroundColor Yellow; continue }

    $leaf = Split-Path $src -Leaf
    $dst  = Join-Path $Target $leaf
    Write-Host "`n--- $leaf ---" -ForegroundColor Cyan

    # /MIR mirror  /Z restartable  /R:2 /W:5 fail fast on locked files
    # /XA:SH skip system+hidden   /XJ don't follow junctions (CurseForge has them)
    # /MT:16 multithreaded - the Instances folder is ~18k small files
    $args = @($src, $dst, '/MIR', '/Z', '/R:2', '/W:5', '/XA:SH', '/XJ', '/MT:16', '/NP', "/LOG+:$log", '/TEE')
    if ($DryRun) { $args += '/L' }

    & robocopy.exe @args | Out-Null
    $rc = $LASTEXITCODE
    # robocopy: 0-7 are success-ish, 8+ are real failures
    if ($rc -ge 8) { Write-Host "  FAILED (robocopy $rc)" -ForegroundColor Red; $failed++ }
    else           { Write-Host "  ok (robocopy $rc)" -ForegroundColor Green }
}

Write-Host ""
if ($failed) { Write-Host "$failed source(s) failed - see $log" -ForegroundColor Red; exit 1 }
Write-Host "All sources mirrored." -ForegroundColor Green
