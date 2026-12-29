# TinkerForge 3D - Zero-Manual Portable Toolchain Bootstrap (Windows PowerShell 5.1)
param(
    [string]$WorkRoot = "C:\Projects",
    [string]$ProjectDir = "C:\Projects\TinkerForge3D",
    [switch]$SkipAndroidSdk,
    [switch]$SkipTemplates
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Toolchain   = Join-Path $WorkRoot "GameToolchain"
$TempDir     = Join-Path $Toolchain "temp"
$GradleHome  = Join-Path $Toolchain "gradle_home"
$GodotDir    = Join-Path $Toolchain "godot"
$TemplatesDir = Join-Path $GodotDir "editor_data\export_templates\4.8.stable"
$JdkDir      = Join-Path $Toolchain "jdk17"
$SdkDir      = Join-Path $Toolchain "android_sdk"
$CurlExe     = "C:\Windows\System32\curl.exe"
$PythonExe   = "C:\Python315\python.exe"
if (-not (Test-Path $PythonExe)) {
    $pyCmd = Get-Command python -ErrorAction SilentlyContinue
    if ($pyCmd) { $PythonExe = $pyCmd.Source }
}

foreach ($d in @($Toolchain, $TempDir, $GradleHome, $GodotDir, $TemplatesDir, $JdkDir, $SdkDir)) {
    New-Item -ItemType Directory -Force -Path $d | Out-Null
}

function Invoke-FastDownload([string]$Url, [string]$OutFile) {
    Write-Host "[DL] $Url -> $OutFile"
    & $CurlExe -L --fail --retry 3 --retry-delay 3 -sS -o $OutFile $Url
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $OutFile)) {
        throw "Download failed ($LASTEXITCODE): $Url"
    }
    $sz = [math]::Round((Get-Item $OutFile).Length / 1MB, 2)
    Write-Host "[OK] Downloaded $sz MB"
}

function Invoke-ZipExtract([string]$ZipPath, [string]$DestDir, [string]$SubPrefix = "") {
    Write-Host "[UNZIP] $ZipPath -> $DestDir"
    $helper = Join-Path $ProjectDir "scripts\unzip_helper.py"
    if ($SubPrefix) {
        & $PythonExe $helper $ZipPath $DestDir $SubPrefix
    } else {
        & $PythonExe $helper $ZipPath $DestDir
    }
    if ($LASTEXITCODE -ne 0) {
        throw "Unzip failed ($LASTEXITCODE): $ZipPath"
    }
}

function Test-Checksum([string]$FilePath, [string]$Algo, [string]$ExpectedHex) {
    $actual = (Get-FileHash -Path $FilePath -Algorithm $Algo).Hash.ToLowerInvariant()
    $exp = $ExpectedHex.Trim().ToLowerInvariant()
    if ($actual -ne $exp) {
        throw "Checksum mismatch ($Algo) for $FilePath! Expected $exp, got $actual"
    }
    Write-Host "[VERIFIED] $Algo matches for $(Split-Path $FilePath -Leaf)"
}

# 1. Fetch Godot 4.8 SHA512-SUMS.txt
$SumsFile = Join-Path $TempDir "SHA512-SUMS.txt"
Invoke-FastDownload "https://github.com/godotengine/godot/releases/download/4.8-stable/SHA512-SUMS.txt" $SumsFile
$SumsContent = Get-Content $SumsFile

function Get-ExpectedSha512([string]$FileName) {
    foreach ($line in $SumsContent) {
        if ($line -match ("^([0-9a-fA-F]{128})\s+\*?" + [regex]::Escape($FileName) + "$")) {
            return $Matches[1]
        }
    }
    return ""
}

# 2. Godot 4.8-stable Engine
$GodotConsole = Get-ChildItem -Path $GodotDir -Filter "*_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $GodotConsole) {
    $GodotZip = Join-Path $TempDir "Godot_v4.8-stable_win64.exe.zip"
    Invoke-FastDownload "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip" $GodotZip
    $exp = Get-ExpectedSha512 "Godot_v4.8-stable_win64.exe.zip"
    if ($exp) { Test-Checksum $GodotZip "SHA512" $exp }
    Invoke-ZipExtract $GodotZip $GodotDir
    Remove-Item $GodotZip -Force -ErrorAction SilentlyContinue
} else {
    Write-Host "[SKIP] Godot already installed: $($GodotConsole.FullName)"
}
# Ensure portable self-contained mode (_sc_)
$ScFile = Join-Path $GodotDir "_sc_"
if (-not (Test-Path $ScFile)) {
    New-Item -ItemType File -Path $ScFile -Force | Out-Null
    Write-Host "[OK] Created _sc_ for self-contained mode"
}
$GodotConsole = Get-ChildItem -Path $GodotDir -Filter "*_console.exe" | Select-Object -First 1
Write-Host "[GODOT] Console: $($GodotConsole.FullName)"

# 3. Godot 4.8 Export Templates
if (-not $SkipTemplates) {
    $AndroidDebugTpl = Join-Path $TemplatesDir "android_debug.apk"
    $AndroidSrcTpl   = Join-Path $TemplatesDir "android_source.zip"
    if (-not (Test-Path $AndroidDebugTpl) -or -not (Test-Path $AndroidSrcTpl)) {
        $TpzPath = Join-Path $TempDir "Godot_v4.8-stable_export_templates.tpz"
        Invoke-FastDownload "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz" $TpzPath
        $exp = Get-ExpectedSha512 "Godot_v4.8-stable_export_templates.tpz"
        if ($exp) { Test-Checksum $TpzPath "SHA512" $exp }
        Invoke-ZipExtract $TpzPath $TemplatesDir "templates/"
        Remove-Item $TpzPath -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Export templates installed in $TemplatesDir"
    } else {
        Write-Host "[SKIP] Export templates already installed"
    }
}

# 4. Portable Temurin JDK 17
$JavaExe = Join-Path $JdkDir "bin\java.exe"
if (-not (Test-Path $JavaExe)) {
    $JdkZip = Join-Path $TempDir "jdk17.zip"
    $JdkUrl = "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_x64_windows_hotspot_17.0.21.1_2.zip"
    $JdkSha = "eafba0944f777abdc74d5aad16049c9b5a1275b6ce99e2939ba9f7f3e6f08c87"
    Invoke-FastDownload $JdkUrl $JdkZip
    Test-Checksum $JdkZip "SHA256" $JdkSha
    $JdkTmpExtract = Join-Path $TempDir "jdk_extract"
    Invoke-ZipExtract $JdkZip $JdkTmpExtract
    $InnerJdk = Get-ChildItem -Path $JdkTmpExtract -Directory | Select-Object -First 1
    if ($InnerJdk) {
        Get-ChildItem -Path $InnerJdk.FullName -Force | Move-Item -Destination $JdkDir -Force
    }
    Remove-Item $JdkTmpExtract -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $JdkZip -Force -ErrorAction SilentlyContinue
    Write-Host "[OK] JDK 17 installed in $JdkDir"
} else {
    Write-Host "[SKIP] JDK 17 already installed: $JavaExe"
}

# 5. Android SDK Command-Line Tools + API 36 + NDK r28+
if (-not $SkipAndroidSdk) {
    $SdkManager = Join-Path $SdkDir "cmdline-tools\latest\bin\sdkmanager.bat"
    if (-not (Test-Path $SdkManager)) {
        $CmdZip = Join-Path $TempDir "cmdlinetools.zip"
        Invoke-FastDownload "https://dl.google.com/android/repository/commandlinetools-win-17093898_latest.zip" $CmdZip
        $CmdExtract = Join-Path $TempDir "cmd_extract"
        Invoke-ZipExtract $CmdZip $CmdExtract
        $LatestDir = Join-Path $SdkDir "cmdline-tools\latest"
        New-Item -ItemType Directory -Force -Path $LatestDir | Out-Null
        $InnerCmd = Join-Path $CmdExtract "cmdline-tools"
        if (Test-Path $InnerCmd) {
            Get-ChildItem -Path $InnerCmd -Force | Move-Item -Destination $LatestDir -Force
        }
        Remove-Item $CmdExtract -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item $CmdZip -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Android cmdline-tools installed"
    } else {
        Write-Host "[SKIP] Android cmdline-tools already installed"
    }

    $env:JAVA_HOME = $JdkDir
    $env:ANDROID_HOME = $SdkDir
    $env:ANDROID_SDK_ROOT = $SdkDir
    $env:PATH = "$JdkDir\bin;$SdkDir\cmdline-tools\latest\bin;$SdkDir\platform-tools;$env:PATH"

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"

    Write-Host "[SDK] Accepting Android licenses..."
    $yesLines = ("y`n" * 40)
    $yesLines | & $SdkManager "--sdk_root=$SdkDir" --licenses 2>&1 | Out-Host

    Write-Host "[SDK] Checking available NDK r28+ packages..."
    $listOut = (& $SdkManager "--sdk_root=$SdkDir" --list 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $ndkPkg = "ndk;28.2.13676358"
    if ($listOut -notmatch [regex]::Escape($ndkPkg)) {
        $ndkMatches = [regex]::Matches($listOut, 'ndk;28\.[0-9]+\.[0-9]+') | ForEach-Object { $_.Value } | Sort-Object -Unique -Descending
        if ($ndkMatches.Count -gt 0) {
            $ndkPkg = $ndkMatches[0]
        } else {
            $ndkMatches29 = [regex]::Matches($listOut, 'ndk;29\.[0-9]+\.[0-9]+') | ForEach-Object { $_.Value } | Sort-Object -Unique -Descending
            if ($ndkMatches29.Count -gt 0) { $ndkPkg = $ndkMatches29[0] }
        }
    }
    Write-Host "[SDK] Selected NDK package: $ndkPkg"

    $btPkg = "build-tools;36.0.0"
    if ($listOut -notmatch [regex]::Escape($btPkg)) {
        $btMatches = [regex]::Matches($listOut, 'build-tools;36\.[0-9]+\.[0-9]+') | ForEach-Object { $_.Value } | Sort-Object -Unique -Descending
        if ($btMatches.Count -gt 0) { $btPkg = $btMatches[0] }
    }
    Write-Host "[SDK] Selected build-tools package: $btPkg"

    & $SdkManager "--sdk_root=$SdkDir" "platform-tools" "platforms;android-36" $btPkg $ndkPkg 2>&1 | Out-Host
    $sdkExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    if ($sdkExit -ne 0) {
        Write-Warning "sdkmanager returned exit code $sdkExit"
    } else {
        Write-Host "[OK] Android SDK packages installed"
    }
}

# 6. Download Godot Android Monetization Plugins (inspect & stage)
$PluginsStaging = Join-Path $Toolchain "plugins_staging"
New-Item -ItemType Directory -Force -Path $PluginsStaging | Out-Null

try {
    $BillZip = Join-Path $TempDir "godot-google-play-billing-3.3.0.zip"
    Invoke-FastDownload "https://github.com/godot-sdk-integrations/godot-google-play-billing/releases/download/3.3.0/godot-google-play-billing.zip" $BillZip
    $BillOut = Join-Path $PluginsStaging "billing"
    if (Test-Path $BillOut) { Remove-Item $BillOut -Recurse -Force }
    Invoke-ZipExtract $BillZip $BillOut
    Remove-Item $BillZip -Force -ErrorAction SilentlyContinue
    Write-Host "[OK] Staged Google Play Billing 3.3.0 (Billing Library 9.1.0)"
} catch {
    Write-Warning "[PLUGIN-WARN] Billing download failed: $($_.Exception.Message)"
}

try {
    $AdMobZip = Join-Path $TempDir "poing-godot-admob-v5.1.0.zip"
    $AdMobTplZip = Join-Path $TempDir "admob-android-template-v4.8.0.zip"
    Invoke-FastDownload "https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/poing-godot-admob-v5.1.0.zip" $AdMobZip
    Invoke-FastDownload "https://github.com/poingstudios/godot-admob-plugin/releases/download/v5.1.0/android-template-v4.8.0.zip" $AdMobTplZip
    $AdMobOut = Join-Path $PluginsStaging "admob"
    $AdMobTplOut = Join-Path $PluginsStaging "admob_android_template_4.8"
    if (Test-Path $AdMobOut) { Remove-Item $AdMobOut -Recurse -Force }
    if (Test-Path $AdMobTplOut) { Remove-Item $AdMobTplOut -Recurse -Force }
    Invoke-ZipExtract $AdMobZip $AdMobOut
    Invoke-ZipExtract $AdMobTplZip $AdMobTplOut
    Remove-Item $AdMobZip, $AdMobTplZip -Force -ErrorAction SilentlyContinue
    Write-Host "[OK] Staged Poing AdMob v5.1.0 + android-template-v4.8.0"
} catch {
    Write-Warning "[PLUGIN-WARN] AdMob download failed: $($_.Exception.Message)"
}

# 7. Generate local non-committed debug keystore
$KeystorePath = Join-Path $Toolchain "debug.keystore"
if (-not (Test-Path $KeystorePath)) {
    $KeytoolExe = Join-Path $JdkDir "bin\keytool.exe"
    & $KeytoolExe -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore $KeystorePath -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -keysize 2048
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Generated local debug.keystore at $KeystorePath"
    }
}

# 8. Configure Godot 4.8 portable editor_settings-4.8.tres with exact forward-slash paths
$EditorDataDir = Join-Path $GodotDir "editor_data"
New-Item -ItemType Directory -Force -Path $EditorDataDir | Out-Null
$SettingsFile = Join-Path $EditorDataDir "editor_settings-4.8.tres"
$JdkSlash = $JdkDir.Replace('\', '/')
$SdkSlash = $SdkDir.Replace('\', '/')
$KeystoreSlash = $KeystorePath.Replace('\', '/')

if (Test-Path $SettingsFile) {
    $content = Get-Content $SettingsFile -Raw
    $updates = @{
        'export/android/java_sdk_path'    = $JdkSlash
        'export/android/android_sdk_path' = $SdkSlash
        'export/android/debug_keystore'   = $KeystoreSlash
        'export/android/debug_keystore_user' = 'androiddebugkey'
        'export/android/debug_keystore_pass' = 'android'
    }
    foreach ($k in $updates.Keys) {
        $escapedKey = [regex]::Escape($k)
        $line = "$k = `"$($updates[$k])`""
        if ($content -match "(?m)^$escapedKey\s*=.*$") {
            $content = [regex]::Replace($content, "(?m)^$escapedKey\s*=.*$", $line)
        } else {
            $content += "`n$line"
        }
    }
    Set-Content -Path $SettingsFile -Value $content -Encoding UTF8
} else {
    $tres = @"
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JdkSlash"
export/android/android_sdk_path = "$SdkSlash"
export/android/debug_keystore = "$KeystoreSlash"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
"@
    Set-Content -Path $SettingsFile -Value $tres -Encoding UTF8
}
Write-Host "[OK] Configured $SettingsFile"

# Clean leftover temp files
Remove-Item $SumsFile -Force -ErrorAction SilentlyContinue
Write-Host "=== BOOTSTRAP COMPLETE ==="
$sizeInfo = Get-ChildItem -Path $Toolchain -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum
Write-Host ("Toolchain Total Size GB: " + [math]::Round(($sizeInfo.Sum / 1GB), 2))
Write-Host "Staged plugins:"
Get-ChildItem -Path $PluginsStaging -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 40 -ExpandProperty FullName
