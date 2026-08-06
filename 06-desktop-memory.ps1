<#
    06-desktop-memory.ps1
    ------------------------------------------------------------------
    Run this ON THE DESKTOP, ELEVATED. Makes this machine able to RUN
    high-memory applications without being killed by commit exhaustion.

    READ THIS FIRST - what this cannot do
    ------------------------------------------------------------------
    It does not borrow the laptop's RAM. RAM cannot be pooled across two
    Windows machines, by any tool. A process lives inside one machine's memory
    for its entire life - 04-workload-router.ps1 says the same thing in its own
    header, and nothing here changes that. Windows additionally refuses to back
    a pagefile with a network share or iSCSI target, so that route is closed as
    well.

    What it actually does
    ------------------------------------------------------------------
    Raises the COMMIT LIMIT - the ceiling on how much memory all processes may
    reserve at once, which is (physical RAM + pagefile). An app that asks for
    more than the commit limit fails to allocate and dies, even when it would
    only ever actively touch a fraction of what it reserved. Many memory-hungry
    apps are exactly that shape, so a big pagefile is often the difference
    between "runs" and "crashes on launch".

    The honest cost: pagefile memory is SSD-speed, not RAM-speed - roughly a
    thousand times slower to touch. If the app genuinely reads and writes across
    all of it, this turns a crash into a crawl. It buys headroom, not speed.
    The real fix is more DIMMs, so this reports whether you have free slots.

    USAGE
        .\06-desktop-memory.ps1                       # report only, changes nothing
        .\06-desktop-memory.ps1 -TargetCommitGB 48    # size the pagefile to reach 48 GB
        .\06-desktop-memory.ps1 -TargetCommitGB 48 -Drive D:
#>
[CmdletBinding()]
param(
    # Total commit limit you want (RAM + pagefile). 0 = report only.
    [int]    $TargetCommitGB = 0,
    [string] $Drive          = 'C:',
    # Refuse to eat more than this share of the drive's free space.
    [int]    $MaxDrivePctForPagefile = 50
)

$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this elevated (right-click PowerShell > Run as administrator)."
}

# ---------------------------------------------------------------- report
Write-Host "`n=== Physical memory ===" -ForegroundColor Cyan
$cs      = Get-CimInstance Win32_ComputerSystem
$os      = Get-CimInstance Win32_OperatingSystem
$ramGB   = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
Write-Host "  installed RAM   : $ramGB GB"

$dimms = Get-CimInstance Win32_PhysicalMemory
foreach ($d in $dimms) {
    Write-Host ("  slot {0,-14}: {1} GB  {2} MT/s  {3}" -f `
        $d.DeviceLocator, [math]::Round($d.Capacity/1GB,0), $d.Speed, $d.Manufacturer)
}

$array = Get-CimInstance Win32_PhysicalMemoryArray | Select-Object -First 1
if ($array) {
    # MaxCapacityEx (KB, uint64) is reliable; MaxCapacity (KB, uint32) overflows
    # above 4 TB and is wrong on plenty of older boards.
    $maxKB = if ($array.MaxCapacityEx) { $array.MaxCapacityEx } else { $array.MaxCapacity }
    $maxGB = [math]::Round($maxKB / 1MB, 0)
    $used  = ($dimms | Measure-Object).Count
    $slots = $array.MemoryDevices
    Write-Host "  slots used      : $used of $slots"
    Write-Host "  board maximum   : $maxGB GB" -ForegroundColor $(if ($maxGB -gt $ramGB) { 'Green' } else { 'Gray' })
    if ($slots -gt $used) {
        Write-Host "  -> $($slots - $used) free slot(s). Adding DIMMs is the only real fix here." -ForegroundColor Green
    } else {
        Write-Host "  -> no free slots. Raising RAM means replacing DIMMs with larger ones." -ForegroundColor Yellow
    }
}

Write-Host "`n=== Commit (the limit that actually kills allocations) ===" -ForegroundColor Cyan
# TotalVirtualMemorySize is the commit LIMIT in KB, not a per-process figure.
$commitLimitGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 1)
$commitFreeGB  = [math]::Round($os.FreeVirtualMemory     / 1MB, 1)
Write-Host "  commit limit    : $commitLimitGB GB  (RAM + pagefile)"
Write-Host "  commit available: $commitFreeGB GB"

Write-Host "`n=== Pagefile ===" -ForegroundColor Cyan
Write-Host "  system-managed  : $($cs.AutomaticManagedPagefile)"
$existing = Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue
if ($existing) {
    foreach ($p in $existing) {
        $init = if ($p.InitialSize -eq 0) { 'system-managed' } else { "$($p.InitialSize) MB" }
        $max  = if ($p.MaximumSize -eq 0) { 'system-managed' } else { "$($p.MaximumSize) MB" }
        Write-Host "  $($p.Name)  initial=$init  max=$max"
    }
} else {
    Write-Host "  no explicit pagefile setting (fully system-managed)"
}

if ($TargetCommitGB -le 0) {
    Write-Host @"

Report only - nothing changed. To raise the ceiling:

    .\06-desktop-memory.ps1 -TargetCommitGB <N>

Pick N as the largest total commit your app needs. A pagefile of (N - $ramGB) GB
gets created on $Drive. Remember this buys headroom at SSD speed, not RAM speed.

To place work on whichever machine has free RAM instead of enlarging this one:
    .\04-workload-router.ps1 -Status

"@ -ForegroundColor Cyan
    return
}

# ---------------------------------------------------------------- configure
Write-Host "`n=== Configuring pagefile for a $TargetCommitGB GB commit limit ===" -ForegroundColor Cyan

$needGB = $TargetCommitGB - [math]::Floor($ramGB)
if ($needGB -le 0) {
    Write-Host "  RAM alone ($ramGB GB) already meets $TargetCommitGB GB. Nothing to do." -ForegroundColor Green
    return
}

$vol    = Get-Volume -DriveLetter $Drive.TrimEnd(':')
$freeGB = [math]::Round($vol.SizeRemaining / 1GB, 1)
$capGB  = [math]::Floor($freeGB * $MaxDrivePctForPagefile / 100)
Write-Host "  $Drive has $freeGB GB free; cap is $MaxDrivePctForPagefile% = $capGB GB"

if ($needGB -gt $capGB) {
    throw "Need a ${needGB} GB pagefile but the cap on $Drive is ${capGB} GB. Free space, use -Drive, or raise -MaxDrivePctForPagefile."
}

$sizeMB = $needGB * 1024
Write-Host "  pagefile: $needGB GB ($sizeMB MB) on $Drive"

# A custom size is ignored while Windows is managing the pagefile itself, so
# this has to come first.
if ($cs.AutomaticManagedPagefile) {
    Get-CimInstance Win32_ComputerSystem | Set-CimInstance -Property @{ AutomaticManagedPagefile = $false }
    Write-Host "  disabled system-managed pagefile"
}

$path = "$Drive\pagefile.sys"
$this = Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ieq $path }

# Initial = Maximum keeps the file from fragmenting as it grows under pressure,
# which is when you least want it growing.
if ($this) {
    $this | Set-CimInstance -Property @{ InitialSize = $sizeMB; MaximumSize = $sizeMB }
    Write-Host "  updated $path" -ForegroundColor Green
} else {
    New-CimInstance -ClassName Win32_PageFileSetting `
        -Property @{ Name = $path; InitialSize = $sizeMB; MaximumSize = $sizeMB } | Out-Null
    Write-Host "  created $path" -ForegroundColor Green
}

Write-Host @"

REBOOT REQUIRED - the pagefile is only resized at boot.

After the reboot, confirm the new ceiling:
    (Get-CimInstance Win32_OperatingSystem).TotalVirtualMemorySize / 1MB

Expect roughly $TargetCommitGB GB. If it still reads $commitLimitGB GB, the
setting did not stick - check System Properties > Advanced > Performance >
Advanced > Virtual memory.

"@ -ForegroundColor Yellow
