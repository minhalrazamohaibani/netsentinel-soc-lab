#!/bin/bash
cd "$HOME/netsentinel" || exit 1
mkdir -p results
sudo ip -n r1 route > results/r1-route.txt
sudo ip -n r2 route > results/r2-route.txt
sudo ip -br -n r1 addr > results/r1-addr.txt
sudo ip -br -n r2 addr > results/r2-addr.txt
ping -c 3 10.10.2.10 > results/ping-windows.txt
ping -c 3 10.10.3.10 > results/ping-wazuh.txt
sudo traceroute -I -n 10.10.2.10 > results/traceroute-windows.txt
{ uname -r; virsh --version; tshark --version | head -1; iperf3 --version | head -1; nmap --version | head -2; } > results/host-versions.txt 2>&1
ls -l results
