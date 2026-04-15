#Requires -Version 5.1

# Main installation script for Mento-EGEAi in PowerShell
# This script orchestrates the full setup using PowerShell scripts

Write-Host "Installing Mento-EGEAi via PowerShell..."

# Change to mentor-mvp directory and run deploy-full.ps1
Set-Location mentor-mvp
& .\deploy-full.ps1