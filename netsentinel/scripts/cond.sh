#!/bin/bash
case "$1" in
  base)  d=10ms;  l=0%; r=100mbit; b=128kb;;
  mod)   d=50ms;  l=2%; r=2mbit;   b=10kb;;
  high)  d=100ms; l=5%; r=512kbit; b=6kb;;
  clear)
    for i in r2-b r2-c; do ip netns exec r2 tc qdisc del dev "$i" root 2>/dev/null; done
    exit 0;;
  show)
    for i in r2-b r2-c; do echo "== $i"; ip netns exec r2 tc qdisc show dev "$i"; done
    exit 0;;
  *) echo "usage: sudo ./cond.sh base|mod|high|clear|show"; exit 1;;
esac
for i in r2-b r2-c; do
  ip netns exec r2 tc qdisc del dev "$i" root 2>/dev/null
  ip netns exec r2 tc qdisc add dev "$i" root handle 1: netem delay "$d" loss "$l"
  ip netns exec r2 tc qdisc add dev "$i" parent 1:1 handle 10: tbf rate "$r" burst "$b" latency 400ms
done
