#!/bin/bash
cd "$HOME/netsentinel" || exit 1
python3 scripts/make_report.py "$HOME/netsentinel" || exit 1
mkdir -p report
pandoc report_filled.md -o report/24K-0554_NetSentinel_Report.docx --resource-path=.
pandoc report_filled.md -o report/report.html --standalone --embed-resources --css report/style.css --resource-path=.
if command -v wkhtmltopdf >/dev/null 2>&1; then
  wkhtmltopdf --enable-local-file-access -q -s A4 -T 18mm -B 18mm -L 16mm -R 16mm report/report.html report/24K-0554_NetSentinel_Report.pdf
elif command -v weasyprint >/dev/null 2>&1; then
  weasyprint report/report.html report/24K-0554_NetSentinel_Report.pdf
else
  echo "no PDF tool: open report/report.html in a browser and use Print > Save as PDF"
fi
cp report_filled.md report/report.md
ls -lh report
