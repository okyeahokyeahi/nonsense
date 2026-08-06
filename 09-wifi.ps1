<#
    09-wifi.ps1
    ------------------------------------------------------------------
    Works out why Wi-Fi hardware that is physically present does not appear in
    Windows, and fixes the causes that CAN be fixed from software.

    Run on the machine with the missing Wi-Fi. Reports by default; -Fix acts.
    -Fix needs elevation.

    Why Wi-Fi goes missing on a fresh install
    ------------------------------------------------------------------
    In rough order of likelihood on a 2013-era desktop:

      1. NO DRIVER. By far the most common. A clean Windows 11 install carries
         no OEM drivers, and Microsoft dropped in-box support for a lot of
         older Wi-Fi silicon - Broadcom especially. An undriven card does not
         show up as a network adapter at all: it sits under "Other devices" as
         an unknown "Network Controller" with PNP problem code 28. That is why
         Get-NetAdapter looks like the hardware is absent when it is not.
      2. WlanSvc STOPPED. The Wireless AutoConfig service drives all Wi-Fi. If
         it is not running there is no Wi-Fi UI at all, driver or no driver.
      3. DEVICE DISABLED, in Device Manager or by a previous owner.
      4. RADIO OFF / airplane mode, or a BIOS toggle for an onboard adapter.
      5. ANTENNA NOT CONNECTED. The card enumerates, the driver loads, and it
         sees no networks. Common on PCIe cards where the pigtails were never
         attached.

    This script identifies which of those applies, fixes 2 and 3, and for 1
    prints the hardware IDs you need to find the right driver.

    USAGE
        .\09-wifi.ps1
        .\09-wifi.ps1 -Fix        # elevated
#>
[CmdletBinding()]
param(
    [switch] $Fix
)

$ErrorActionPreference = 'Continue'

$elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
            ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($Fix -and -not $elevated) { throw "-Fix needs an elevated shell." }

function Head($t) { Write-Host "`n=== $t ===" -ForegroundColor Cyan }

# ---------------------------------------------------------------- 1. adapters
Head '1. Network adapters Windows can see'
$all = Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue
if (-not $all) { Write-Host "  none at all - that is very unusual" -ForegroundColor Red }
foreach ($a in $all) {
    $col = switch ($a.Status) { 'Up' { 'Green' } 'Disabled' { 'Yellow' } default { 'Gray' } }
    Write-Host ("  {0,-10} {1,-22} {2}" -f $a.Status, $a.Name, $a.InterfaceDescription) -ForegroundColor $col
}

# PhysicalMediaType is the reliable Wi-Fi tell; MediaType says '802.3' on plenty
# of wireless adapters because they emulate Ethernet to the stack.
$wifi = $all | Where-Object {
    $_.PhysicalMediaType -eq 'Native 802.11' -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless|802\.11|WLAN'
}
if ($wifi) {
    Write-Host "`n  Wi-Fi adapter(s) recognised:" -ForegroundColor Green
    foreach ($w in $wifi) { Write-Host ("    {0}  [{1}]" -f $w.InterfaceDescription, $w.Status) }
} else {
    Write-Host "`n  No Wi-Fi adapter recognised by the network stack." -ForegroundColor Yellow
    Write-Host "  That usually means no driver, not absent hardware - see section 3." -ForegroundColor Yellow
}

# ---------------------------------------------------------------- 2. service
Head '2. Wireless AutoConfig service (WlanSvc)'
$svc = Get-Service WlanSvc -ErrorAction SilentlyContinue
if (-not $svc) {
    Write-Host "  WlanSvc not present - the WLAN feature may not be installed" -ForegroundColor Red
} else {
    Write-Host "  status=$($svc.Status)  startup=$($svc.StartType)"
    if ($svc.Status -ne 'Running') {
        Write-Host "  Wi-Fi cannot work while this is stopped." -ForegroundColor Yellow
        if ($Fix) {
            try {
                Set-Service WlanSvc -StartupType Automatic -ErrorAction Stop
                Start-Service WlanSvc -ErrorAction Stop
                Write-Host "  -> set Automatic and started" -ForegroundColor Green
            } catch { Write-Host "  -> failed: $($_.Exception.Message)" -ForegroundColor Red }
        } else { Write-Host "  Re-run with -Fix to start it." -ForegroundColor Cyan }
    }
}

# ---------------------------------------------------------------- 3. undriven
Head '3. Devices with no working driver (where undriven Wi-Fi hides)'
# Problem code 28 = "The drivers for this device are not installed."
$broken = Get-PnpDevice -ErrorAction SilentlyContinue |
    Where-Object { $_.Status -ne 'OK' -and $_.Status -ne 'Unknown' -or $_.Problem -eq 28 } |
    Where-Object { $_.Class -in @('Net','Unknown',$null) -or $_.FriendlyName -match 'Network|Wireless|WLAN|Wi-?Fi' }

if (-not $broken) {
    Write-Host "  Nothing broken and nothing undriven." -ForegroundColor Green
} else {
    foreach ($d in $broken) {
        Write-Host ("  {0,-10} {1}" -f $d.Status, $d.FriendlyName) -ForegroundColor Yellow
        Write-Host ("             class={0}  problem={1}" -f $d.Class, $d.Problem) -ForegroundColor DarkGray
        Write-Host ("             {0}" -f $d.InstanceId) -ForegroundColor DarkGray
        $hw = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data
        foreach ($h in $hw) { Write-Host "             HWID: $h" -ForegroundColor Magenta }
    }
    Write-Host "`n  The magenta HWID lines identify the chipset. VEN_ is the vendor and" -ForegroundColor Cyan
    Write-Host "  DEV_ the model (or VID_/PID_ over USB). Paste them and I will name the" -ForegroundColor Cyan
    Write-Host "  exact driver you need." -ForegroundColor Cyan
}

# ---------------------------------------------------------------- 4. disabled
Head '4. Disabled adapters'
$off = $all | Where-Object Status -eq 'Disabled'
if (-not $off) { Write-Host "  none disabled" -ForegroundColor Green }
else {
    foreach ($d in $off) { Write-Host "  disabled: $($d.InterfaceDescription)" -ForegroundColor Yellow }
    if ($Fix) {
        foreach ($d in $off) {
            try { Enable-NetAdapter -Name $d.Name -Confirm:$false -ErrorAction Stop
                  Write-Host "  -> enabled $($d.Name)" -ForegroundColor Green }
            catch { Write-Host "  -> could not enable $($d.Name): $($_.Exception.Message)" -ForegroundColor Red }
        }
    } else { Write-Host "  Re-run with -Fix to enable them." -ForegroundColor Cyan }
}

# ---------------------------------------------------------------- 5. radio
Head '5. Radio state and WLAN driver capabilities'
$drv = (& netsh wlan show drivers 2>&1) -join "`n"
if ($drv -match 'not running') {
    Write-Host "  netsh: WlanSvc is not running (see section 2)" -ForegroundColor Yellow
} elseif ($drv -match 'no wireless interface|There is no wireless') {
    Write-Host "  netsh: no wireless interface - consistent with a missing driver" -ForegroundColor Yellow
} else {
    ($drv -split "`n" | Select-String 'Interface name|Driver|Vendor|Radio types supported' ) |
        ForEach-Object { Write-Host "  $($_.ToString().Trim())" }
}

$ifs = (& netsh wlan show interfaces 2>&1) -join "`n"
if ($ifs -match 'State\s*:\s*(\w+)') { Write-Host "  interface state: $($Matches[1])" }

# ---------------------------------------------------------------- 6. rescan
if ($Fix) {
    Head '6. Re-scan for hardware changes'
    # Makes Windows re-enumerate and re-attempt driver binding. Harmless.
    & pnputil.exe /scan-devices | Out-Null
    Write-Host "  pnputil /scan-devices done"
}

# ---------------------------------------------------------------- next steps
Head 'What to do next'
if (-not $wifi) {
    Write-Host @"
  No Wi-Fi adapter is bound, so the driver is the thing to fix. In order:

  1. Windows Update carries a lot of Wi-Fi drivers, but the useful ones are
     hidden under OPTIONAL updates, not the main list:
        Settings > Windows Update > Advanced options > Optional updates
                 > Driver updates
     Tick anything network-related. This alone fixes most cases.

  2. Still nothing: identify the chipset from the magenta HWID above and get
     the vendor driver.
        Intel     -> Intel Driver & Support Assistant
        Realtek   -> the card or motherboard vendor's download page
        Broadcom  -> hardest case. Win11 has no in-box support for several
                     Broadcom parts; you may need a Win10 driver installed in
                     compatibility mode, or a different card.

  3. If this is a PCIe card, power down and check the ANTENNA PIGTAILS are
     seated on the card's U.FL connectors. A card with no antenna enumerates
     perfectly and sees no networks - it looks like a software fault.

  4. If it is a USB dongle, try a different port, ideally USB 2.0 directly on
     the back panel. Front-panel headers and hubs cause a lot of phantom
     failures.
"@ -ForegroundColor Cyan
} else {
    Write-Host @"
  A Wi-Fi adapter IS present. To connect:

     netsh wlan show networks                 # is your SSID visible?
     # then join through the taskbar, or:
     netsh wlan connect name="<ProfileName>"

  If no networks are listed but the adapter is Up, suspect the antenna, not
  the software.
"@ -ForegroundColor Cyan
}

Write-Host @"
  IMPORTANT for this two-machine setup:
  01-desktop-provision.ps1 puts the static 192.168.1.50 on the FASTEST physical
  adapter that is Up. Bring Wi-Fi up while Ethernet is also connected and you
  end up with two addresses and possibly two default gateways, which breaks SMB
  and Mouse Without Borders in confusing ways. Pick one primary link, or re-run
  01 after deciding, and confirm with 08-verify.ps1.

"@ -ForegroundColor Yellow
