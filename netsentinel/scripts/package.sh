#!/bin/bash
SRC="$HOME/netsentinel"
NAME="24K-0554_NetSentinel_SIEM_Lab"
OUT="$HOME/$NAME"
cd "$SRC" || exit 1
rm -rf "$OUT"
mkdir -p "$OUT/report" "$OUT/diagram" "$OUT/config" "$OUT/scripts" "$OUT/results" "$OUT/captures" "$OUT/screenshots" "$OUT/tests" "$OUT/logs" "$OUT/docs"

cp README.md "$OUT/README.md"
cp docs/ai_disclosure.md "$OUT/AI_USE_DISCLOSURE.md"
cp docs/addressing_plan.md docs/demo_checklist.md "$OUT/docs/"
cp tests/test_cases.md "$OUT/tests/"
cp diagram/architecture.svg diagram/architecture.png "$OUT/diagram/"
cp docs/addressing_plan.md "$OUT/diagram/addressing_plan.md"
cp config/* "$OUT/config/"
mkdir -p "$OUT/config/windows"; cp winpkg/*.ps1 "$OUT/config/windows/" 2>/dev/null
cp scripts/*.sh scripts/*.py "$OUT/scripts/"
cp report/24K-0554_NetSentinel_Report.* "$OUT/report/" 2>/dev/null
cp report/report.md "$OUT/report/" 2>/dev/null
cp report/report_template.md report/style.css "$OUT/report/"
cp results/*.csv results/*.txt results/*.json "$OUT/results/" 2>/dev/null
cp captures/*.pcapng "$OUT/captures/" 2>/dev/null
cp screens/*.png "$OUT/screenshots/" 2>/dev/null
cp logs/* "$OUT/logs/" 2>/dev/null
cp "$HOME"/Videos/demo.* "$OUT/" 2>/dev/null

if [ -f results/alerts.json ]; then
  mv "$OUT/results/alerts.json" "$OUT/logs/wazuh-alerts-rule100100.jsonl"
fi

echo "== checklist"
chk() { if [ -e "$1" ]; then echo "OK      $2"; else echo "MISSING $2"; fi; }
chk "$OUT/report/24K-0554_NetSentinel_Report.pdf" "report PDF"
chk "$OUT/report/24K-0554_NetSentinel_Report.docx" "report DOCX"
chk "$OUT/results/net.csv" "results/net.csv"
chk "$OUT/results/runs.csv" "results/runs.csv"
chk "$OUT/results/summary.csv" "results/summary.csv"
chk "$OUT/captures/01-icmp-traceroute.pcapng" "capture 01 icmp/traceroute"
chk "$OUT/captures/02-nmap-scan.pcapng" "capture 02 nmap"
chk "$OUT/captures/03-wazuh-agent-1514.pcapng" "capture 03 wazuh 1514"
for c in base mod high; do for n in 1 2 3; do chk "$OUT/captures/$c-$n.pcapng" "capture $c-$n"; done; done
echo "pcapng files: $(ls "$OUT/captures" | grep -c pcapng) (expected 12)"
echo "screenshots:  $(ls "$OUT/screenshots" | grep -c png) (expected at least 10)"

cd "$HOME" || exit 1
rm -f "$NAME.zip"
python3 -m zipfile -c "$NAME.zip" "$NAME"
ls -lh "$NAME.zip"
echo "Submit: $HOME/$NAME.zip"
