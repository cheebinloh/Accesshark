# make_release.ps1
# Packages the html/ folder into a versioned zip for the auto-update server.
# Usage: .\server\make_release.ps1 -Version "1.0.1" -Build 2

param(
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][int]$Build
)

$htmlDir  = "$PSScriptRoot\..\html"
$outDir   = "$PSScriptRoot\releases"
$zipName  = "html_v$Version.zip"
$zipPath  = "$outDir\$zipName"

if (!(Test-Path $outDir)) { New-Item -ItemType Directory -Force $outDir | Out-Null }

Write-Host "Packaging html/ -> $zipPath" -ForegroundColor Cyan
Compress-Archive -Path "$htmlDir\*" -DestinationPath $zipPath -Force

# Compute SHA-256 checksum
$hash = (Get-FileHash $zipPath -Algorithm SHA256).Hash.ToLower()
Write-Host "SHA-256: $hash" -ForegroundColor Yellow

# Update version.json
$versionFile = "$PSScriptRoot\version.json"
$versionData = Get-Content $versionFile | ConvertFrom-Json
$versionData.html_version      = $Version
$versionData.html_build        = $Build
$versionData.html_zip_url      = "https://your-version-server.com/releases/$zipName"
$versionData.html_zip_checksum = "sha256:$hash"
$versionData.updated_at        = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
$versionData | ConvertTo-Json -Depth 5 | Set-Content $versionFile -Encoding utf8

Write-Host ""
Write-Host "Done! Upload the following to your version server:" -ForegroundColor Green
Write-Host "  $zipPath"
Write-Host "  $versionFile"
