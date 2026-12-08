import re, os, collections
p = os.path.expanduser("~/netsentinel/results/alerts.json")
ids = collections.defaultdict(set)
for line in open(p):
    for m in re.finditer(r"NSRUN=(\w+)-(\d+) ID=(\d+)", line):
        ids[(m.group(1), int(m.group(2)))].add(int(m.group(3)))
order = [(c, n) for n in (1, 2, 3) for c in ("base", "mod", "high")]
miss = []
for c, n in order:
    k = len(ids.get((c, n), ()))
    print("%-5s %d   distinct events found: %2d %s" % (c, n, k, "" if k >= 10 else "<-- REDO"))
    if k < 10:
        miss.append((c, n))
other = sorted(k for k in ids if k not in order)
print("other tags:", ", ".join("%s-%d(%d)" % (c, n, len(ids[(c, n)])) for c, n in other) or "none")
if miss:
    print()
    print("REDO COMMAND:")
    print(" && ".join("./scripts/run.sh %s %d" % (c, n) for c, n in miss))
