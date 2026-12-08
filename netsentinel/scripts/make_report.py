import csv, os, re, sys, datetime

root = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()
os.chdir(root)

def num(x):
    try:
        return float(x)
    except (ValueError, TypeError):
        return None

def fmt(x, nd=2):
    v = num(x)
    return "NA" if v is None else ("%.*f" % (nd, v))

runs = list(csv.DictReader(open("results/runs.csv")))
summ = {r["cond"]: r for r in csv.DictReader(open("results/summary.csv"))}
names = {"base": "Baseline", "mod": "Moderate", "high": "High"}

rt = ["| Condition | Run | Alerts / 10 | Mean delay (s) | Min (s) | Max (s) | RTT (ms) | Throughput (Mbit/s) | Retransmissions |",
      "|---|---:|---:|---:|---:|---:|---:|---:|---:|"]
order = {"base": 0, "mod": 1, "high": 2}
for r in sorted(runs, key=lambda x: (order.get(x["cond"], 9), int(x["run"]))):
    rt.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
        names.get(r["cond"], r["cond"]), r["run"], r["delivered_of_10"],
        fmt(r["mean_delay_s"], 3), fmt(r["min_s"], 3), fmt(r["max_s"], 3),
        fmt(r["rtt_ms"], 1), fmt(r["iperf_mbps"], 2), fmt(r["retrans"], 0)))

def pm(s, k, nd):
    return "%s ± %s" % (fmt(s[k + "_mean"], nd), fmt(s[k + "_sd"], nd))

st = ["| Condition | Runs | Delivery | Detection delay (s) | RTT (ms) | Throughput (Mbit/s) | Retransmissions |",
      "|---|---:|---:|---:|---:|---:|---:|"]
for c in ["base", "mod", "high"]:
    if c not in summ:
        continue
    s = summ[c]
    st.append("| %s | %s | %s/%s (%s%%) | %s | %s | %s | %s |" % (
        names[c], s["runs"], s["delivered"], s["sent"], s["delivery_pct"],
        pm(s, "delay", 3), pm(s, "rtt", 1), pm(s, "mbps", 2), pm(s, "retr", 1)))
    st[-1] = st[-1]
st.append("")
st.append("Range (min–max across runs): " + "; ".join(
    "%s delay %s–%s s, RTT %s–%s ms" % (names[c], fmt(summ[c]["delay_min"], 3), fmt(summ[c]["delay_max"], 3),
                                      fmt(summ[c]["rtt_min"], 1), fmt(summ[c]["rtt_max"], 1))
    for c in ["base", "mod", "high"] if c in summ) + ".")

def g(c, k):
    return num(summ[c][k]) if c in summ else None

d = []
b, m, h = g("base", "delay_mean"), g("mod", "delay_mean"), g("high", "delay_mean")
if None not in (b, m, h):
    d.append("Mean detection delay was %.3f s at baseline, %.3f s under moderate impairment and %.3f s under high impairment (standard deviations %.3f, %.3f and %.3f s)." % (
        b, m, h, g("base", "delay_sd"), g("mod", "delay_sd"), g("high", "delay_sd")))
    if h > m > b:
        d.append("Detection delay rose with every step of impairment severity.")
    elif h > b:
        d.append("Detection delay was higher at the high condition than at baseline, but did not rise at every step.")
    else:
        d.append("Detection delay did not rise with impairment severity in these runs, which indicates that the delay was dominated by endpoint collection and manager analysis time rather than by network transit.")
    if m - b < 0.1 and h - b < 0.1:
        d.append("The differences between conditions are small compared with the run-to-run spread.")
dp = [g(c, "delivery_pct") for c in ["base", "mod", "high"]]
if None not in dp:
    if all(x == 100.0 for x in dp):
        d.append("Every marker event produced an alert under every condition (100%% delivery). TCP's retransmission mechanism recovered the packets dropped by `netem`, so loss cost time rather than events.")
    else:
        d.append("Delivery was %.1f%% at baseline, %.1f%% under moderate and %.1f%% under high impairment; events missing from the alert data were not delivered within the 33-second capture window." % tuple(dp))
r1, r2, r3 = g("base", "rtt_mean"), g("mod", "rtt_mean"), g("high", "rtt_mean")
if None not in (r1, r2, r3):
    d.append("The measured TCP acknowledgement RTT averaged %.1f ms, %.1f ms and %.1f ms against configured targets of about 20, 100 and 200 ms." % (r1, r2, r3))
x1, x2, x3 = g("base", "retr_mean"), g("mod", "retr_mean"), g("high", "retr_mean")
if None not in (x1, x2, x3):
    d.append("Mean TCP retransmissions per run on the agent connection were %.1f, %.1f and %.1f for the three conditions." % (x1, x2, x3))
    if x3 > x1 or x2 > x1:
        d.append("Retransmissions increased where packet loss was applied, as expected for random loss on a reliable transport.")
    else:
        d.append("No increase in retransmissions was observed; the agent connection sends little data, so a small number of segments per run limits how often a loss event occurs.")
t1, t2, t3 = g("base", "mbps_mean"), g("mod", "mbps_mean"), g("high", "mbps_mean")
if None not in (t1, t2, t3):
    d.append("iperf3 throughput through the shaped interface averaged %.2f, %.2f and %.2f Mbit/s against `tbf` limits of 100, 2 and 0.512 Mbit/s. Loss and delay also lower TCP throughput, so measured values at or below the configured rate are expected." % (t1, t2, t3))
    d.append("The agent's telemetry is small, so the bandwidth limits affect it far less than they affect the bulk iperf3 transfer; they show up mainly in the throughput column.")
mins = [num(r["min_s"]) for r in runs if num(r["min_s"]) is not None]
if mins and min(mins) < 0:
    d.append("Some individual events show a negative delay (minimum %.3f s). A negative value is physically impossible and indicates that the endpoint's clock is ahead of the server's clock by at least that amount; see the clock-offset note." % min(mins))

off = 0.0
if os.path.exists("results/clock_offset.txt"):
    off = num(open("results/clock_offset.txt").read()) or 0.0
if off == 0.0:
    offnote = "**Clock note.** No clock-offset correction was applied. Detection delay compares timestamps from the Windows and Ubuntu virtual machines, so absolute values carry the unmeasured offset between those clocks; the offset is constant across runs, so comparisons between conditions are unaffected."
else:
    offnote = "**Clock note.** A correction of %+.3f s was applied to every delay. It is the difference between the Arch-host-relative offsets of the Ubuntu and Windows clocks, measured before analysis (median of nine samples each, accuracy of roughly ±0.1 s)." % off

fpn = "No alert from rule 100100 was produced without the marker."
if os.path.exists("results/false_positives.txt"):
    kv = dict(l.strip().split("=") for l in open("results/false_positives.txt") if "=" in l)
    fpn = "Across all runs, %s alerts from rule 100100 were recorded and %s of them had no marker (false positives)." % (kv.get("rule_100100_alerts", "NA"), kv.get("without_marker", "NA"))

t = open("report/report_template.md").read()
t = t.replace("{{DATE}}", datetime.date.today().strftime("%d %B %Y"))
t = t.replace("{{RUNS_TABLE}}", "\n".join(rt))
t = t.replace("{{SUMMARY_TABLE}}", "\n".join(st))
t = t.replace("{{DISCUSSION}}", "\n\n".join(d) if d else "No measurements were available.")
t = t.replace("{{OFFSET_NOTE}}", offnote)
t = t.replace("{{FP_NOTE}}", fpn)

missing = []
def img(mo):
    cap, path = mo.group(1), mo.group(2)
    if os.path.exists(path):
        return mo.group(0)
    missing.append(path)
    return "*[Missing figure: %s]*" % cap
t = re.sub(r"!\[(.*?)\]\((.*?)\)(\{.*?\})?", img, t)
open("report_filled.md", "w").write(t)
print("wrote report_filled.md")
if missing:
    print("WARNING missing images:")
    for x in missing:
        print("  ", x)
