param(
    [Parameter(Mandatory = $true)]
    [string]$TargetDrive,
    [string]$PackageRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$KernelVersion = '6.18.21-gbos-whl'
)

$ErrorActionPreference = 'Stop'

$drive = $TargetDrive.TrimEnd('\', '/')
if ($drive.Length -eq 1) { $drive = "${drive}:" }
$gbosDir = Join-Path $drive 'gbos'

if (-not (Test-Path $gbosDir)) {
    throw "Could not find '$gbosDir'. Pass the drive letter of your mounted GBOS or GBOSSYS partition (e.g. -TargetDrive D:)."
}

Write-Host "==> Installing AIC8800D80 payload into $gbosDir (kernel: $KernelVersion)"

# 1. Copy compiled kernel modules
$modSrc = Join-Path $PackageRoot "modules\lib\modules\$KernelVersion"
$modDst = Join-Path $gbosDir "modules\lib\modules\$KernelVersion"
if (Test-Path $modSrc) {
    New-Item -ItemType Directory -Force -Path $modDst | Out-Null
    Copy-Item -Path "$modSrc\*" -Destination $modDst -Recurse -Force
    Write-Host "  [ok] copied kernel modules into $modDst"
} else {
    Write-Host "  [skip] no prebuilt modules found at $modSrc (download the Release zip to include .ko files)"
}

# 2. Copy aic_eject helper
$ejectSrc = Join-Path $PackageRoot 'aic_eject'
if (Test-Path $ejectSrc) {
    Copy-Item -LiteralPath $ejectSrc -Destination (Join-Path $gbosDir 'aic_eject') -Force
    Write-Host "  [ok] copied aic_eject"
}

# 3. Copy firmware into BOTH subfolders (for aic8800_fdrv) AND top-level firmware/ (for aic_load_fw)
$fwSrc = if (Test-Path (Join-Path $PackageRoot 'firmware')) {
    Join-Path $PackageRoot 'firmware'
} elseif (Test-Path (Join-Path $PackageRoot 'fw')) {
    Join-Path $PackageRoot 'fw'
} else {
    $null
}

if ($fwSrc) {
    $fwDst = Join-Path $gbosDir 'firmware'
    New-Item -ItemType Directory -Force -Path $fwDst | Out-Null
    Copy-Item -Path "$fwSrc\*" -Destination $fwDst -Recurse -Force
    foreach ($sub in @('aic8800', 'aic8800D80')) {
        $subPath = Join-Path $fwDst $sub
        if (Test-Path $subPath) {
            Get-ChildItem -Path $subPath -File | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $fwDst $_.Name) -Force
            }
        }
    }
    Write-Host "  [ok] copied firmware (subfolders + top-level flattened copies for aic_load_fw)"
}

Write-Host ""
Write-Host "==> Almost done!"
Write-Host "  1. Apply gbos\hwdetect.aic8800.patch to $gbosDir\hwdetect.sh (keep Unix LF line endings!)."
Write-Host "     If you're on the matching gbOS86 build, you can copy gbos\hwdetect.sh directly."
Write-Host "  2. On Linux/NixOS/WSL2, run depmod if you added new .ko files:"
Write-Host "       depmod -b <mount>/gbos/modules $KernelVersion"
Write-Host "  3. Reboot into gbOS86 with your dongle plugged in."
