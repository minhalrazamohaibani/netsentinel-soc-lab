# Sysmon installation (Windows endpoint, PowerShell as Administrator)

    New-Item -ItemType Directory -Force C:\Sysmon | Out-Null
    Invoke-WebRequest -Uri https://download.sysinternals.com/files/Sysmon.zip -OutFile C:\Sysmon\Sysmon.zip
    Expand-Archive C:\Sysmon\Sysmon.zip -DestinationPath C:\Sysmon -Force
    cd C:\Sysmon
    .\Sysmon64.exe -accepteula -i

Verify:

    Get-Service Sysmon64
    Get-WinEvent -ListLog "Microsoft-Windows-Sysmon/Operational"

Then add `config/ossec-agent-sysmon-snippet.xml` inside the single `<ossec_config>` block of
`C:\Program Files (x86)\ossec-agent\ossec.conf` (once only) and run `Restart-Service WazuhSvc`.
Sysmon is used with its default configuration (process creation events).
