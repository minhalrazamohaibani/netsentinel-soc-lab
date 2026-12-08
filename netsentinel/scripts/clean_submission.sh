#!/bin/bash
D="$HOME/24K-0554_NetSentinel_SIEM_Lab"
if [ ! -d "$D" ]; then echo "folder not found: $D"; exit 1; fi
mode="${1:-dry}"
list=$(mktemp)
find "$D" \( -name '.directory' -o -name '*~' -o -name '*.swp' -o -name '*.bak' -o -name '*.pyc' -o -name '__pycache__' -o -name '.DS_Store' -o -name 'Thumbs.db' -o -name 'Screenshot_*.png' -o -name 'Screenshot from*.png' -o -name '*.msi' -o -name '*.iso' -o -name '*.qcow2' -o -name '*.img' -o -name 'Sysmon.zip' -o -name 'client.keys' -o -name 'wazuh-passwords.txt' -o -name 'wazuh-install-files.tar' -o -name 'trigger.txt' -o -name 'alerts.json' \) -print > "$list"
find "$D" -type f -empty -print >> "$list"
sort -u "$list" -o "$list"
echo "== files and folders that do not belong in the submission:"
if [ -s "$list" ]; then while IFS= read -r f; do ls -ld "$f"; done < "$list"; else echo "(none found)"; fi
echo
echo "== large files over 20 MB (review only, not deleted):"
find "$D" -type f -size +20M -exec ls -lh {} \;
echo
if [ "$mode" = "--delete" ]; then
  while IFS= read -r f; do rm -rf -- "$f"; done < "$list"
  echo "deleted. Rebuilding the zip..."
  cd "$HOME" || exit 1
  rm -f 24K-0554_NetSentinel_SIEM_Lab.zip
  python3 -m zipfile -c 24K-0554_NetSentinel_SIEM_Lab.zip 24K-0554_NetSentinel_SIEM_Lab
  python3 -m zipfile -t 24K-0554_NetSentinel_SIEM_Lab.zip
  ls -lh 24K-0554_NetSentinel_SIEM_Lab.zip
  echo "captures:    $(ls "$D/captures" 2>/dev/null | grep -c pcapng)"
  echo "screenshots: $(ls "$D/screenshots" 2>/dev/null | grep -c png)"
else
  echo "DRY RUN: nothing deleted. Run with --delete to remove the items above."
fi
rm -f "$list"
