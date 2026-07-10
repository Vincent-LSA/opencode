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

# Older Windows PowerShell defaults to TLS 1.0/1.1, which GitHub rejects. Force TLS 1.2.
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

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
  # Download straight from the version-agnostic "latest" asset URL — this needs no API
  # call, so it works even when api.github.com is rate-limited or blocked.
  $url = "https://github.com/$Repo/releases/latest/download/$filename"
  # Best-effort version label from the releases/latest redirect (also API-free).
  # Never fatal: if it can't be read we still download from the URL above.
  $Version = "latest"
  try {
    $req = [System.Net.WebRequest]::Create("https://github.com/$Repo/releases/latest")
    $req.Method = "HEAD"; $req.AllowAutoRedirect = $false; $req.UserAgent = "opencode-installer"
    $resp = $req.GetResponse(); $loc = $resp.Headers["Location"]; $resp.Close()
    if ($loc -match '/tag/v?(.+)$') { $Version = $matches[1] }
  } catch {}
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
  try {
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
  } catch {
    throw "Download failed: $url`nThere may be no release asset for $target, or $Repo has no releases. Build from source instead (see INSTALL.md)."
  }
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
