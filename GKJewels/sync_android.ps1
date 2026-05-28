# sync_android.ps1
# Copies config/ and html/ folders into the Android assets directory.
# Run from the project root: .\sync_android.ps1

param(
    [string]$AndroidProjectDir = "$PSScriptRoot\android"
)

$source_config = "$PSScriptRoot\config"
$source_html   = "$PSScriptRoot\html"
$dest_config   = "$AndroidProjectDir\app\src\main\assets\config"
$dest_html     = "$AndroidProjectDir\app\src\main\assets\html"

Write-Host "Syncing config/ -> Android assets/config/" -ForegroundColor Cyan
if (!(Test-Path $dest_config)) { New-Item -ItemType Directory -Force $dest_config | Out-Null }
Copy-Item "$source_config\*" -Destination $dest_config -Recurse -Force

Write-Host "Syncing html/   -> Android assets/html/" -ForegroundColor Cyan
if (!(Test-Path $dest_html)) { New-Item -ItemType Directory -Force $dest_html | Out-Null }
Copy-Item "$source_html\*" -Destination $dest_html -Recurse -Force

Write-Host "Android sync complete." -ForegroundColor Green
