<#
    00-make-windows-usb.ps1
    ------------------------------------------------------------------
    Builds a UEFI-bootable Windows 11 installer / recovery stick from an
    ISO you already have. Run this ON THE LAPTOP, ELEVATED.

    Why this exists
    ---------------
    The desktop's Windows image is already built and installed - this stick is
    NOT for a reinstall. Its real value right now is the recovery environment:
    booting it gives you Repair your computer > Troubleshoot > Startup Settings
    > Safe Mode, which is otherwise unreachable from Windows' out-of-box setup.
    That is the route to a low-resolution display and a working command prompt
    on a machine whose GPU driver is broken.

    Why not just copy the ISO contents
    ----------------------------------
    UEFI firmware boots from FAT32, but install.wim in this ISO is 7.06 GB and
    FAT32 caps a single file at 4 GB. So everything else is copied verbatim and
    install.wim is split into install.swm chunks, which Windows Setup reads
    natively. This is the standard, fully supported approach - no third-party
    tool needed.

    Safety
    ------
    Refuses to touch anything that is not a plausible USB stick: must be
    BusType USB, 8-128 GB, and neither the system nor the boot disk. If more
    than one candidate exists it stops and makes you pass -DiskNumber.

    USAGE
        Right-click PowerShell > Run as administrator, then:
            cd "$env:USERPROFILE\Desktop\two-machine-setup"
            .\00-make-windows-usb.ps1

        It shows the target and asks for confirmation before erasing anything.
        Add -Force to skip the prompt, or -DiskNumber N to be explicit.
#>
[CmdletBinding()]
param(
    [string] $IsoPath    = "$env:USERPROFILE\Downloads\Win11_25H2_English_x64_v2.iso",
    [int]    $DiskNumber = -1,          # -1 = auto-detect
    [string] $VolumeLabel = 'WIN11',
    [int]    $SplitSizeMB = 3800,       # keep each chunk under FAT32's 4 GB ceiling
    [switch] $Force
)

$ErrorActionPreference = 'Stop'

function Fail($msg) { Write-Host "`nERROR: $msg`n" -ForegroundColor Red; exit 1 }

# ---------------------------------------------------------------- elevation
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Fail "Run this elevated (right-click PowerShell > Run as administrator)."
}

# ---------------------------------------------------------------- the ISO
Write-Host "`n=== 1. Source ISO ===" -ForegroundColor Cyan
if (-not (Test-Path $IsoPath)) { Fail "ISO not found: $IsoPath" }
$isoSize = [math]::Round((Get-Item $IsoPath).Length / 1GB, 2)
Write-Host "  $IsoPath  ($isoSize GB)"

# ---------------------------------------------------------------- the target
Write-Host "`n=== 2. Target USB ===" -ForegroundColor Cyan

if ($DiskNumber -ge 0) {
    $target = Get-Disk -Number $DiskNumber
} else {
    # Deliberately narrow: USB bus, sane stick size, and definitively not the
    # machine's own system/boot disk.
    $candidates = Get-Disk | Where-Object {
        $_.BusType -eq 'USB' -and
        $_.Size -gt 8GB -and $_.Size -lt 128GB -and
        -not $_.IsSystem -and -not $_.IsBoot
    }
    if (-not $candidates)              { Fail "No USB disk between 8 and 128 GB found. Plug the stick in." }
    if ($candidates.Count -gt 1) {
        Write-Host "  Multiple candidates:" -ForegroundColor Yellow
        $candidates | Select-Object Number, FriendlyName,
            @{n='SizeGB';e={[math]::Round($_.Size/1GB,2)}} | Format-Table -AutoSize
        Fail "Ambiguous. Re-run with -DiskNumber <N>."
    }
    $target = $candidates
}

# Belt and braces - never proceed against the OS disk even if forced.
if ($target.IsSystem -or $target.IsBoot) { Fail "Disk $($target.Number) is the system/boot disk. Refusing." }
if ($target.BusType -ne 'USB')           { Fail "Disk $($target.Number) is $($target.BusType), not USB. Refusing." }

$targetGB = [math]::Round($target.Size / 1GB, 2)
Write-Host "  Disk $($target.Number): $($target.FriendlyName)  $targetGB GB  ($($target.BusType))"

if ($targetGB -lt ($isoSize + 1)) {
    Fail "Stick is $targetGB GB but the ISO contents need roughly $([math]::Round($isoSize + 1,2)) GB."
}

# ---------------------------------------------------------------- confirm
if (-not $Force) {
    Write-Host "`n  *** ALL DATA ON DISK $($target.Number) WILL BE ERASED ***" -ForegroundColor Yellow
    $answer = Read-Host "  Type ERASE to continue"
    if ($answer -ne 'ERASE') { Write-Host "  Aborted - nothing changed.`n"; exit 0 }
}

# ---------------------------------------------------------------- format
Write-Host "`n=== 3. Partition + format (MBR / FAT32) ===" -ForegroundColor Cyan
# MBR + FAT32 is the most broadly compatible combination: UEFI firmware boots
# FAT32 directly, and MBR keeps older/quirky firmware happy. GPT would also
# work on modern boards but buys nothing here.
Clear-Disk -Number $target.Number -RemoveData -RemoveOEM -Confirm:$false
Initialize-Disk -Number $target.Number -PartitionStyle MBR -Confirm:$false -ErrorAction SilentlyContinue

$part = New-Partition -DiskNumber $target.Number -UseMaximumSize -AssignDriveLetter -IsActive
$usb  = "$($part.DriveLetter):"
Format-Volume -Partition $part -FileSystem FAT32 -NewFileSystemLabel $VolumeLabel -Confirm:$false | Out-Null
Write-Host "  formatted $usb as FAT32, label $VolumeLabel, partition marked active"

# ---------------------------------------------------------------- copy
Write-Host "`n=== 4. Copy ISO contents (excluding install.wim) ===" -ForegroundColor Cyan
$img = Mount-DiskImage -ImagePath $IsoPath -PassThru
try {
    $src = "$(($img | Get-Volume).DriveLetter):"
    Write-Host "  ISO mounted at $src"

    # /XF excludes install.wim - it gets split in the next step instead.
    # /NFL /NDL keep the log readable; /R:1 /W:1 so a bad sector fails fast.
    robocopy "$src\" "$usb\" /E /XF install.wim /NFL /NDL /NJH /R:1 /W:1 | Out-Null
    if ($LASTEXITCODE -ge 8) { Fail "robocopy failed with exit code $LASTEXITCODE" }
    Write-Host "  copied boot files, EFI loaders, sources and support"

    # ------------------------------------------------------------ split wim
    Write-Host "`n=== 5. Split install.wim into FAT32-safe chunks ===" -ForegroundColor Cyan
    $wim = "$src\sources\install.wim"
    if (-not (Test-Path $wim)) { Fail "install.wim not found in the ISO at $wim" }

    $wimGB = [math]::Round((Get-Item $wim).Length / 1GB, 2)
    Write-Host "  install.wim is $wimGB GB - splitting at ${SplitSizeMB} MB per chunk"
    Write-Host "  This reads and writes ~$wimGB GB over USB. Expect 10-40 minutes." -ForegroundColor Yellow

    # Split-WindowsImage (the DISM PowerShell module) throws 'Class not registered' under
    # PowerShell 7 and silently produces nothing - the same fault documented in
    # 00b-split-wim.ps1. dism.exe is version-agnostic and always present, so use it here too.
    & dism.exe /Split-Image /ImageFile:"$wim" /SWMFile:"$usb\sources\install.swm" /FileSize:$SplitSizeMB | Out-Null
    if ($LASTEXITCODE -ne 0) { Fail "dism /Split-Image failed with exit code $LASTEXITCODE" }

    $chunks = Get-ChildItem "$usb\sources\install*.swm" | Sort-Object Name
    Write-Host "  produced $($chunks.Count) chunk(s):"
    foreach ($c in $chunks) { Write-Host "    $($c.Name)  $([math]::Round($c.Length/1GB,2)) GB" }
}
finally {
    Dismount-DiskImage -ImagePath $IsoPath | Out-Null
    Write-Host "`n  ISO dismounted."
}

# ---------------------------------------------------------------- legacy boot
Write-Host "`n=== 6. Legacy BIOS boot code (best effort) ===" -ForegroundColor Cyan
# UEFI boot needs none of this - FAT32 plus \efi\boot\bootx64.efi is enough.
# Writing NT60 boot code additionally lets the stick boot on a legacy/CSM-only
# board, which is worth having on 2013-era hardware.
$bootsect = Get-ChildItem "$usb\boot\bootsect.exe" -ErrorAction SilentlyContinue
if ($bootsect) {
    & $bootsect.FullName /nt60 $usb /mbr | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host "  NT60 boot code written - stick boots UEFI and legacy" }
    else { Write-Host "  bootsect returned $LASTEXITCODE - UEFI boot still fine" -ForegroundColor Yellow }
} else {
    Write-Host "  bootsect.exe not in this ISO - UEFI boot only (fine, BIOS is set to UEFI)" -ForegroundColor Yellow
}

# ---------------------------------------------------------------- verify
Write-Host "`n=== 7. Verify ===" -ForegroundColor Cyan
$checks = @{
    'EFI boot loader'   = "$usb\efi\boot\bootx64.efi"
    'Legacy boot mgr'   = "$usb\bootmgr"
    'Setup executable'  = "$usb\setup.exe"
    'Boot WIM'          = "$usb\sources\boot.wim"
    'Split image (1st)' = "$usb\sources\install.swm"
}
$ok = $true
foreach ($name in $checks.Keys | Sort-Object) {
    if (Test-Path $checks[$name]) { Write-Host "  OK      $name" -ForegroundColor Green }
    else { Write-Host "  MISSING $name  ($($checks[$name]))" -ForegroundColor Red; $ok = $false }
}

$vol = Get-Volume -DriveLetter $part.DriveLetter
Write-Host "`n  $usb  $($vol.FileSystemLabel)  $([math]::Round(($vol.Size-$vol.SizeRemaining)/1GB,2)) GB used of $([math]::Round($vol.Size/1GB,2)) GB"

if ($ok) {
    Write-Host "`nDone. Stick is bootable." -ForegroundColor Green
    Write-Host @"

To reach Safe Mode on the desktop (which is what you actually need right now):
  1. Boot the desktop from this stick (F8/F11/F12/Del for the boot menu - varies by board)
  2. At the Windows Setup language screen, click 'Next', then 'Repair your computer'
     (bottom-left) - do NOT click Install
  3. Troubleshoot > Advanced options > Startup Settings > Restart > Safe Mode
  4. Safe Mode forces a basic display driver, so you should get a usable picture
"@ -ForegroundColor Cyan
} else {
    Write-Host "`nFinished with missing files - do not trust this stick.`n" -ForegroundColor Red
}
