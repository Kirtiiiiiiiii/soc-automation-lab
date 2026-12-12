# Install Sysmon with Olaf Hartong's sysmon-modular config. Run in an elevated PowerShell on the lab VM.
#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:USERPROFILE 'Downloads\Sysmon'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

Invoke-WebRequest 'https://download.sysinternals.com/files/Sysmon.zip' -OutFile "$dir\Sysmon.zip"
Expand-Archive "$dir\Sysmon.zip" -DestinationPath $dir -Force
Invoke-WebRequest 'https://raw.githubusercontent.com/olafhartong/sysmon-modular/master/sysmonconfig.xml' `
  -OutFile "$dir\sysmonconfig.xml"

Set-Location $dir
.\Sysmon64.exe -accepteula -i sysmonconfig.xml

Get-Service Sysmon64
Write-Host 'Check Event Viewer > Microsoft > Windows > Sysmon > Operational for events.'
