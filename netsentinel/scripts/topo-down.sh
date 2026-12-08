#!/bin/bash
ip netns del r1 2>/dev/null
ip netns del r2 2>/dev/null
ip link del h-r1 2>/dev/null
ip link del br-b 2>/dev/null
ip link del br-c 2>/dev/null
ip route del 10.10.2.0/24 2>/dev/null
ip route del 10.10.3.0/24 2>/dev/null
ip route del 10.10.12.0/30 2>/dev/null
exit 0
