# Installs/re-syncs GodotGooglePlayBilling (v3.3.0 / Billing 9.1.0) and Poing AdMob v5.1.0
# into res://addons/ from GitHub Releases or local staging cache.
param(
    [string]$WorkRoot = "C:\Projects",
    [string]$ProjectDir = "C:\Projects\TinkerForge3D"
)

$ErrorActionPreference = "Stop"
$Staging = Join-Path $WorkRoot "GameToolchain\plugins_staging"
$AddonsDir = Join-Path $ProjectDir "addons"
New-Item -ItemType Directory -Force -Path $AddonsDir | Out-Null

$BillSrc = Join-Path $Staging "billing"
if (Test-Path $BillSrc) {
    $inner = Get-ChildItem -Path $BillSrc -Recurse -Filter "plugin.cfg" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($inner) {
        $srcDir = $inner.Directory.FullName
        $dstDir = Join-Path $AddonsDir "GodotGooglePlayBilling"
        if (Test-Path $dstDir) { Remove-Item $dstDir -Recurse -Force }
        Copy-Item -Path $srcDir -Destination $dstDir -Recurse -Force
        Write-Host "[OK] Installed GodotGooglePlayBilling -> $dstDir"
    }
} else {
    Write-Warning "Billing staging folder not found. Re-run scripts/bootstrap_toolchain.ps1."
}

$AdMobSrc = Join-Path $Staging "admob\poing-godot-admob\addons\admob"
if (-not (Test-Path $AdMobSrc)) {
    $AdMobSrc = Join-Path $Staging "admob\addons\admob"
}
if (Test-Path $AdMobSrc) {
    $dstAd = Join-Path $AddonsDir "admob"
    if (Test-Path $dstAd) { Remove-Item $dstAd -Recurse -Force }
    Copy-Item -Path $AdMobSrc -Destination $dstAd -Recurse -Force
    Write-Host "[OK] Installed Poing AdMob v5.1.0 addon -> $dstAd"
    $TplAds = Join-Path $Staging "admob_android_template_4.8\ads"
    if (Test-Path $TplAds) {
        $dstTpl = Join-Path $dstAd "android\bin\ads"
        New-Item -ItemType Directory -Force -Path $dstTpl | Out-Null
        Copy-Item -Path (Join-Path $TplAds "*") -Destination $dstTpl -Recurse -Force
        Write-Host "[OK] Installed Poing AdMob Android template v4.8.0 (ads core) -> $dstTpl"
    }
} else {
    Write-Warning "AdMob staging folder not found. Re-run scripts/bootstrap_toolchain.ps1."
}
