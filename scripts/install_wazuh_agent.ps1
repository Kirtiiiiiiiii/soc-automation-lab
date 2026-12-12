# Install and enroll the Wazuh agent on Windows, then add the Sysmon event channel.
# Usage (elevated PowerShell): .\install_wazuh_agent.ps1 -WazuhManager 203.0.113.10 -AgentName mydfir
#Requires -RunAsAdministrator
param(
  [Parameter(Mandatory = $true)][string]$WazuhManager,
  [string]$AgentName = 'mydfir',
  [string]$Version = '4.14.1-1'   # must match your manager version (see dashboard > About)
)
$ErrorActionPreference = 'Stop'

$msi = Join-Path $env:TEMP "wazuh-agent-$Version.msi"
Invoke-WebRequest "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version.msi" -OutFile $msi
Start-Process msiexec.exe -Wait -ArgumentList "/i `"$msi`" /q WAZUH_MANAGER=`"$WazuhManager`" WAZUH_AGENT_NAME=`"$AgentName`""

# Add Sysmon channel to ossec.conf (Part 4)
$conf = 'C:\Program Files (x86)\ossec-agent\ossec.conf'
Copy-Item $conf "$conf.bak" -Force
$xml = Get-Content $conf -Raw
if ($xml -notmatch 'Microsoft-Windows-Sysmon/Operational') {
  $block = @"
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>
</ossec_config>
"@
  # insert before the first closing tag
  $idx = $xml.IndexOf('</ossec_config>')
  $xml = $xml.Substring(0, $idx) + $block + $xml.Substring($idx + '</ossec_config>'.Length)
  Set-Content -Path $conf -Value $xml -Encoding UTF8
}

Restart-Service WazuhSvc
Get-Service WazuhSvc
Write-Host "Agent '$AgentName' should show as Active in the Wazuh dashboard shortly."
