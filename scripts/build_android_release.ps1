# Build Android debug APK + debug/release AAB for TinkerForge 3D with low-RAM Gradle settings.
param(
    [string]$WorkRoot = "C:\Projects",
    [switch]$Release,
    [switch]$SkipApk,
    [switch]$SkipAab
)

$ErrorActionPreference = "Stop"
$ProjectDir = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Toolchain  = Join-Path $WorkRoot "GameToolchain"
$GodotDir   = Join-Path $Toolchain "godot"
$JdkDir     = Join-Path $Toolchain "jdk17"
$SdkDir     = Join-Path $Toolchain "android_sdk"
$GradleHome = Join-Path $Toolchain "gradle_home"
$OutDir     = Join-Path $ProjectDir "builds\android"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# Load optional release signing env file (never committed to Git!)
$EnvFile = Join-Path $ProjectDir "release.keystore.env"
if ($Release -and (Test-Path $EnvFile)) {
    Get-Content $EnvFile | ForEach-Object {
        if ($_ -match "^\s*([^#=]+)=(.*)$") {
            Set-Item -Path "env:$($Matches[1].Trim())" -Value $Matches[2].Trim()
        }
    }
}

$env:JAVA_HOME = $JdkDir
$env:ANDROID_HOME = $SdkDir
$env:ANDROID_SDK_ROOT = $SdkDir
$env:GRADLE_USER_HOME = $GradleHome
$env:GRADLE_OPTS = "-Xmx1280m -XX:MaxMetaspaceSize=384m -Dorg.gradle.daemon=false -Dorg.gradle.workers.max=1 -Dorg.gradle.jvmargs=-Xmx1280m"
$env:PATH = "$JdkDir\bin;$SdkDir\platform-tools;$env:PATH"

$GodotConsole = Get-ChildItem -Path $GodotDir -Filter "*_console.exe" | Select-Object -First 1
if (-not $GodotConsole) { throw "Godot console executable not found in $GodotDir" }

Write-Host "[BUILD] Project: $ProjectDir"
Write-Host "[BUILD] Godot:   $($GodotConsole.FullName)"
Write-Host "[BUILD] Output:  $OutDir"

if (-not $SkipApk) {
    $ApkOut = Join-Path $OutDir "TinkerForge3D-debug.apk"
    Write-Host "[EXPORT] Debug APK -> $ApkOut"
    & $GodotConsole.FullName --headless --path $ProjectDir --export-debug "Android APK" $ApkOut
    if ($LASTEXITCODE -ne 0) { Write-Warning "APK export returned $LASTEXITCODE" }
}

if (-not $SkipAab) {
    $Preset = if ($Release) { "Android AAB Release" } else { "Android AAB" }
    $AabName = if ($Release) { "TinkerForge3D-release.aab" } else { "TinkerForge3D-debug.aab" }
    $AabOut = Join-Path $OutDir $AabName
    Write-Host "[EXPORT] $Preset -> $AabOut"
    if ($Release) {
        & $GodotConsole.FullName --headless --path $ProjectDir --export-release $Preset $AabOut
    } else {
        & $GodotConsole.FullName --headless --path $ProjectDir --export-debug $Preset $AabOut
    }
    if ($LASTEXITCODE -ne 0) { Write-Warning "AAB export returned $LASTEXITCODE" }
    elseif (Test-Path $AabOut) {
        & "C:\Python315\python.exe" (Join-Path $ProjectDir "scripts\verify_aab_compliance.py") $AabOut
    }
}
