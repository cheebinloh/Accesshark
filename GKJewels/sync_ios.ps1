# sync_ios.ps1
# Copies config/ and html/ into the iOS Resources directory.
# Run from the project root: .\sync_ios.ps1

param(
    [string]$IosProjectDir = "$PSScriptRoot\ios"
)

$source_config = "$PSScriptRoot\config"
$source_html   = "$PSScriptRoot\html"
$dest_config   = "$IosProjectDir\GKJewels\Resources\config"
$dest_html     = "$IosProjectDir\GKJewels\Resources\html"

Write-Host "Syncing config/ -> iOS Resources/config/" -ForegroundColor Cyan
if (!(Test-Path $dest_config)) { New-Item -ItemType Directory -Force $dest_config | Out-Null }
Copy-Item "$source_config\*" -Destination $dest_config -Recurse -Force

Write-Host "Syncing html/   -> iOS Resources/html/" -ForegroundColor Cyan
if (!(Test-Path $dest_html)) { New-Item -ItemType Directory -Force $dest_html | Out-Null }
Copy-Item "$source_html\*" -Destination $dest_html -Recurse -Force

Write-Host "iOS sync complete." -ForegroundColor Green
Write-Host ""
Write-Host "REMINDER: In Xcode, ensure Resources/config and Resources/html" -ForegroundColor Yellow
Write-Host "          are added to the target's 'Copy Bundle Resources' build phase." -ForegroundColor Yellow
