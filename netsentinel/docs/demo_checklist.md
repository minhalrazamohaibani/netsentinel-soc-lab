# Live demo checklist (about 8 minutes)

## Before the demo (not shown)

1. `cd ~/netsentinel/scripts && sudo ./topo-up.sh` (always BEFORE starting the VMs).
2. `sudo virsh start wazuh-server`, wait about 45 s, `ping -c 2 10.10.3.10`.
3. `sudo virsh start win11_soc`, log in, open PowerShell as Administrator.
4. Ubuntu: `ssh anonymous@10.10.3.10`, then `iperf3 -s -D` and `sudo /var/ossec/bin/agent_control -l` (SOC-ENDPOINT-01 must be Active).
5. Open the Wazuh dashboard at https://10.10.3.10 and Wireshark with the three key captures.

## Sequence

| # | Show | Command / action | What to say |
|---|---|---|---|
| 1 | Topology, two routers and three subnets | Open diagram/architecture.png; `sudo ip -n r1 route`; `sudo ip -n r2 route` | Two namespaces act as routers, static routing, three subnets plus a transit link |
| 2 | Traceroute across the routers | `sudo traceroute -I -n 10.10.2.10` | Three hops: R1, R2, endpoint |
| 3 | The agent really uses the routed path | Windows: `tracert -d 10.10.3.10`; `Test-NetConnection 10.10.3.10 -Port 1514`; Ubuntu: `ss -tn \| grep 1514` | Telemetry from B to C crosses R2 |
| 4 | Event to detection | Windows: `cmd /c "echo NSRUN=demo-1 ID=1"`; Ubuntu: `sudo grep '"id":"100100"' /var/ossec/logs/alerts/alerts.json \| tail -1 \| cut -c1-300`; show the dashboard | Sysmon event, agent, TCP 1514, custom rule 100100 |
| 5 | Reconnaissance and capture | `sudo nmap -sS -Pn -p 135,445,3389 10.10.2.10`; open captures/02-nmap-scan.pcapng in Wireshark with filter `tcp.flags.syn==1` | SYN, SYN-ACK, RST, addresses and ports |
| 6 | Impairment | `sudo ./scripts/cond.sh mod`; `sudo ./scripts/cond.sh show`; Windows: `ping -n 4 10.10.3.10`; repeat step 4 with ID=2 | netem delay, loss and tbf on R2 links; RTT near 100 ms |
| 7 | Restore | `sudo ./scripts/cond.sh clear` | Impairments removed |
| 8 | Results | `column -s, -t results/summary.csv`; show report section 8 | 3 conditions x 3 runs, mean and standard deviation |

## Likely questions

* **Why namespaces, not GNS3/FRR?** 16 GB RAM; the requirements permit namespaces; the report states the change.
* **Does the telemetry cross both routers?** No, only R2 (both VMs are behind R2). Attacker, ICMP and traceroute traffic crosses both.
* **Why a marker event instead of Nmap detection?** It gives each event a unique identity so delivery and delay can be measured per event.
* **How is delay measured?** Alert timestamp minus Sysmon event time, per event; the clock-offset note in the report explains the uncertainty.
