param(
  [switch]$SkipBuild,
  [switch]$AllowMissingCore
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
Push-Location $Root
try {
  $Pubspec = Get-Content -Path (Join-Path $Root 'pubspec.yaml') -Raw
  if ($Pubspec -match '(?m)^version:\s*([^\s+]+)') {
    $Version = $Matches[1]
  } else {
    throw 'Could not parse version from pubspec.yaml'
  }

  if (-not $SkipBuild) {
    Write-Host "==> Building Windows release ($Version)..."
    flutter build windows --release
    if ($LASTEXITCODE -ne 0) {
      throw "flutter build windows --release failed with exit code $LASTEXITCODE"
    }
  }

  $ReleaseDir = Join-Path $Root 'build\windows\x64\runner\Release'
  if (-not (Test-Path (Join-Path $ReleaseDir 'routa.exe'))) {
    throw "Missing build output: $ReleaseDir\routa.exe"
  }

  $CoreExe = Join-Path $Root 'windows\core\routa-core.exe'
  $CoreLicense = Join-Path $Root 'windows\core\CORE-LICENSE.txt'
  if (-not (Test-Path $CoreExe) -and -not $AllowMissingCore) {
    throw "Missing Windows core binary: $CoreExe (run tools/core/build_core.sh or pass -AllowMissingCore)"
  }

  $DistRoot = Join-Path $Root 'dist'
  $StageName = "routa-$Version-windows-x64"
  $StageDir = Join-Path $DistRoot $StageName
  $ZipPath = Join-Path $DistRoot "$StageName.zip"

  if (Test-Path $StageDir) { Remove-Item -Recurse -Force $StageDir }
  if (Test-Path $ZipPath) { Remove-Item -Force $ZipPath }
  New-Item -ItemType Directory -Force -Path $StageDir | Out-Null

  Copy-Item -Path (Join-Path $ReleaseDir '*') -Destination $StageDir -Recurse -Force

  if (Test-Path $CoreExe) {
    $StageCore = Join-Path $StageDir 'core'
    New-Item -ItemType Directory -Force -Path $StageCore | Out-Null
    Copy-Item -Path $CoreExe -Destination (Join-Path $StageCore 'routa-core.exe') -Force
    if (Test-Path $CoreLicense) {
      Copy-Item -Path $CoreLicense -Destination (Join-Path $StageCore 'CORE-LICENSE.txt') -Force
    }
  }

  foreach ($doc in @('LICENSE', 'PRIVACY.md', 'README.md')) {
    $src = Join-Path $Root $doc
    if (Test-Path $src) {
      Copy-Item -Path $src -Destination (Join-Path $StageDir $doc) -Force
    }
  }

  Write-Host "==> Creating archive: $ZipPath"
  Compress-Archive -Path (Join-Path $StageDir '*') -DestinationPath $ZipPath -CompressionLevel Optimal

  $Hash = (Get-FileHash -Path $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
  $SizeMb = [Math]::Round((Get-Item $ZipPath).Length / 1MB, 2)
  Write-Host "Done: $ZipPath ($SizeMb MB)"
  Write-Host "SHA-256: $Hash"
} finally {
  Pop-Location
}
