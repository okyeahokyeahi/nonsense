<#
    Splits install.wim onto the USB as .swm chunks, using dism.exe.

    Why this exists: Split-WindowsImage (the PowerShell cmdlet) silently fails under PowerShell 7 -
    the DISM module throws "Class not registered", same fault that broke Get-AppxProvisionedPackage.
    dism.exe is version-agnostic and always present, so it is the reliable path.

    Run elevated. Assumes 00-make-windows-usb.ps1 already formatted and populated the stick.
#>
[CmdletBinding()]
param(
    [string] $IsoPath    = 'C:\Users\loebe\Downloads\Win11_25H2_English_x64_v2.iso',
    [string] $Usb        = 'D:',
    [int]    $SplitSizeMB = 3800   # under FAT32's 4 GB per-file ceiling
)
$ErrorActionPreference = 'Stop'
$log = "$PSScriptRoot\split-wim-$(Get-Date -Format 'HHmmss').log"
try { Start-Transcript -Path $log -Force | Out-Null } catch { }

$mounted = $null
try {
    if (-not (Test-Path $IsoPath))        { throw "ISO not found: $IsoPath" }
    if (-not (Test-Path "$Usb\setup.exe")) { throw "$Usb doesn't look like the prepared stick (no setup.exe)" }

    $mounted = Mount-DiskImage -ImagePath $IsoPath -PassThru
    $src = "$(($mounted | Get-Volume).DriveLetter):"
    Write-Output "ISO mounted at $src"

    $wim = "$src\sources\install.wim"
    if (-not (Test-Path $wim)) { throw "install.wim not found at $wim" }
    Write-Output ("install.wim is {0:N2} GB" -f ((Get-Item $wim).Length/1GB))

    # Clear any partial chunks from a failed run so we never mix generations.
    Get-ChildItem "$Usb\sources\install*.swm" -ErrorAction SilentlyContinue | Remove-Item -Force

    Write-Output "Splitting at ${SplitSizeMB} MB per chunk - reads ~7 GB and writes it over USB, be patient..."
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & dism.exe /Split-Image /ImageFile:"$wim" /SWMFile:"$Usb\sources\install.swm" /FileSize:$SplitSizeMB
    $rc = $LASTEXITCODE
    $sw.Stop()
    if ($rc -ne 0) { throw "dism /Split-Image failed with exit $rc" }
    Write-Output ("Split finished in {0:N1} min" -f $sw.Elapsed.TotalMinutes)

    $chunks = Get-ChildItem "$Usb\sources\install*.swm" | Sort-Object Name
    if (-not $chunks) { throw "no .swm chunks produced" }
    Write-Output "Produced $($chunks.Count) chunk(s):"
    foreach ($c in $chunks) { Write-Output ("   {0}  {1:N2} GB" -f $c.Name, ($c.Length/1GB)) }

    $over = $chunks | Where-Object { $_.Length -ge 4GB }
    if ($over) { throw "a chunk is >= 4 GB, FAT32 cannot hold it" }

    Write-Output ""
    Write-Output "SUCCESS - stick is complete and bootable."
}
catch { Write-Output "FAILED: $_" }
finally {
    if ($mounted) { try { Dismount-DiskImage -ImagePath $IsoPath | Out-Null; Write-Output "ISO dismounted" } catch { } }
    try { Stop-Transcript | Out-Null } catch { }
}
