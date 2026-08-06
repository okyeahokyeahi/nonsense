<#
    WORKLOAD ROUTER — decides which machine a program should START on, then starts it there.

    ============================ READ THIS FIRST ============================
    This does NOT migrate running processes, and it does NOT pool RAM. Neither is possible on
    Windows. A process is bound to its machine's memory, handles, and GPU context for life.

    What this actually does:
      * measures live pressure (RAM / CPU / GPU) on BOTH machines
      * applies a per-program policy to pick a host
      * launches the program there — including GUI apps in the desktop's interactive session
      * tells you honestly when the answer is "start it locally anyway"
    =========================================================================

    Setup once:   .\04-workload-router.ps1 -Setup
    See state:    .\04-workload-router.ps1 -Status
    Launch:       .\04-workload-router.ps1 -Run qbittorrent
    Explain:      .\04-workload-router.ps1 -Run handbrake -WhatIf
#>
[CmdletBinding()]
param(
    [string] $Desktop      = 'DESKTOP-SERVICES',
    [string] $Run,
    [switch] $Status,
    [switch] $Setup,
    [switch] $WhatIf,
    [int]    $RamPressurePct = 80,   # laptop RAM % that counts as "busy"
    [int]    $CpuPressurePct = 70,
    [int]    $GpuBusyPct     = 40    # above this, assume gaming/GPU work — offload aggressively
)

$ErrorActionPreference = 'Stop'
$CredPath = "$PSScriptRoot\.desktop-cred.xml"

# ---------------------------------------------------------------- program catalog
# Policy:
#   Laptop         always local  — GPU-bound, latency-sensitive, or you're watching it
#   Desktop        always remote — always-on services, nobody watches them
#   PreferDesktop  remote IF the laptop is under pressure, else local
#   PreferLaptop   local unless the laptop is under pressure
#   MostFreeRam    whichever machine has more FREE RAM right now
#
# MostFreeRam exists because "where is there memory" is a different question from
# "is the laptop busy". A 60%-CPU laptop with 20 GB free is still the right host
# for a memory-hungry job; the generic $busy check would wrongly evict it. Tag
# high-memory work with this, and GPU/CPU-heavy work with 'Laptop'.
# NOTE: it does a live remote probe, so it costs a WinRM round-trip per launch.
$Catalog = @(
    @{ Key='qbittorrent'; Policy='Desktop';       Exe='C:\Program Files\qBittorrent\qbittorrent.exe';       Gui=$true  }
    @{ Key='jellyfin';    Policy='Desktop';       Exe='C:\Program Files\Jellyfin\Server\jellyfin.exe';      Gui=$false }
    @{ Key='syncthing';   Policy='Desktop';       Exe='C:\Program Files\Syncthing\syncthing.exe';           Gui=$false }
    @{ Key='mcserver';    Policy='Desktop';       Exe='C:\Servers\neoforge-1.21.1\run.bat';                 Gui=$false }
    # 'Desktop', not 'PreferDesktop', deliberately. PreferDesktop decides from
    # CURRENT pressure, and you open your browser BEFORE launching the game - at
    # which point the GPU is idle, so it would route local and defeat the whole
    # point. Pinning it here means the tabs are already on the other box by the
    # time the game starts. Switch to 'PreferDesktop' if you would rather have it
    # local whenever the laptop happens to be quiet.
    @{ Key='chrome';      Policy='Desktop';       Exe='C:\Program Files\Google\Chrome\Application\chrome.exe'; Gui=$true }
    @{ Key='handbrake';   Policy='PreferDesktop'; Exe='C:\Program Files\HandBrake\HandBrake.exe';           Gui=$true  }
    @{ Key='ffmpeg';      Policy='PreferDesktop'; Exe='ffmpeg.exe';                                          Gui=$false }
    @{ Key='blender';     Policy='Laptop';        Exe='C:\Program Files\Blender Foundation\Blender\blender.exe'; Gui=$true }

    # ---- offload workstation set: these run on the DESKTOP to spare the laptop ----
    # Discord cannot be launched by its own exe: the stable path is Update.exe with
    # --processStart, because the real binary lives in a versioned app-<n> folder
    # that changes on every update.
    @{ Key='discord';     Policy='Desktop';       Exe="$env:LOCALAPPDATA\Discord\Update.exe"; Args='--processStart Discord.exe'; Gui=$true }
    # Moved from 'Laptop' to 'Desktop': coding now happens on the desktop so the
    # laptop stays free. Note this contradicts the README's original routing table.
    @{ Key='vscode';      Policy='Desktop';       Exe="$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe";   Gui=$true }
    @{ Key='vs2022';      Policy='Desktop';       Exe='C:\Program Files\Microsoft Visual Studio\2022\Community\Common7\IDE\devenv.exe'; Gui=$true }
    # Claude desktop is not listed because its install path varies by installer
    # version. Find it once (Get-ChildItem $env:LOCALAPPDATA -Filter 'claude*.exe'
    # -Recurse -Depth 3) and add an entry in the same shape.
)

# CAVEAT on the $env:LOCALAPPDATA entries above: that variable expands on the
# machine running THIS script (the laptop), but the path is used on the desktop.
# It only resolves because both machines use the same account name. Rename either
# user and these break - switch them to a literal C:\Users\<name>\... if you do.

# ---------------------------------------------------------------- pressure probes
function Get-Pressure {
    $os     = Get-CimInstance Win32_OperatingSystem
    $ramPct = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize * 100, 1)
    $cpuPct = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average, 1)
    $gpuPct = $null
    try {
        $smi = & nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null
        if ($smi) { $gpuPct = [int]($smi | Select-Object -First 1) }
    } catch { }
    [pscustomobject]@{
        Host   = $env:COMPUTERNAME
        RamPct = $ramPct
        RamFreeGB = [math]::Round($os.FreePhysicalMemory/1MB, 1)
        CpuPct = $cpuPct
        GpuPct = $gpuPct
    }
}

function Get-DesktopCred {
    if (-not (Test-Path $CredPath)) { throw "No stored credential. Run -Setup first." }
    Import-Clixml $CredPath        # DPAPI: only decryptable by this user on this machine
}

function Get-RemotePressure {
    param($Cred)
    try {
        Invoke-Command -ComputerName $Desktop -Credential $Cred -ScriptBlock ${function:Get-Pressure} -ErrorAction Stop
    } catch {
        Write-Verbose "remote probe failed: $_"
        $null
    }
}

# ---------------------------------------------------------------- setup
if ($Setup) {
    Write-Host "`n=== Workload router setup ===`n" -ForegroundColor Cyan
    # Writing WSMan:\localhost\Client\TrustedHosts is an admin-only operation. Without this
    # check the script gets all the way to Set-Item and dies with 'Access is denied' AFTER
    # you've already typed the desktop credential into Get-Credential.
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
            ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "-Setup must run elevated (it edits WSMan TrustedHosts). Re-run as administrator."
    }
    Write-Host "On the DESKTOP, run this once (elevated):" -ForegroundColor Yellow
    Write-Host "    Enable-PSRemoting -Force`n"
    Write-Host "Now configuring this laptop..." -ForegroundColor Cyan

    $cur = (Get-Item WSMan:\localhost\Client\TrustedHosts).Value
    if ($cur -notlike "*$Desktop*") {
        $new = if ($cur) { "$cur,$Desktop" } else { $Desktop }
        Set-Item WSMan:\localhost\Client\TrustedHosts -Value $new -Force
        Write-Host "  TrustedHosts -> $new"
    } else { Write-Host "  TrustedHosts already contains $Desktop" }

    Write-Host "`nEnter the DESKTOP's Windows account (used to launch things remotely):"
    Get-Credential -Message "Desktop account for $Desktop" | Export-Clixml $CredPath
    Write-Host "  credential saved (DPAPI-encrypted, this user only): $CredPath" -ForegroundColor Green

    Write-Host "`nTesting connection..." -ForegroundColor Cyan
    $p = Get-RemotePressure -Cred (Get-DesktopCred)
    if ($p) { Write-Host "  OK — $($p.Host): RAM $($p.RamPct)%  CPU $($p.CpuPct)%" -ForegroundColor Green }
    else    { Write-Host "  FAILED — is the desktop on and Enable-PSRemoting done?" -ForegroundColor Red }
    return
}

# ---------------------------------------------------------------- status
$local = Get-Pressure
if ($Status) {
    Write-Host "`n=== Machine pressure ===`n" -ForegroundColor Cyan
    $remote = if (Test-Path $CredPath) { Get-RemotePressure -Cred (Get-DesktopCred) } else { $null }
    @($local, $remote) | Where-Object { $_ } | Format-Table `
        Host, @{n='RAM%';e={$_.RamPct}}, @{n='FreeGB';e={$_.RamFreeGB}},
        @{n='CPU%';e={$_.CpuPct}}, @{n='GPU%';e={if($null -ne $_.GpuPct){$_.GpuPct}else{'n/a'}}} -AutoSize
    if (-not $remote) { Write-Host "Desktop unreachable — everything routes locally.`n" -ForegroundColor Yellow }

    $busy = ($local.RamPct -ge $RamPressurePct) -or ($local.CpuPct -ge $CpuPressurePct) -or
            ($null -ne $local.GpuPct -and $local.GpuPct -ge $GpuBusyPct)
    Write-Host ("Laptop is currently: {0}`n" -f $(if($busy){'BUSY — offload what you can'}else{'relaxed — run things locally'})) `
        -ForegroundColor $(if($busy){'Yellow'}else{'Green'})
    return
}

if (-not $Run) { Write-Host "Nothing to do. Use -Status, -Setup, or -Run <key>." -ForegroundColor Yellow
                 Write-Host "Known: $(($Catalog.Key) -join ', ')"; return }

# ---------------------------------------------------------------- placement
$item = $Catalog | Where-Object Key -eq $Run | Select-Object -First 1
if (-not $item) { throw "Unknown program '$Run'. Known: $(($Catalog.Key) -join ', ')" }

$busy = ($local.RamPct -ge $RamPressurePct) -or ($local.CpuPct -ge $CpuPressurePct) -or
        ($null -ne $local.GpuPct -and $local.GpuPct -ge $GpuBusyPct)

$target, $why = switch ($item.Policy) {
    'Laptop'        { 'Laptop',  'policy: always local (GPU/latency-bound)' }
    'Desktop'       { 'Desktop', 'policy: always remote (always-on service)' }
    'PreferDesktop' { if ($busy) { 'Desktop','laptop under pressure' } else { 'Laptop','laptop is free, local is faster' } }
    'PreferLaptop'  { if ($busy) { 'Desktop','laptop under pressure' } else { 'Laptop','policy: prefer local' } }
    'MostFreeRam'   {
        # Compare actual free RAM on both machines. This is the one policy that
        # cannot be decided from local state alone, so it pays for a live probe.
        $r = if (Test-Path $CredPath) { Get-RemotePressure -Cred (Get-DesktopCred) } else { $null }
        if (-not $r) {
            'Laptop', 'desktop unreachable - nowhere else to put it'
        } elseif ($r.RamFreeGB -gt $local.RamFreeGB) {
            'Desktop', ('desktop has {0} GB free vs laptop {1} GB' -f $r.RamFreeGB, $local.RamFreeGB)
        } else {
            'Laptop',  ('laptop has {0} GB free vs desktop {1} GB' -f $local.RamFreeGB, $r.RamFreeGB)
        }
    }
}

# The desktop is strictly slower. Sending work there is only ever about keeping the laptop free.
if ($target -eq 'Desktop' -and -not (Test-Path $CredPath)) { $target,$why = 'Laptop','no desktop credential — run -Setup' }

Write-Host "`n$($item.Key): -> $target  ($why)" -ForegroundColor Cyan
Write-Host ("  laptop RAM {0}%  CPU {1}%  GPU {2}" -f $local.RamPct, $local.CpuPct,
            $(if($null -ne $local.GpuPct){"$($local.GpuPct)%"}else{'n/a'}))

if ($WhatIf) { Write-Host "  (WhatIf — not launching)`n" -ForegroundColor Yellow; return }

# ---------------------------------------------------------------- launch
if ($target -eq 'Laptop') {
    if (-not (Test-Path $item.Exe)) { throw "Not found locally: $($item.Exe)" }
    if ($item.Args) { Start-Process $item.Exe -ArgumentList $item.Args }
    else            { Start-Process $item.Exe }
    Write-Host "  started locally`n" -ForegroundColor Green
    return
}

$cred = Get-DesktopCred
if ($item.Gui) {
    # PS Remoting runs in session 0, so a GUI app launched via Invoke-Command is INVISIBLE on the
    # desktop's screen. Registering an interactive scheduled task and firing it is the way to get a
    # window onto the desktop's actual desktop.
    Invoke-Command -ComputerName $Desktop -Credential $cred -ArgumentList $item.Exe, $item.Key, $item.Args -ScriptBlock {
        param($exe, $key, $argline)
        $name = "router-$key"
        # /tr takes the whole command line, so arguments go inside it after the
        # quoted exe path.
        $tr = if ($argline) { "`"$exe`" $argline" } else { "`"$exe`"" }
        schtasks /create /tn $name /tr $tr /sc once /st 00:00 /it /f /rl LIMITED | Out-Null
        schtasks /run /tn $name | Out-Null
        Start-Sleep -Seconds 2
        schtasks /delete /tn $name /f | Out-Null
    }
    Write-Host "  started on $Desktop in its interactive session`n" -ForegroundColor Green
} else {
    Invoke-Command -ComputerName $Desktop -Credential $cred -ArgumentList $item.Exe, $item.Args -ScriptBlock {
        param($exe, $argline)
        if ($argline) { Start-Process $exe -ArgumentList $argline -WindowStyle Hidden }
        else          { Start-Process $exe -WindowStyle Hidden }
    }
    Write-Host "  started on $Desktop (headless)`n" -ForegroundColor Green
}
