# opencode installer for Windows (PowerShell).
#
# Usage (PowerShell):
#   irm https://raw.githubusercontent.com/Vincent-LSA/opencode/dev/install.ps1 | iex
#
# Options (env vars):
#   $env:OPENCODE_REPO         GitHub "owner/repo" (default: Vincent-LSA/opencode)
#   $env:OPENCODE_VERSION      Version to install, e.g. 1.0.180 (default: latest release)
#   $env:OPENCODE_INSTALL_DIR  Install location (default: $HOME\.opencode\bin)

$ErrorActionPreference = "Stop"

$Repo       = if ($env:OPENCODE_REPO) { $env:OPENCODE_REPO } else { "Vincent-LSA/opencode" }
$Version    = $env:OPENCODE_VERSION
$InstallDir = if ($env:OPENCODE_INSTALL_DIR) { $env:OPENCODE_INSTALL_DIR } else { Join-Path $HOME ".opencode\bin" }

# --- 1. Detect architecture --------------------------------------------------
$arch = switch ($env:PROCESSOR_ARCHITECTURE) {
  "AMD64" { "x64" }
  "ARM64" { "arm64" }
  default { throw "Unsupported architecture: $($env:PROCESSOR_ARCHITECTURE)" }
}

# Older x64 CPUs without AVX2 need the "baseline" build.
$target = "windows-$arch"
if ($arch -eq "x64") {
  try {
    $sig = '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(int f);'
    $k = Add-Type -MemberDefinition $sig -Name Kernel32 -Namespace Win32 -PassThru
    if (-not $k::IsProcessorFeaturePresent(40)) { $target = "windows-x64-baseline" }  # 40 = AVX2
  } catch { }
}

$filename = "opencode-$target.zip"

# --- 2. Resolve the download URL ---------------------------------------------
if (-not $Version) {
  Write-Host "Resolving latest release of $Repo ..." -ForegroundColor DarkGray
  try {
    $rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" `
      -Headers @{ "User-Agent" = "opencode-installer" }
    $Version = $rel.tag_name -replace '^v', ''
  } catch {
    throw "No releases found for $Repo. Build from source instead (see INSTALL.md)."
  }
  $url = "https://github.com/$Repo/releases/latest/download/$filename"
} else {
  $Version = $Version -replace '^v', ''
  $url = "https://github.com/$Repo/releases/download/v$Version/$filename"
}

# --- 3. Download, extract, install -------------------------------------------
Write-Host "Installing opencode $Version ($target) ..." -ForegroundColor DarkGray
$tmp = Join-Path $env:TEMP ("opencode_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
try {
  $zip = Join-Path $tmp $filename
  Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
  Expand-Archive -Path $zip -DestinationPath $tmp -Force

  $bin = Get-ChildItem -Path $tmp -Recurse -Filter "opencode.exe" | Select-Object -First 1
  if (-not $bin) { throw "Could not find 'opencode.exe' inside the archive" }

  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  Copy-Item -Path $bin.FullName -Destination (Join-Path $InstallDir "opencode.exe") -Force
} finally {
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

# --- 4. Add to PATH (current user) -------------------------------------------
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$InstallDir*") {
  [Environment]::SetEnvironmentVariable("Path", "$InstallDir;$userPath", "User")
  Write-Host "Added opencode to your user PATH." -ForegroundColor DarkGray
}
$env:Path = "$InstallDir;$env:Path"  # make it usable in the current session

Write-Host "opencode $Version installed to $InstallDir\opencode.exe" -ForegroundColor Green
Write-Host "Open a new terminal, then run: opencode" -ForegroundColor DarkGray
