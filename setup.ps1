# UPM Smart Bus - one-time project setup (Windows PowerShell)
#
# Run from THIS folder:
#     powershell -ExecutionPolicy Bypass -File .\setup.ps1
#
# What it does:
#   1. Points Flutter at a supported Java (17/21) if Android Studio is installed
#   2. Generates the android/ and ios/ folders for YOUR Flutter version
#      (existing files in lib/, test/, pubspec.yaml are never overwritten)
#   3. Adds location / background / email permissions to Android and iOS
#   4. Sets Android minSdk to 23 (required by Firebase)
#   5. Downloads packages and pins their versions in pubspec.yaml
#   6. Runs flutter analyze and flutter test

$ErrorActionPreference = 'Stop'
Set-Location -Path $PSScriptRoot

function Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Ok($msg)   { Write-Host "    $msg" -ForegroundColor Green }
function Warn($msg) { Write-Host "    $msg" -ForegroundColor Yellow }

function Read-Text($path)  { [IO.File]::ReadAllText((Resolve-Path $path)) }
function Write-Text($path, $text) {
    [IO.File]::WriteAllText((Join-Path $PWD $path), $text, (New-Object Text.UTF8Encoding($false)))
}

# --------------------------------------------------------------------------
Step 'Checking Flutter'
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'flutter is not on PATH. Install Flutter and reopen the terminal.'
}
flutter --version

# --------------------------------------------------------------------------
Step 'Checking Java for Android builds'
$jbrCandidates = @(
    "$env:ProgramFiles\Android\Android Studio\jbr",
    "$env:LOCALAPPDATA\Programs\Android Studio\jbr",
    "$env:ProgramFiles\Android\Android Studio\jre"
)
$jbr = $jbrCandidates | Where-Object { Test-Path "$_\bin\java.exe" } | Select-Object -First 1
if ($jbr) {
    flutter config --jdk-dir "$jbr" | Out-Null
    Ok "Using Android Studio's Java: $jbr"
} else {
    Warn 'Android Studio Java not found. Make sure Java 17 or 21 is used for Gradle'
    Warn '(Java 25/26 causes "Unsupported class file major version").'
}

# --------------------------------------------------------------------------
Step 'Generating android/ and ios/ platform folders'
flutter create --org com.example --project-name bus_tracker --platforms android,ios . | Out-Null
# flutter create adds a sample test that does not match this app.
if (Test-Path 'test\widget_test.dart') { Remove-Item 'test\widget_test.dart' }
Ok 'Platform folders ready (package com.example.bus_tracker / bundle com.example.busTracker)'

# --------------------------------------------------------------------------
Step 'Patching AndroidManifest.xml'
$manifestPath = 'android\app\src\main\AndroidManifest.xml'
$m = Read-Text $manifestPath
if ($m -notmatch 'ACCESS_FINE_LOCATION') {
    $perms = @'

    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
'@
    # Insert right after the opening <manifest ...> tag.
    $m = [regex]::Replace($m, '(<manifest[^>]*>)', "`$1$perms", 1)
}
if ($m -notmatch 'android:allowBackup') {
    $m = [regex]::Replace($m, '<application', '<application android:allowBackup="false"', 1)
}
if ($m -notmatch 'android:scheme="mailto"') {
    $mailto = @'
        <intent>
            <action android:name="android.intent.action.SENDTO"/>
            <data android:scheme="mailto"/>
        </intent>
'@
    if ($m -match '<queries>') {
        $m = [regex]::Replace($m, '<queries>', "<queries>`r`n$mailto", 1)
    } else {
        $m = $m -replace '</manifest>', "    <queries>`r`n$mailto    </queries>`r`n</manifest>"
    }
}
Write-Text $manifestPath $m
Ok 'Permissions, allowBackup=false and mailto query added'

# --------------------------------------------------------------------------
Step 'Setting Android minSdk to 23 (Firebase requirement)'
$kts = 'android\app\build.gradle.kts'
$groovy = 'android\app\build.gradle'
if (Test-Path $kts) {
    $g = Read-Text $kts
    $g = $g -replace 'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = maxOf(flutter.minSdkVersion, 23)'
    Write-Text $kts $g
    Ok 'build.gradle.kts updated'
} elseif (Test-Path $groovy) {
    $g = Read-Text $groovy
    $g = $g -replace 'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion Math.max(flutter.minSdkVersion, 23)'
    Write-Text $groovy $g
    Ok 'build.gradle updated'
} else {
    Warn 'Could not find android/app/build.gradle(.kts); set minSdk 23 manually.'
}

# --------------------------------------------------------------------------
Step 'Patching iOS Info.plist'
$plistPath = 'ios\Runner\Info.plist'
$p = Read-Text $plistPath
if ($p -notmatch 'NSLocationWhenInUseUsageDescription') {
    $keys = @'
	<key>NSLocationWhenInUseUsageDescription</key>
	<string>Used to find your nearest bus stop, and for drivers to share the bus location during a trip.</string>
	<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
	<string>Drivers: keeps sharing the bus location while a trip is active and the screen is off.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>location</string>
	</array>
	<key>LSApplicationQueriesSchemes</key>
	<array>
		<string>mailto</string>
	</array>
'@
    # Insert before the LAST </dict> (the root dictionary).
    $idx = $p.LastIndexOf('</dict>')
    $p = $p.Substring(0, $idx) + $keys + $p.Substring($idx)
    Write-Text $plistPath $p
}
Ok 'Location + background location + mailto keys added'

# iOS 13 minimum for Firebase.
$podfile = 'ios\Podfile'
if (Test-Path $podfile) {
    $pf = Read-Text $podfile
    $pf = $pf -replace "#\s*platform :ios, '[0-9.]+'", "platform :ios, '15.0'"
    Write-Text $podfile $pf
}

# --------------------------------------------------------------------------
Step 'Downloading packages'
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed (see errors above).' }
flutter pub upgrade --tighten
Ok 'Packages resolved and version constraints written into pubspec.yaml'

# --------------------------------------------------------------------------
Step 'flutter analyze'
flutter analyze
if ($LASTEXITCODE -ne 0) { Warn 'Analyzer reported problems - send them to Claude.' }

Step 'flutter test'
flutter test
if ($LASTEXITCODE -ne 0) { Warn 'Some tests failed - send the output to Claude.' }

Write-Host "`nDone. Next: copy your images into assets\images\ (upm_logo.png, background2.png)," -ForegroundColor Cyan
Write-Host 'then complete the Firebase console steps in README.md and run:  flutter run' -ForegroundColor Cyan
