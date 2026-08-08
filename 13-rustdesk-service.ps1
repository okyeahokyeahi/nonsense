<#
    13-rustdesk-service.ps1
    ------------------------------------------------------------------
    Run this ON THE DESKTOP, ELEVATED. Fixes the headless lock-screen trap for
    good: it installs RustDesk as a Windows SERVICE, so RustDesk answers even
    when nobody is logged in - meaning after any reboot you can connect from
    the laptop and log the desktop in remotely, with no monitor.

    Without the service, RustDesk only starts after someone logs in, so a
    headless desktop that reboots to the lock screen is unreachable ("no host")
    until you physically plug a monitor in. This closes that gap.

    It also sets a fresh permanent password (so unattended connect works) and
    prints the desktop's ID. Nothing here is stored in the repo - the password
    is generated at run time and printed to your screen only.

    USAGE
        .\13-rustdesk-service.ps1
        .\13-rustdesk-service.ps1 -Password 'ChooseYourOwn'
#>
[CmdletBinding()]
param(
    [string] $Password = ''
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated (right-click PowerShell > Run as administrator)."
}

# ---------------------------------------------------------------- find rustdesk
$exe = @(
    "$env:ProgramFiles\RustDesk\rustdesk.exe",
    "${env:ProgramFiles(x86)}\RustDesk\rustdesk.exe",
    "$env:LOCALAPPDATA\RustDesk\rustdesk.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $exe) { throw "rustdesk.exe not found. Install RustDesk first (05-desktop-remote.ps1), then re-run." }
Write-Host "`nUsing: $exe" -ForegroundColor DarkGray

# ---------------------------------------------------------------- password
if (-not $Password) {
    # Unambiguous charset (no 0/O/1/l/I). Generated locally, printed once, never committed.
    $chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
    $Password = -join (1..14 | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
}

# ---------------------------------------------------------------- install service
Write-Host "`n=== 1. Install RustDesk as a service ===" -ForegroundColor Cyan
& $exe --install-service
Start-Sleep -Seconds 3
$svc = Get-Service -Name RustDesk -ErrorAction SilentlyContinue
if ($svc) {
    Set-Service -Name RustDesk -StartupType Automatic -ErrorAction SilentlyContinue
    if ($svc.Status -ne 'Running') { Start-Service RustDesk -ErrorAction SilentlyContinue }
    Write-Host "  service '$($svc.Name)' -> Automatic, status: $((Get-Service RustDesk).Status)" -ForegroundColor Green
} else {
    Write-Host "  RustDesk service not detected yet. Open RustDesk once and toggle 'Enable service' if this persists." -ForegroundColor Yellow
}

# ---------------------------------------------------------------- permanent password
Write-Host "`n=== 2. Set permanent password ===" -ForegroundColor Cyan
& $exe --password $Password
Start-Sleep -Seconds 2
Write-Host "  attempted to set a permanent password" -ForegroundColor Green
Write-Host "  (RustDesk only accepts a NEW password via CLI the first time; if one" -ForegroundColor DarkGray
Write-Host "   was already set, your existing password still applies.)" -ForegroundColor DarkGray

# ---------------------------------------------------------------- id
Write-Host "`n=== 3. This desktop's RustDesk ID ===" -ForegroundColor Cyan
$id = (& $exe --get-id 2>$null | Select-Object -First 1)
if (-not $id) {
    # Fallback: read it from the config if the CLI stays quiet (known on some Windows builds).
    $toml = @(
        "$env:APPDATA\RustDesk\config\RustDesk.toml",
        "C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\config\RustDesk.toml"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($toml) { $id = (Select-String -Path $toml -Pattern "^\s*id\s*=\s*'?`"?([0-9]+)" -ErrorAction SilentlyContinue | ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1) }
}
if (-not $id) { $id = '(read it off the RustDesk window - CLI did not report it)' }

# ---------------------------------------------------------------- report
Write-Host "`n============================================================" -ForegroundColor Green
Write-Host "  DONE. Connect from the LAPTOP with:" -ForegroundColor Green
Write-Host ""
Write-Host "     ID:        $id"
Write-Host "     Password:  $Password"
Write-Host ""
Write-Host "  WRITE THESE DOWN. The service means the desktop is now reachable" -ForegroundColor Green
Write-Host "  at the lock screen too - a reboot no longer needs a monitor." -ForegroundColor Green
Write-Host "============================================================`n" -ForegroundColor Green
