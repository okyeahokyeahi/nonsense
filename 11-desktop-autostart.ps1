<#
    11-desktop-autostart.ps1
    ------------------------------------------------------------------
    Run this ON THE DESKTOP, ELEVATED. Makes the always-on desktop bring its
    offload apps up BY ITSELF at sign-in, instead of the laptop launching them
    on demand over the network.

    Why this replaces the router's launch trick for these apps
    ------------------------------------------------------------------
    Chrome, Discord, VS Code and qBittorrent are always supposed to run on the
    desktop - that is not a routing decision, it is a permanent address. So
    there is no reason to reach across the network with WinRM + an interactive
    scheduled task every time you want one. That mechanism also fails silently
    whenever nobody has signed in since the last reboot, which is exactly the
    state an always-on box sits in after a Windows Update restart.

    This registers a per-user logon task per app (staggered so they do not all
    fight the disk at once) and turns on ARSO, so the box comes back to a real
    signed-in session after a *planned* restart and the apps just reappear.

    The honest limit of ARSO
    ------------------------------------------------------------------
    Automatic Restart Sign-On only fires on a restart Windows itself initiated
    (Windows Update, `shutdown /g`). It does NOT fire on a cold boot after a
    power outage - there is no cached token then. For that case you sign in
    once by hand and everything below takes over. A UPS closes most of that gap
    by turning a power blip into a clean planned shutdown.

    ARSO signs in with a short-lived token that is deleted right after use and
    then re-locks the session. It is NOT the plaintext-DefaultPassword autologon
    that leaked earlier - that anti-pattern is not reintroduced here.

    USAGE
        .\11-desktop-autostart.ps1                 # dry run: shows the plan
        .\11-desktop-autostart.ps1 -Apply          # register tasks + enable ARSO
        .\11-desktop-autostart.ps1 -Apply -NoARSO  # tasks only, leave ARSO alone
        .\11-desktop-autostart.ps1 -Status         # what is registered / running
        .\11-desktop-autostart.ps1 -Remove         # unregister the autostart tasks
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [switch] $Apply,
    [switch] $Status,
    [switch] $Remove,
    [switch] $NoARSO,
    [int]    $StaggerSeconds = 8,
    [string] $TaskPrefix = 'autostart-'
)

$ErrorActionPreference = 'Stop'

function Test-Admin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------------------------------------------------------------- app catalog
# Exe is resolved at run time from a list of candidate paths, because installers
# disagree about where they land (per-machine vs per-user). First hit wins.
# Discord cannot be launched by its own exe - the real binary lives in a
# versioned app-<n> folder - so it goes through Update.exe --processStart.
$Catalog = @(
    @{ Name = 'chrome'
       Candidates = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
                      "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
                      "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
       Args = ''
       Proc = 'chrome' }

    @{ Name = 'discord'
       Candidates = @("$env:LOCALAPPDATA\Discord\Update.exe")
       Args = '--processStart Discord.exe'
       Proc = 'Discord' }

    @{ Name = 'vscode'
       Candidates = @("$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe",
                      "$env:ProgramFiles\Microsoft VS Code\Code.exe")
       Args = ''
       Proc = 'Code' }

    @{ Name = 'qbittorrent'
       Candidates = @("$env:ProgramFiles\qBittorrent\qbittorrent.exe",
                      "${env:ProgramFiles(x86)}\qBittorrent\qbittorrent.exe")
       Args = ''
       Proc = 'qbittorrent' }
)

function Resolve-Exe($item) {
    foreach ($c in $item.Candidates) { if ($c -and (Test-Path $c)) { return $c } }
    return $null
}

# ---------------------------------------------------------------- status
if ($Status) {
    Write-Host "`n=== Autostart tasks registered ===" -ForegroundColor Cyan
    $tasks = Get-ScheduledTask -TaskName "$TaskPrefix*" -ErrorAction SilentlyContinue
    if (-not $tasks) { Write-Host "  none" -ForegroundColor Yellow }
    foreach ($t in $tasks) {
        $info = $t | Get-ScheduledTaskInfo
        Write-Host ("  {0,-24} state={1}  lastResult={2}" -f $t.TaskName, $t.State, $info.LastTaskResult)
    }

    Write-Host "`n=== Are the apps running right now? ===" -ForegroundColor Cyan
    foreach ($item in $Catalog) {
        $running = [bool](Get-Process -Name $item.Proc -ErrorAction SilentlyContinue)
        $mark = if ($running) { '[ ok ]' } else { '[ -- ]' }
        $col  = if ($running) { 'Green' } else { 'Yellow' }
        Write-Host ("  {0} {1}" -f $mark, $item.Name) -ForegroundColor $col
    }

    Write-Host "`n=== ARSO policy ===" -ForegroundColor Cyan
    # Windows reads the ARSO policy value from Policies\System, NOT from the
    # Winlogon key - confirmed against Microsoft's ARSO documentation.
    $w = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    $v = (Get-ItemProperty $w -Name DisableAutomaticRestartSignOn -ErrorAction SilentlyContinue).DisableAutomaticRestartSignOn
    if     ($null -eq $v)      { Write-Host "  not set (Windows default; usually enabled on client SKUs)" }
    elseif ($v -eq 0)          { Write-Host "  enabled (DisableAutomaticRestartSignOn = 0)" -ForegroundColor Green }
    else                       { Write-Host "  DISABLED (DisableAutomaticRestartSignOn = $v)" -ForegroundColor Yellow }
    return
}

# ---------------------------------------------------------------- remove
if ($Remove) {
    # -WhatIf previews change nothing, so they must not demand elevation.
    if (-not $WhatIfPreference -and -not (Test-Admin)) { throw "Run elevated to remove scheduled tasks." }
    $tasks = Get-ScheduledTask -TaskName "$TaskPrefix*" -ErrorAction SilentlyContinue
    if (-not $tasks) { Write-Host "Nothing to remove." -ForegroundColor Green; return }
    foreach ($t in $tasks) {
        if ($PSCmdlet.ShouldProcess($t.TaskName, 'Unregister scheduled task')) {
            Unregister-ScheduledTask -TaskName $t.TaskName -Confirm:$false
            Write-Host "  removed $($t.TaskName)" -ForegroundColor Green
        }
    }
    return
}

# ---------------------------------------------------------------- plan
Write-Host "`n=== Plan ===" -ForegroundColor Cyan
$plan = @()
$delay = 0
foreach ($item in $Catalog) {
    $exe = Resolve-Exe $item
    if ($exe) {
        $plan += [pscustomobject]@{ Name = $item.Name; Exe = $exe; Args = $item.Args; Delay = $delay }
        $argShown = if ($item.Args) { " $($item.Args)" } else { '' }
        Write-Host ("  {0,-12} +{1,2}s  {2}{3}" -f $item.Name, $delay, $exe, $argShown)
        $delay += $StaggerSeconds
    } else {
        Write-Host ("  {0,-12} SKIP - not installed" -f $item.Name) -ForegroundColor DarkGray
    }
}
if (-not $plan) { Write-Host "  no offload apps found installed on this machine." -ForegroundColor Yellow; return }

$doARSO = -not $NoARSO
Write-Host ("`n  ARSO: {0}" -f $(if ($doARSO) { 'will enable (planned-restart auto sign-in)' } else { 'left as-is (-NoARSO)' }))

if (-not $Apply) {
    Write-Host "`nDRY RUN - nothing changed. Re-run with -Apply to register these.`n" -ForegroundColor Cyan
    return
}

if (-not $WhatIfPreference -and -not (Test-Admin)) { throw "Run elevated to register scheduled tasks and set ARSO." }

# ---------------------------------------------------------------- apply
Write-Host "`n=== Registering ===" -ForegroundColor Cyan
$user = "$env:USERDOMAIN\$env:USERNAME"

foreach ($p in $plan) {
    $taskName = "$TaskPrefix$($p.Name)"
    if (-not $PSCmdlet.ShouldProcess($taskName, 'Register logon autostart task')) { continue }

    # cmd /c start "" launches the app DETACHED and returns immediately, so the
    # task action completes in under a second and the app runs independently -
    # this sidesteps the scheduled-task execution-time-limit killing the app
    # after a few days, which a direct -Execute of the app would hit.
    $inner = if ($p.Args) { 'start "" "{0}" {1}' -f $p.Exe, $p.Args } else { 'start "" "{0}"' -f $p.Exe }
    $action = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument ('/c ' + $inner)

    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
    # LogonTrigger.Delay is ISO-8601; stagger the launches.
    $trigger.Delay = "PT$($p.Delay)S"

    # Limited (standard-user) is correct for user apps; Interactive so the window
    # lands on the actual desktop, not session 0.
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited

    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    # No execution-time limit: the detached-launch above means the action ends
    # fast anyway, but this is belt-and-braces.
    $settings.ExecutionTimeLimit = 'PT0S'
    # Do not start a second copy if one is somehow already launching.
    $settings.MultipleInstances = 'IgnoreNew'

    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings `
        -Description "Autostart $($p.Name) on the desktop at sign-in (11-desktop-autostart.ps1)" -Force | Out-Null
    Write-Host "  registered $taskName  (+$($p.Delay)s)" -ForegroundColor Green
}

# Prune stale autostart tasks for apps no longer installed, so a re-apply after
# an uninstall is truly idempotent - otherwise an orphan task keeps firing at a
# missing exe every logon and shows a failed launch.
$desired  = $plan | ForEach-Object { "$TaskPrefix$($_.Name)" }
$existing = Get-ScheduledTask -TaskName "$TaskPrefix*" -ErrorAction SilentlyContinue
foreach ($t in $existing) {
    if ($desired -notcontains $t.TaskName) {
        if ($PSCmdlet.ShouldProcess($t.TaskName, 'Unregister stale autostart task')) {
            Unregister-ScheduledTask -TaskName $t.TaskName -Confirm:$false
            Write-Host "  pruned stale $($t.TaskName)" -ForegroundColor DarkYellow
        }
    }
}

# ---------------------------------------------------------------- ARSO
if ($doARSO) {
    if ($PSCmdlet.ShouldProcess('ARSO', 'Enable Automatic Restart Sign-On')) {
        # ARSO is controlled by DisableAutomaticRestartSignOn under Policies\System
        # (the Windows Logon Options group-policy location), NOT the Winlogon key -
        # confirmed against Microsoft's ARSO docs. Writing it anywhere else is a
        # dead value Windows never reads. 0 = enabled; it is a policy flag, not a
        # stored password.
        $w = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
        if (-not (Test-Path $w)) { New-Item -Path $w -Force | Out-Null }
        New-ItemProperty -Path $w -Name DisableAutomaticRestartSignOn -Value 0 -PropertyType DWord -Force | Out-Null
        Write-Host "`n  ARSO enabled (auto sign-in after planned restarts, then auto re-lock)" -ForegroundColor Green
        Write-Host "  Note: does NOT cover cold boot after power loss - sign in once by hand there." -ForegroundColor DarkGray
    }
}

Write-Host @"

Done. Test it: sign out and back in - the apps should come up staggered.
For the reboot path: Windows Update restarts will auto sign-in via ARSO; a
power-loss cold boot needs one manual sign-in, then the tasks take over.

To see state later:  .\11-desktop-autostart.ps1 -Status
To undo:             .\11-desktop-autostart.ps1 -Remove

"@ -ForegroundColor Cyan
