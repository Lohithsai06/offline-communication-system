# Migration + build helper for admin app
# Run this script from PowerShell on your machine.
# It will create a new Flutter app and copy the admin Dart code into it.

$root = Resolve-Path "..\.." | Select-Object -ExpandProperty Path
Write-Host "Repository root: $root"

Set-Location $root

# 1) Create new Flutter app scaffold
$dest = Join-Path $root 'apps\admin_android'
if (Test-Path $dest) {
    Write-Host "Destination $dest already exists. Removing..."
    Remove-Item -Recurse -Force $dest
}

Write-Host "Creating new Flutter app at apps/admin_android..."
flutter create -t app apps/admin_android

if ($LASTEXITCODE -ne 0) {
    Write-Error "flutter create failed. Ensure Flutter is installed and on PATH. Aborting."
    exit 1
}

# 2) Copy lib/
$srcLib = Join-Path $root 'apps\admin\lib'
$dstLib = Join-Path $dest 'lib'
if (Test-Path $srcLib) {
    Write-Host "Copying lib/ from apps/admin to apps/admin_android..."
    Remove-Item -Recurse -Force $dstLib
    Copy-Item -Recurse -Force $srcLib $dstLib
} else {
    Write-Warning "Source lib not found at $srcLib. Please ensure admin app has lib/."
}

# 3) Copy assets if present
$srcAssets = Join-Path $root 'apps\admin\assets'
$dstAssets = Join-Path $dest 'assets'
if (Test-Path $srcAssets) {
    Write-Host "Copying assets/..."
    Remove-Item -Recurse -Force $dstAssets -ErrorAction SilentlyContinue
    Copy-Item -Recurse -Force $srcAssets $dstAssets
}

# 4) Copy web assets if present (optional)
$srcWeb = Join-Path $root 'apps\admin\web'
$dstWeb = Join-Path $dest 'web'
if (Test-Path $srcWeb) {
    Write-Host "Copying web/ assets..."
    Remove-Item -Recurse -Force $dstWeb -ErrorAction SilentlyContinue
    Copy-Item -Recurse -Force $srcWeb $dstWeb
}

# 5) Merge pubspec.yaml dependencies (simple append of dependencies block)
$srcPubspec = Join-Path $root 'apps\admin\pubspec.yaml'
$dstPubspec = Join-Path $dest 'pubspec.yaml'
if (Test-Path $srcPubspec -and Test-Path $dstPubspec) {
    Write-Host "Merging pubspec.yaml dependencies (manual review recommended)"
    $srcContent = Get-Content $srcPubspec -Raw
    $dstContent = Get-Content $dstPubspec -Raw

    # Attempt to extract dependencies block naive approach
    if ($srcContent -match 'dependencies:\s*([\s\S]*?)\n\w') {
        $depBlock = $Matches[1]
        Write-Host "Appending admin dependencies to new pubspec (you should verify versions)."
        # Append dependencies block after the existing dependencies header
        $merged = $dstContent + "\n# --- appended admin dependencies ---\n" + $depBlock
        $merged | Set-Content $dstPubspec
    } else {
        Write-Warning "Could not parse dependencies from apps/admin/pubspec.yaml. Please merge manually."
    }
}

# 6) Fetch packages
Set-Location $dest
Write-Host "Running flutter pub get..."
flutter pub get
if ($LASTEXITCODE -ne 0) {
    Write-Error "flutter pub get failed. Inspect pubspec.yaml in $dest and retry."
    exit 1
}

# 7) Build release APK
Write-Host "Building release APK..."
flutter build apk --release -t lib/main.dart

if ($LASTEXITCODE -ne 0) {
    Write-Error "flutter build apk failed. Check build output above."
    exit 1
}

Write-Host "Build complete. APK should be at:\n$dest\build\app\outputs\flutter-apk\app-release.apk"
