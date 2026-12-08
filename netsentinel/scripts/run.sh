#!/bin/bash
NS="$HOME/netsentinel"
cd "$NS" || exit 1
c="$1"; n="$2"
if [ -z "$c" ] || [ -z "$n" ]; then echo "usage: ./scripts/run.sh base|mod|high RUN_NUMBER"; exit 1; fi
tag="$c-$n"
mkdir -p captures results winpkg
[ -f results/net.csv ] || echo "cond,run,iperf_mbps,rtt_ms,retrans" > results/net.csv
sed -i "/^$c,$n,/d" results/net.csv
sudo -v || exit 1
sudo ./scripts/cond.sh "$c" || exit 1
sleep 2
bw=$(iperf3 -c 10.10.3.10 -t 3 -f m 2>/dev/null | grep receiver | tail -1 | awk '{print $(NF-2)}')
[ -z "$bw" ] && bw="NA"
tmp="/tmp/ns-$tag"
rm -f "$tmp.pcapng" "$tmp.pcap" /tmp/ns-dumpcap.err /tmp/ns-tcpdump.err
(
  sudo dumpcap -q -i br-b -f "host 10.10.3.10 and tcp port 1514" -a duration:35 -w "$tmp.pcapng" 2>/tmp/ns-dumpcap.err
  if [ ! -s "$tmp.pcapng" ]; then
    sudo timeout 35 tcpdump -q -i br-b -U -w "$tmp.pcap" "host 10.10.3.10 and tcp port 1514" 2>/tmp/ns-tcpdump.err
    if [ -s "$tmp.pcap" ]; then tshark -r "$tmp.pcap" -F pcapng -w "$tmp.pcapng" 2>/dev/null; fi
  fi
) &
sleep 3
echo "$tag $(date +%s)" > winpkg/trigger.txt
echo
echo "================================================"
echo "ON WINDOWS NOW TYPE:   C:\\f.ps1 $tag"
echo "(skip this if the watcher window is running)"
echo "================================================"
wait
: > winpkg/trigger.txt
if [ ! -s "$tmp.pcapng" ]; then
  echo "CAPTURE FAILED. Errors:"
  cat /tmp/ns-dumpcap.err /tmp/ns-tcpdump.err 2>/dev/null
  exit 1
fi
sudo cp "$tmp.pcapng" "captures/$tag.pcapng"
sudo chown "$USER" "captures/$tag.pcapng"
retr=$(tshark -r "captures/$tag.pcapng" -Y tcp.analysis.retransmission 2>/dev/null | wc -l)
rtt=$(tshark -r "captures/$tag.pcapng" -Y tcp.analysis.ack_rtt -T fields -e tcp.analysis.ack_rtt 2>/dev/null | awk '{s+=$1;n++} END{if(n) printf "%.1f", s/n*1000; else print "NA"}')
echo "$c,$n,$bw,$rtt,$retr" | tee -a results/net.csv
