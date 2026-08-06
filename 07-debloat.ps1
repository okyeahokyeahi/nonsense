<#
    07-debloat.ps1
    ------------------------------------------------------------------
    Removes preinstalled Windows apps nobody uses. Runs on EITHER machine,
    ELEVATED. Defaults to a dry run - it prints the plan and changes nothing
    until you pass -Remove.

    Why the profile switch matters
    ------------------------------------------------------------------
    The desktop is a services box; the laptop is the gaming machine. The Xbox
    stack is dead weight on one and load-bearing on the other:

      * Microsoft.XboxIdentityProvider is how games sign in to Xbox Live /
        Game Pass. Remove it on a gaming machine and affected titles simply
        fail to log in, with no useful error.
      * Microsoft.XboxGamingOverlay is Game Bar (Win+G) - some games rely on it
        for recording and the built-in FPS counter.

    So -Profile Laptop never touches the Xbox packages. -Profile Desktop does.

    The NEVER-REMOVE guard
    ------------------------------------------------------------------
    Every candidate is checked against $NeverRemove before anything happens,
    and a match is refused out loud. That list exists because these look like
    bloat and are not:

      Microsoft.DesktopAppInstaller  IS winget. Remove it and you lose the
                                     package manager 02 and 05 depend on.
      Microsoft.WindowsStore         near-impossible to restore cleanly.
      Microsoft.VCLibs / UI.Xaml /   shared runtimes. Removing them breaks
      NET.Native / WindowsAppRuntime OTHER apps, not this one.
      Microsoft.SecHealthUI          the Windows Security interface.
      *ShellExperienceHost,          Start menu and shell. Removing these can
      StartMenuExperienceHost,       leave you with no usable desktop.
      Client.CBS, Client.Core
      *ImageExtension /              HEIF/WebP/VP9/HEVC/AV1 codecs. Thumbnails
      *VideoExtension*               and playback break without them, which
                                     matters on a box serving media.
      Terminal, Calculator, Notepad, actually used daily; not bloat.
      Paint, ScreenSketch

    Reversibility
    ------------------------------------------------------------------
    Nearly everything here reinstalls from the Microsoft Store by name, and
    -Remove without -AllUsers leaves the provisioned copy intact so a NEW user
    account still gets it. -AllUsers strips the provisioned copy too, which is
    what you want on a machine you are keeping, and is the harder one to undo.

    USAGE
        .\07-debloat.ps1 -Profile Desktop                        # dry run
        .\07-debloat.ps1 -Profile Desktop -Remove -AllUsers
        .\07-debloat.ps1 -Profile Laptop  -Remove -Opinionated
        .\07-debloat.ps1 -Profile Desktop -Remove -DisableConsumerFeatures
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Desktop','Laptop')]
    [string] $Profile,

    [switch] $Remove,                    # without this, nothing changes
    [switch] $Opinionated,               # second tier: defensible either way
    [switch] $AllUsers,                  # also strip the provisioned copy
    [switch] $DisableConsumerFeatures    # stop Windows auto-installing suggested apps
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated (right-click PowerShell > Run as administrator)."
}

$log = "$PSScriptRoot\debloat-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
try { Start-Transcript -Path $log -Force | Out-Null } catch { }

# ---------------------------------------------------------------- PS7 shim
# The Appx module is a Windows PowerShell component. Under PowerShell 7 it
# throws 'Class not registered' - the same fault that broke
# Get-AppxProvisionedPackage and Split-WindowsImage (see 00b-split-wim.ps1).
# -UseWindowsPowerShell proxies it through 5.1, which works.
if ($PSVersionTable.PSVersion.Major -ge 6) {
    Write-Host "PowerShell $($PSVersionTable.PSVersion) - loading Appx via the 5.1 compatibility layer" -ForegroundColor DarkGray
    Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue
}

# ---------------------------------------------------------------- guard list
# Prefix matches. Anything starting with one of these is refused, no matter
# what the removal lists below say.
$NeverRemove = @(
    'Microsoft.WindowsStore'
    'Microsoft.StorePurchaseApp'
    'Microsoft.DesktopAppInstaller'          # winget
    'Microsoft.VCLibs'
    'Microsoft.UI.Xaml'
    'Microsoft.NET'
    'Microsoft.WindowsAppRuntime'
    'MicrosoftCorporationII.WinAppRuntime'
    'Microsoft.SecHealthUI'
    'Microsoft.Windows.ShellExperienceHost'
    'Microsoft.Windows.StartMenuExperienceHost'
    'Microsoft.Windows.Search'
    'MicrosoftWindows.Client.CBS'
    'MicrosoftWindows.Client.Core'
    'Microsoft.AAD.BrokerPlugin'
    'Microsoft.AccountsControl'
    'Microsoft.CredDialogHost'
    'Microsoft.Win32WebViewHost'
    'Microsoft.XboxGameCallableUI'           # shell component, not the Xbox app
    'Microsoft.WindowsTerminal'
    'Microsoft.WindowsCalculator'
    'Microsoft.WindowsNotepad'
    'Microsoft.Paint'
    'Microsoft.ScreenSketch'                 # Snipping Tool
    'Microsoft.HEIFImageExtension'
    'Microsoft.WebpImageExtension'
    'Microsoft.RawImageExtension'
    'Microsoft.VP9VideoExtensions'
    'Microsoft.HEVCVideoExtension'
    'Microsoft.AV1VideoExtension'
    'Microsoft.MPEG2VideoExtension'
    'Microsoft.EdgeWebView2Runtime'
    'Microsoft.MicrosoftEdge'
)

# ---------------------------------------------------------------- tier 1: safe
# Promotional, superseded, or simply never opened.
$Safe = @(
    'Microsoft.BingNews'
    'Microsoft.BingWeather'
    'Microsoft.BingFinance'
    'Microsoft.BingSports'
    'Microsoft.BingTranslator'
    'Microsoft.MicrosoftSolitaireCollection'
    'Microsoft.MicrosoftOfficeHub'           # "Microsoft 365" web shortcuts
    'Microsoft.SkypeApp'
    'Microsoft.MixedReality.Portal'
    'Microsoft.Getstarted'                   # "Tips"
    'Microsoft.Todos'
    'Microsoft.PowerAutomateDesktop'
    'Microsoft.WindowsFeedbackHub'
    'Microsoft.People'
    'Microsoft.WindowsMaps'
    'Microsoft.3DBuilder'
    'Microsoft.Print3D'
    'Microsoft.Microsoft3DViewer'
    'Microsoft.549981C3F5F10'                # Cortana
    'Clipchamp.Clipchamp'
    'MicrosoftTeams'                         # personal Teams / Chat
    'MSTeams'
    'Microsoft.OutlookForWindows'            # "new Outlook"
)

# ---------------------------------------------------------------- tier 2
# Reasonable people disagree about these, so they need -Opinionated.
$OpinionatedList = @(
    'Microsoft.ZuneMusic'                    # this IS Media Player on Win11
    'Microsoft.ZuneVideo'                    # Films & TV
    'Microsoft.windowscommunicationsapps'    # Mail & Calendar
    'Microsoft.YourPhone'                    # Phone Link
    'MicrosoftWindows.Client.WebExperience'  # Widgets board
    'Microsoft.WindowsSoundRecorder'
    'Microsoft.WindowsAlarms'
    'Microsoft.WindowsCamera'
    'Microsoft.MicrosoftStickyNotes'
    'Microsoft.QuickAssist'                  # you have RustDesk instead
    'Microsoft.Windows.DevHome'              # dev-flavoured, but almost nobody opens it
)

# ---------------------------------------------------------------- Xbox stack
$XboxStack = @(
    'Microsoft.GamingApp'                    # Xbox / Game Pass
    'Microsoft.Xbox.TCUI'
    'Microsoft.XboxGameOverlay'
    'Microsoft.XboxGamingOverlay'            # Game Bar
    'Microsoft.XboxIdentityProvider'         # Xbox Live sign-in for games
    'Microsoft.XboxSpeechToTextOverlay'
)

# ---------------------------------------------------------------- build target list
$targets = @($Safe)
if ($Opinionated) { $targets += $OpinionatedList }

if ($Profile -eq 'Desktop') {
    $targets += $XboxStack
} else {
    Write-Host "`nProfile Laptop: keeping the Xbox stack." -ForegroundColor Yellow
    Write-Host "  XboxIdentityProvider is required for Game Pass / Xbox Live sign-in," -ForegroundColor Yellow
    Write-Host "  and XboxGamingOverlay is Game Bar. Removing them breaks games." -ForegroundColor Yellow
}

# Enforce the guard regardless of what the lists above say.
$refused = $targets | Where-Object { $n = $_; $NeverRemove | Where-Object { $n -like "$_*" } }
if ($refused) {
    Write-Host "`nGUARD: refusing to touch $($refused -join ', ')" -ForegroundColor Red
    $targets = $targets | Where-Object { $_ -notin $refused }
}
$targets = $targets | Select-Object -Unique | Sort-Object

# ---------------------------------------------------------------- what is present
Write-Host "`n=== Installed on this machine ===" -ForegroundColor Cyan
$installed = Get-AppxPackage | Select-Object -ExpandProperty Name
$present = $targets | Where-Object { $installed -contains $_ }
$absent  = $targets | Where-Object { $installed -notcontains $_ }

# Deliberately NO early return when nothing is installed. -AllUsers strips the
# PROVISIONED copy and -DisableConsumerFeatures writes policy; neither depends on
# what is installed for the current user. Returning here made a follow-up run
# with those switches report "already clean" and do nothing at all.
if (-not $present) {
    Write-Host "  Nothing on the list is installed for this user." -ForegroundColor Green
} else {
    foreach ($p in $present) { Write-Host "  present : $p" }
}
if ($absent) { Write-Host "  ($($absent.Count) list entries not installed for this user)" -ForegroundColor DarkGray }

# ---------------------------------------------------------------- dry run
if (-not $Remove) {
    Write-Host @"

DRY RUN - nothing was changed. $($present.Count) package(s) would be removed.

  .\07-debloat.ps1 -Profile $Profile -Remove
  add -Opinionated               also remove Media Player, Mail, Widgets, Phone Link...
  add -AllUsers                  also strip the provisioned copy, so NEW accounts
                                 do not get them back
  add -DisableConsumerFeatures   stop Windows silently installing suggested apps

Most of these reinstall from the Microsoft Store by name if you change your mind.

"@ -ForegroundColor Cyan
    try { Stop-Transcript | Out-Null } catch { }
    return
}

# ---------------------------------------------------------------- remove
$done = 0; $failed = 0
if (-not $present) {
    Write-Host "`n=== Removing: nothing installed for this user, skipping ===" -ForegroundColor DarkGray
}
else {
Write-Host "`n=== Removing ===" -ForegroundColor Cyan
foreach ($pkg in $present) {
    try {
        if ($AllUsers) {
            Get-AppxPackage -Name $pkg -AllUsers | Remove-AppxPackage -AllUsers -ErrorAction Stop
        } else {
            Get-AppxPackage -Name $pkg | Remove-AppxPackage -ErrorAction Stop
        }
        Write-Host "  removed  $pkg" -ForegroundColor Green
        $done++
    } catch {
        Write-Host "  FAILED   $pkg  ($($_.Exception.Message.Split([Environment]::NewLine)[0]))" -ForegroundColor Yellow
        $failed++
    }
}
}

# ---------------------------------------------------------------- provisioned
if ($AllUsers) {
    Write-Host "`n=== Provisioned copies (so new accounts stay clean) ===" -ForegroundColor Cyan
    # Deliberately dism.exe, not Get-AppxProvisionedPackage: that cmdlet is the
    # one documented in this repo as throwing 'Class not registered'. dism.exe is
    # version-agnostic and always present.
    $raw = & dism.exe /Online /Get-ProvisionedAppxPackages 2>$null
    $pkgNames = $raw | Select-String '^PackageName\s*:\s*(.+)$' |
        ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() }

    # $targets, not $present: a package stays PROVISIONED - and so comes back for
    # every new account - even after it has been removed for the current user.
    # This is exactly the case you hit by removing first and adding -AllUsers after.
    $deprovisioned = 0
    foreach ($pkg in $targets) {
        foreach ($full in ($pkgNames | Where-Object { $_ -like "$pkg*" })) {
            & dism.exe /Online /Remove-ProvisionedAppxPackage /PackageName:$full | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-Host "  deprovisioned  $full" -ForegroundColor Green; $deprovisioned++ }
            else { Write-Host "  dism returned $LASTEXITCODE for $full" -ForegroundColor Yellow }
        }
    }
    if ($deprovisioned -eq 0) { Write-Host "  nothing left provisioned from the list" -ForegroundColor DarkGray }
}

# ---------------------------------------------------------------- consumer features
if ($DisableConsumerFeatures) {
    Write-Host "`n=== Stop Windows installing suggested apps ===" -ForegroundColor Cyan
    # This is the mechanism that silently drops games and promoted apps onto a
    # fresh install. Without it, some of what you just removed comes BACK.
    $cc = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
    if (-not (Test-Path $cc)) { New-Item -Path $cc -Force | Out-Null }
    New-ItemProperty -Path $cc -Name 'DisableWindowsConsumerFeatures'   -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -Path $cc -Name 'DisableCloudOptimizedContent'     -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -Path $cc -Name 'DisableConsumerAccountStateContent' -Value 1 -PropertyType DWord -Force | Out-Null
    Write-Host "  CloudContent policies set"

    $cdm = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    if (Test-Path $cdm) {
        foreach ($n in 'SilentInstalledAppsEnabled','PreInstalledAppsEnabled',
                       'OemPreInstalledAppsEnabled','SystemPaneSuggestionsEnabled',
                       'SoftLandingEnabled','RotatingLockScreenOverlayEnabled') {
            Set-ItemProperty -Path $cdm -Name $n -Value 0 -ErrorAction SilentlyContinue
        }
        Write-Host "  ContentDeliveryManager suggestions off (current user)"
    }
    Write-Host "  NOTE: on Windows 11 HOME some policy keys are honoured only partially." -ForegroundColor Yellow
    Write-Host "  The CloudContent ones above do work; do not expect full Enterprise behaviour." -ForegroundColor Yellow
}

Write-Host "`n=== Summary ===" -ForegroundColor Cyan
Write-Host "  removed : $done"
if ($failed) { Write-Host "  failed  : $failed  (usually a system-protected package)" -ForegroundColor Yellow }
Write-Host "  log     : $log" -ForegroundColor DarkGray
Write-Host @"

Sign out and back in for the Start menu to stop showing removed tiles.
To restore anything: search its name in the Microsoft Store.

"@ -ForegroundColor Green

try { Stop-Transcript | Out-Null } catch { }
