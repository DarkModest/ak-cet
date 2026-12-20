# Pre-seeds the two artifacts that the Windows native build otherwise downloads
# through CMake / Dart build hooks, which stall on this host.
#
#   media_kit_libs_windows_audio -> build\windows\x64\mpv-dev-x86_64-*.7z
#   package:sqlite3              -> .dart_tool\hooks_runner\shared\sqlite3\build\download-<sha8>\sqlite3.dll
#
# Both downloads are verified by hash before they are accepted, so a partial or
# corrupted transfer fails loudly instead of poisoning the build.
#
# Usage (from the repository root):
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet/scripts/seed_native_windows_assets.ps1
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet/scripts/seed_native_windows_assets.ps1 -AppDir apps/ak_cet

[CmdletBinding()]
param(
  [string] $AppDir = 'apps/ak_cet',
  # Mirrors are tried in order; the first one returning the expected hash wins.
  [string[]] $GithubMirrors = @('https://ghfast.top/', 'https://gh-proxy.com/', '')
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$AppDir = (Resolve-Path $AppDir).Path
$CacheDir = Join-Path $env:TEMP 'ak-cet-native-seed'
New-Item -ItemType Directory -Force -Path $CacheDir | Out-Null

function Get-VerifiedFile {
  param(
    [Parameter(Mandatory)] [string] $Url,
    [Parameter(Mandatory)] [string] $Destination,
    [Parameter(Mandatory)] [string] $Algorithm,
    [Parameter(Mandatory)] [string] $ExpectedHash
  )

  if (Test-Path $Destination) {
    $actual = (Get-FileHash -Path $Destination -Algorithm $Algorithm).Hash.ToLowerInvariant()
    if ($actual -eq $ExpectedHash) {
      Write-Host "reuse  $Destination"
      return
    }
    Remove-Item $Destination -Force
  }

  $name = Split-Path -Leaf $Destination
  $staged = Join-Path $CacheDir $name
  Remove-Item $staged -Force -ErrorAction SilentlyContinue

  foreach ($mirror in $GithubMirrors) {
    $candidate = $mirror + $Url
    Write-Host "fetch  $candidate"
    & curl.exe --ssl-no-revoke -L --retry 3 --retry-delay 2 --retry-all-errors -m 600 -o $staged $candidate
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $staged)) { continue }

    $actual = (Get-FileHash -Path $staged -Algorithm $Algorithm).Hash.ToLowerInvariant()
    if ($actual -ne $ExpectedHash) {
      Write-Host "  $Algorithm mismatch ($actual), trying next mirror"
      Remove-Item $staged -Force -ErrorAction SilentlyContinue
      continue
    }

    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
    Move-Item -Path $staged -Destination $Destination -Force
    Write-Host "seed   $Destination"
    return
  }

  throw "Could not download $Url with a matching $Algorithm from any mirror."
}

# 1. libmpv for media_kit_libs_windows_audio. The package CMakeLists downloads
#    this into the CMake binary dir and MD5-checks it before extracting.
Get-VerifiedFile `
  -Url 'https://github.com/media-kit/libmpv-win32-audio-build/releases/download/2023-09-24/mpv-dev-x86_64-20230924-git-652a1dd.7z' `
  -Destination (Join-Path $AppDir 'build\windows\x64\mpv-dev-x86_64-20230924-git-652a1dd.7z') `
  -Algorithm MD5 `
  -ExpectedHash 'cd738e16e2a19626d7cfa48801524f8c'

# 2. Prebuilt SQLite for package:sqlite3's build hook. The hook reuses this file
#    only when its SHA-256 matches the hash published with sqlite3 3.9.2.
$sqliteHash = '3f59880b6e502836e2aee92bacd2618857a51b35a25c9ba4951ed88adf7b424c'
Get-VerifiedFile `
  -Url 'https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.2/sqlite3.x64.windows.dll' `
  -Destination (Join-Path $AppDir ".dart_tool\hooks_runner\shared\sqlite3\build\download-$($sqliteHash.Substring(0, 8))\sqlite3.dll") `
  -Algorithm SHA256 `
  -ExpectedHash $sqliteHash

Write-Host 'Native Windows build inputs are seeded; `flutter run -d windows` can build offline for these two artifacts.'
