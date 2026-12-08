$a = (Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1).Name
Set-NetIPInterface -InterfaceAlias $a -Dhcp Disabled
Get-NetIPAddress -InterfaceAlias $a -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
Get-NetRoute -InterfaceAlias $a -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
New-NetIPAddress -InterfaceAlias $a -IPAddress 10.10.2.10 -PrefixLength 24 -DefaultGateway 10.10.2.1
Set-NetConnectionProfile -InterfaceAlias $a -NetworkCategory Private -ErrorAction SilentlyContinue
New-NetFirewallRule -DisplayName "NS-ICMP" -Protocol ICMPv4 -IcmpType 8 -Direction Inbound -Action Allow -Profile Any
New-NetFirewallRule -DisplayName "NS-Lab-TCP" -Protocol TCP -LocalPort 135,445 -Direction Inbound -Action Allow -Profile Any
$f = "C:\Program Files (x86)\ossec-agent\ossec.conf"
(Get-Content $f) -replace '192\.168\.122\.42','10.10.3.10' | Set-Content $f
Select-String -Path $f -Pattern "<address>"
Restart-Service WazuhSvc
