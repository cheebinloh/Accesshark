# sync_all.ps1
# Syncs config/ and html/ to BOTH Android and iOS project folders in one command.
# Run from the project root: .\sync_all.ps1

& "$PSScriptRoot\sync_android.ps1"
Write-Host ""
& "$PSScriptRoot\sync_ios.ps1"
Write-Host ""
Write-Host "All platforms synced." -ForegroundColor Green
