import json, re, csv, sys, os, statistics as st, datetime as dt, collections

root = os.path.expanduser("~/netsentinel") if len(sys.argv) > 2 else os.getcwd()
if len(sys.argv) > 2:
    root = sys.argv[2]
os.chdir(root)
off = float(sys.argv[1]) if len(sys.argv) > 1 else 0.0

rows = collections.defaultdict(dict)
fp = 0
total_rule = 0
for line in open("results/alerts.json"):
    try:
        a = json.loads(line)
    except Exception:
        continue
    if a.get("rule", {}).get("id") != "100100":
        continue
    total_rule += 1
    w = a["data"]["win"]
    cl = w["eventdata"].get("commandLine", "")
    m = re.search(r"NSRUN=(\w+)-(\d+) ID=(\d+)", cl)
    if not m:
        fp += 1
        continue
    s = w["system"]["systemTime"].rstrip("Z")
    parts = (s.split(".") + ["0"])[:2]
    ev = dt.datetime.fromisoformat(parts[0] + "." + parts[1][:6].ljust(6, "0")).replace(tzinfo=dt.timezone.utc)
    al = dt.datetime.strptime(a["timestamp"], "%Y-%m-%dT%H:%M:%S.%f%z")
    rows[(m.group(1), int(m.group(2)))][int(m.group(3))] = (al - ev).total_seconds() + off

net = {}
for r in csv.DictReader(open("results/net.csv")):
    net[(r["cond"], int(r["run"]))] = r

out = []
for k in sorted(rows):
    if k[0] not in ("base", "mod", "high"):
        continue
    d = list(rows[k].values())
    n = net.get(k, {})
    out.append([k[0], k[1], len(d), round(st.mean(d), 3), round(min(d), 3), round(max(d), 3),
                n.get("rtt_ms", "NA"), n.get("iperf_mbps", "NA"), n.get("retrans", "NA")])

with open("results/runs.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["cond", "run", "delivered_of_10", "mean_delay_s", "min_s", "max_s", "rtt_ms", "iperf_mbps", "retrans"])
    w.writerows(out)

def stats(rs, i):
    v = []
    for x in rs:
        try:
            v.append(float(x[i]))
        except (ValueError, TypeError):
            pass
    if not v:
        return ("NA", "NA", "NA", "NA")
    sd = st.stdev(v) if len(v) > 1 else 0.0
    return (round(st.mean(v), 3), round(sd, 3), round(min(v), 3), round(max(v), 3))

summary = []
for c in ["base", "mod", "high"]:
    rs = [x for x in out if x[0] == c]
    if not rs:
        continue
    delivered = sum(x[2] for x in rs)
    sent = 10 * len(rs)
    summary.append([c, len(rs), delivered, sent, round(100.0 * delivered / sent, 1),
                    *stats(rs, 3), *stats(rs, 6), *stats(rs, 7), *stats(rs, 8)])

with open("results/summary.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["cond", "runs", "delivered", "sent", "delivery_pct",
                "delay_mean", "delay_sd", "delay_min", "delay_max",
                "rtt_mean", "rtt_sd", "rtt_min", "rtt_max",
                "mbps_mean", "mbps_sd", "mbps_min", "mbps_max",
                "retr_mean", "retr_sd", "retr_min", "retr_max"])
    w.writerows(summary)

with open("results/clock_offset.txt", "w") as f:
    f.write(str(off))
with open("results/false_positives.txt", "w") as f:
    f.write("rule_100100_alerts=%d\nwithout_marker=%d\n" % (total_rule, fp))

print("rule 100100 alerts:", total_rule, "| without marker (false positives):", fp, "| offset applied (s):", off)
for s in summary:
    print(s[0], "runs", s[1], "delivery", "%d/%d" % (s[2], s[3]),
          "delay mean/sd", s[5], s[6], "rtt mean/sd", s[9], s[10],
          "mbps mean/sd", s[13], s[14], "retr mean/sd", s[17], s[18])
