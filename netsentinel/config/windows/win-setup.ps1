New-Item -ItemType Directory -Force C:\ns | Out-Null
New-NetFirewallRule -DisplayName "NS-ICMP" -Protocol ICMPv4 -IcmpType 8 -Direction Inbound -Action Allow -Profile Any | Out-Null
New-NetFirewallRule -DisplayName "NS-Lab-TCP" -Protocol TCP -LocalPort 135,445 -Direction Inbound -Action Allow -Profile Any | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri http://10.10.1.10:8000/wazuh-agent-4.14.8-1.msi -OutFile C:\ns\wazuh-agent.msi
Invoke-WebRequest -UseBasicParsing -Uri http://10.10.1.10:8000/Sysmon.zip -OutFile C:\ns\Sysmon.zip
Start-Process msiexec.exe -ArgumentList '/i','C:\ns\wazuh-agent.msi','/q','WAZUH_MANAGER=10.10.3.10','WAZUH_AGENT_NAME=SOC-ENDPOINT-01' -Wait
Expand-Archive C:\ns\Sysmon.zip -DestinationPath C:\ns\sysmon -Force
& C:\ns\sysmon\Sysmon64.exe -accepteula -i
$f = "C:\Program Files (x86)\ossec-agent\ossec.conf"
$c = Get-Content $f -Raw
if ($c -notmatch 'Sysmon/Operational') {
  $blk = "  <localfile>`r`n    <location>Microsoft-Windows-Sysmon/Operational</location>`r`n    <log_format>eventchannel</log_format>`r`n  </localfile>`r`n"
  $i = $c.LastIndexOf('</ossec_config>')
  $c = $c.Insert($i, $blk)
  Set-Content -Path $f -Value $c
}
Restart-Service WazuhSvc
Get-Service WazuhSvc, Sysmon64
Get-WinEvent -ListLog "Microsoft-Windows-Sysmon/Operational" | Select-Object LogName, RecordCount
