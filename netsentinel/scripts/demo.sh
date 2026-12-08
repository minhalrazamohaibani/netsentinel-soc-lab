#!/bin/bash
NS="$HOME/netsentinel"
D="$HOME/24K-0554_NetSentinel_SIEM_Lab"
U="anonymous@10.10.3.10"
B='\033[1;36m'; G='\033[1;32m'; Y='\033[1;33m'; N='\033[0m'
say()   { printf "\n${B}=== %s ===${N}\n" "$1"; shift; for l in "$@"; do printf "${Y}  %s${N}\n" "$l"; done; sleep 4; }
run()   { printf "\n${G}\$ %s${N}\n" "$1"; sleep 1; eval "$1"; sleep "${2:-3}"; }
pause() { printf "\n${Y}>>> %s${N}\n" "$1"; printf "    (press Enter to continue) "; read -r _; }
fire()  { echo "$1 $(date +%s)" > "$NS/winpkg/trigger.txt"; }

cd "$NS" || exit 1
sudo -v || exit 1
( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &
KA=$!
trap 'kill $KA 2>/dev/null' EXIT
: > winpkg/trigger.txt
clear

say "NetSentinel SIEM Lab" "CS3001 Computer Networks - Minhal Raza (24K-0554)" "Routed lab: Arch host -> R1 -> R2 -> Windows endpoint and Wazuh SIEM"

say "1/9  Architecture" "Two routers (Linux namespaces r1, r2), three subnets, transit 10.10.12.0/30" "Windows endpoint 10.10.2.10 (Subnet B)   Wazuh server 10.10.3.10 (Subnet C)"
xdg-open diagram/architecture.png >/dev/null 2>&1 &
pause "Keep the diagram visible for about 8 seconds, close it, come back here"

say "2/9  Routing tables and addresses" "Static routes on both routers, IP forwarding enabled"
run "sudo ip -br -n r1 addr"
run "sudo ip -n r1 route"
run "sudo ip -br -n r2 addr"
run "sudo ip -n r2 route"
run "sudo ip netns exec r2 sysctl net.ipv4.ip_forward"

say "3/9  Connectivity and traceroute" "Arch 10.10.1.10 reaches both subnets through R1 and R2"
run "ping -c 3 10.10.2.10"
run "ping -c 3 10.10.3.10"
run "sudo traceroute -I -n 10.10.2.10" 4
run "sudo traceroute -I -n 10.10.3.10" 4

say "4/9  TCP reachability to the SIEM" "Wazuh agent port 1514, enrollment port 1515" "Then: the live agent connection seen on the Wazuh server"
run "nc -zv -w 3 10.10.3.10 1514"
run "nc -zv -w 3 10.10.3.10 1515"
run "ssh -o ConnectTimeout=5 $U 'ss -tn | grep 1514'" 5

say "5/9  Security event to SIEM alert" "Windows runs a marker process (Sysmon event ID 1)" "Wazuh agent -> TCP 1514 -> manager -> custom rule 100100"
fire demo-1
pause "Show the WINDOWS window (watcher prints: running demo-1) for about 8 seconds, then come back"
pause "Show the DASHBOARD in Firefox (rule.id:100100). Expand one event (about 15 seconds), then come back"
: > winpkg/trigger.txt

say "6/9  Reconnaissance and packet evidence" "Nmap SYN scan of the endpoint, crossing both routers"
run "sudo nmap -sS -Pn -p 135,445,3389 10.10.2.10" 4
say "Saved capture 02-nmap-scan.pcapng" "SYN probes, SYN-ACK from open ports 135 and 445, RST"
run "tshark -r captures/02-nmap-scan.pcapng -Y 'tcp.flags.syn==1 || tcp.flags.reset==1' 2>/dev/null | head -12" 5
say "Saved capture 03-wazuh-agent-1514.pcapng" "Agent 10.10.2.10 -> manager 10.10.3.10 port 1514: handshake and event data"
run "tshark -r captures/03-wazuh-agent-1514.pcapng -Y 'tcp.port==1514' 2>/dev/null | head -10" 5
say "Saved capture 01-icmp-traceroute.pcapng" "ICMP echo and Time Exceeded from R1 (10.10.1.1) and R2 (10.10.12.2)"
run "tshark -r captures/01-icmp-traceroute.pcapng -Y icmp 2>/dev/null | head -12" 5

say "7/9  Network impairment on R2's links" "tc netem: delay and loss.  tc tbf: bandwidth limit" "Condition mod: 50 ms per link, 2% loss, 2 Mbit/s"
run "sudo ./scripts/cond.sh mod" 1
run "sudo ./scripts/cond.sh show" 4
say "Arch -> endpoint now crosses one shaped link" "Expect a round trip time near 50 ms"
run "ping -c 4 10.10.2.10" 3
say "Same security event under impairment" "The alert still arrives, slightly later"
fire demo-2
pause "Show the WINDOWS window (running demo-2), then the DASHBOARD (new events appear), then come back"
: > winpkg/trigger.txt
run "sudo ./scripts/cond.sh clear" 1
run "sudo ./scripts/cond.sh show" 3

say "8/9  Experiment results" "3 conditions x 3 runs: base 0% loss, mod 2%, high 5%" "Targets: about 20 ms, 100 ms and 200 ms agent RTT"
run "column -s, -t results/net.csv" 4
run "tr -d '\\r' < results/runs.csv | column -s, -t" 5
say "Summary per condition (mean and standard deviation over 3 runs)" "delay = alert time minus event time (s)   rtt (ms)   mbps = iperf3   retr = TCP retransmissions"
run "tr -d '\\r' < results/summary.csv | cut -d, -f1,2,5,6,7,10,11,14,15,18,19 | column -s, -t" 8

T="$D"; [ -d "$T" ] || T="$NS"
say "9/9  Deliverables" "Report, diagram, captures, screenshots, CSV results, scripts, README, AI disclosure"
run "ls $T" 4
run "ls $T/captures" 4

say "Notes" "Namespaces with static routing instead of GNS3 (allowed by the course)" "Detection is measured on a marker process event" "Endpoint-to-SIEM telemetry crosses R2 only; attacker traffic crosses R1 and R2"
say "End of demo"
