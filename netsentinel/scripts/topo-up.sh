#!/bin/bash
set -e
cd "$(dirname "$0")"
./topo-down.sh
ip netns add r1
ip netns add r2

ip link add h-r1 type veth peer name r1-h
ip link set r1-h netns r1
ip addr add 10.10.1.10/24 dev h-r1
ip link set h-r1 up
ip -n r1 addr add 10.10.1.1/24 dev r1-h
ip -n r1 link set r1-h up

ip link add r1-r2 type veth peer name r2-r1
ip link set r1-r2 netns r1
ip link set r2-r1 netns r2
ip -n r1 addr add 10.10.12.1/30 dev r1-r2
ip -n r2 addr add 10.10.12.2/30 dev r2-r1
ip -n r1 link set r1-r2 up
ip -n r2 link set r2-r1 up

ip link add br-b type bridge
ip link add br-c type bridge
ip link set br-b up
ip link set br-c up

ip link add r2-b type veth peer name brb-p
ip link set r2-b netns r2
ip link set brb-p master br-b
ip link set brb-p up
ip -n r2 addr add 10.10.2.1/24 dev r2-b
ip -n r2 link set r2-b up

ip link add r2-c type veth peer name brc-p
ip link set r2-c netns r2
ip link set brc-p master br-c
ip link set brc-p up
ip -n r2 addr add 10.10.3.1/24 dev r2-c
ip -n r2 link set r2-c up

ip -n r1 link set lo up
ip -n r2 link set lo up
ip netns exec r1 sysctl -qw net.ipv4.ip_forward=1
ip netns exec r2 sysctl -qw net.ipv4.ip_forward=1

ip -n r1 route add 10.10.2.0/24 via 10.10.12.2
ip -n r1 route add 10.10.3.0/24 via 10.10.12.2
ip -n r2 route add 10.10.1.0/24 via 10.10.12.1
ip route add 10.10.2.0/24 via 10.10.1.1
ip route add 10.10.3.0/24 via 10.10.1.1
ip route add 10.10.12.0/30 via 10.10.1.1
echo "topology up"
