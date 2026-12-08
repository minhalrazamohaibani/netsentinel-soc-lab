---
title: "NetSentinel SIEM Lab"
subtitle: "Effect of Network Delay, Loss and Bandwidth Limits on Security-Event Delivery in a Routed Wazuh SIEM"
author: "Minhal Raza (24K-0554)"
date: "28 November 2026"
---

**Course:** CS3001 Computer Networks, Fall 2026\
**Institution:** FAST School of Computing, National University of Computer and Emerging Sciences (FAST-NUCES), Karachi\
**Submitted to:** Miss Aqsa Aslam\
**Project type:** Individual project (single member)

# 1. Abstract

NetSentinel SIEM Lab is a small routed enterprise-style network built on one laptop. A Windows 11 endpoint running Sysmon and the Wazuh agent sends telemetry to a Wazuh SIEM server, with traffic crossing a router built from a Linux network namespace. A test workstation on a separate subnet reaches both hosts through two routers. The project asks one question: how do delay, packet loss and bandwidth limits applied on router links change the time a SIEM needs to detect a security event, and whether events are delivered at all.

A custom Wazuh rule detects a marker process-creation event generated on the endpoint. The same experiment (10 marker events per run) was repeated for three network conditions with three runs each, using `tc netem` for delay and loss and `tc tbf` for bandwidth shaping. Detection delay, delivery rate, TCP round-trip time, retransmissions and throughput were measured from saved packet captures and Wazuh alert data. All reported values in this document come from the measurements stored in the project archive.

# 2. Problem Statement and Objectives

Centralised monitoring is only useful if security events cross the network reliably and in time. Real networks add delay, drop packets and limit bandwidth, and a SIEM that depends on a single manager is exposed to all three.

The objectives were:

1. Build a reproducible routed topology with at least two routers and three subnets on one laptop.
2. Deploy a centralised Wazuh SIEM server.
3. Enrol a Windows 11 endpoint using the Wazuh agent with Sysmon telemetry.
4. Generate controlled security-relevant events inside an isolated lab.
5. Capture and analyse key protocol exchanges with Wireshark/tcpdump and saved `.pcapng` traces.
6. Measure detection delay, event delivery, RTT and TCP retransmissions under three controlled network conditions.

# 3. Network Architecture and Addressing

## 3.1 Platform choice

The proposal named GNS3 with FRRouting. The implementation instead uses **plain Linux network namespaces with static routing**, which the course requirements explicitly permit. The reason is memory: the laptop has 16 GB of RAM and two virtual machines already need about 10 GB, so two additional router VMs were not practical. This document describes the implemented design.

## 3.2 Topology

![Architecture diagram: two routers, three subnets and a transit network](diagram/architecture.png){width=96%}

The Arch Linux host is the test workstation on Subnet A. Routers R1 and R2 are the network namespaces `r1` and `r2`, connected by veth pairs. Subnets B and C are Linux bridges (`br-b`, `br-c`) on the host with no IP address of their own; each virtual machine's network card is attached to its bridge through libvirt. R2 is the gateway of both bridges. The Windows and Wazuh machines therefore communicate only through the routed topology.

## 3.3 Addressing plan

| Segment / node | Role | Address |
|---|---|---|
| Subnet A | Test workstation LAN | 10.10.1.0/24 |
| Arch host (`h-r1`) | Test / attack workstation | 10.10.1.10/24 |
| R1 `r1-h` | Gateway of Subnet A | 10.10.1.1/24 |
| Transit | R1–R2 link | 10.10.12.0/30 |
| R1 `r1-r2` | Transit interface | 10.10.12.1/30 |
| R2 `r2-r1` | Transit interface | 10.10.12.2/30 |
| Subnet B | Windows endpoint LAN | 10.10.2.0/24 |
| Windows SOC-ENDPOINT-01 | Monitored endpoint | 10.10.2.10/24, gateway 10.10.2.1 |
| R2 `r2-b` | Gateway of Subnet B | 10.10.2.1/24 |
| Subnet C | SIEM server LAN | 10.10.3.0/24 |
| Ubuntu Wazuh server | SIEM | 10.10.3.10/24, gateway 10.10.3.1 |
| R2 `r2-c` | Gateway of Subnet C | 10.10.3.1/24 |

## 3.4 Routing

Static routes are used. R1 forwards 10.10.2.0/24 and 10.10.3.0/24 to R2 (10.10.12.2). R2 forwards 10.10.1.0/24 to R1 (10.10.12.1). The Arch host routes 10.10.2.0/24, 10.10.3.0/24 and 10.10.12.0/30 via R1 (10.10.1.1). IP forwarding is enabled inside both namespaces.

![Routing tables of R1 and R2](screens/01-routing-tables.png){width=62%}

A traceroute from the Arch host to the Windows endpoint crosses both routers.

![Traceroute from Arch to the Windows endpoint across R1 and R2](screens/02-traceroute.png){width=62%}

**Path note.** The attacker, ICMP and traceroute traffic from Subnet A crosses R1 and R2. The Windows-to-Wazuh telemetry travels from Subnet B to Subnet C and therefore crosses R2 only, because both machines sit behind R2.

# 4. Technologies and Protocols

| Component | Version / detail | Role |
|---|---|---|
| Arch Linux host | QEMU/KVM, libvirt, virt-manager | Hypervisor, namespaces, test tools |
| Ubuntu Server | 24.04.5 LTS | Wazuh all-in-one server |
| Wazuh | 4.14.8 (manager, indexer, dashboard) | SIEM |
| Windows 11 Enterprise Evaluation | build 26100 | Monitored endpoint |
| Wazuh agent | 4.14.8 | Forwards events to manager |
| Sysmon | Microsoft Sysinternals, default configuration | Process-creation telemetry |
| `ip`, `ip netns` | iproute2 | Namespaces, addressing, routes |
| `tc netem`, `tc tbf` | Linux traffic control | Delay, loss, bandwidth |
| tcpdump / dumpcap / Wireshark / tshark | | Capture and analysis |
| iperf3 | 3.16 on the server | Throughput measurement |
| Nmap, ping, traceroute | | Reconnaissance and path tests |

| Protocol / port | Use |
|---|---|
| IPv4, ICMP | Addressing, forwarding, ping, traceroute |
| TCP 1514 | Wazuh agent to manager event channel |
| TCP 1515 | Wazuh agent enrolment |
| HTTPS 443 | Wazuh dashboard |
| TCP 5201 | iperf3 |
| TCP 135, 445 | Nmap targets on the endpoint |

# 5. Implementation Methodology

1. **Virtual machines.** Ubuntu 24.04 (6 GB RAM, 4 vCPU) hosts Wazuh. Windows 11 (4 GB RAM, 2 vCPU) is the endpoint. Both use libvirt.
2. **Routed topology.** The script `scripts/topo-up.sh` creates namespaces `r1` and `r2`, three veth pairs, two bridges, addresses and static routes.
3. **VM attachment.** Each VM's network interface was changed from libvirt's default NAT network to a bridge: Wazuh to `br-c`, Windows to `br-b`, using `virsh detach-interface` and `attach-interface` with the original MAC addresses.
4. **Guest addressing.** The Wazuh server uses a static netplan configuration; the Windows endpoint uses a static address set with PowerShell. Neither uses NAT any more.
5. **Agent.** The Wazuh agent on Windows was enrolled as `SOC-ENDPOINT-01` and its manager address set to 10.10.3.10, so all agent traffic crosses the routed network.
6. **Sysmon.** Sysmon was installed on the endpoint and the Wazuh agent was configured to read the `Microsoft-Windows-Sysmon/Operational` event channel.
7. **Detection rule.** A custom rule was added to the manager (Section 6).
8. **Impairments.** `scripts/cond.sh` applies `netem` then `tbf` to the egress queues of R2's interfaces towards Subnet B (`r2-b`) and Subnet C (`r2-c`).

# 6. Security Event and Proof of Concept

## 6.1 Telemetry and detection

Sysmon records every process creation (event ID 1). The Wazuh agent forwards those events to the manager over TCP 1514 and the manager's built-in Sysmon rules decode them. A custom rule, `100100` at level 10, matches Sysmon process-creation events whose command line contains the marker `NSRUN=`:

```xml
<group name="netsentinel,">
  <rule id="100100" level="10">
    <if_sid>61603</if_sid>
    <field name="win.eventdata.commandLine" type="pcre2">NSRUN=</field>
    <description>NetSentinel: marker process executed on SOC-ENDPOINT-01</description>
  </rule>
</group>
```

The marker event is generated on the endpoint with `cmd /c "echo NSRUN=<condition>-<run> ID=<n>"`. Using a marker gives every event a unique, searchable identity, which makes delivery and delay measurable event by event.

![Wazuh dashboard showing the custom rule 100100 alert from SOC-ENDPOINT-01](screens/04-wazuh-alert.png){width=62%}

![Wazuh dashboard: SOC-ENDPOINT-01 active at 10.10.2.10](screens/13-dashboard-agent.png){width=62%}

![Wazuh dashboard: Sysmon event with the NSRUN marker command line](screens/14-dashboard-sysmon-event.png){width=62%}

![Sysmon and Wazuh agent services running on the endpoint](screens/03-sysmon-service.png){width=62%}

![Established agent connection to TCP 1514 on the manager, seen from 10.10.2.10](screens/05-agent-connection.png){width=62%}

## 6.2 Reconnaissance

From the Arch host, Nmap scanned the endpoint: `nmap -sS -Pn -p 22,80,135,139,445,3389 10.10.2.10`. This produces SYN, SYN-ACK and RST exchanges across both routers (capture `02-nmap-scan.pcapng`). The scan output is stored in `results/nmap-scan.txt`. In this configuration Sysmon is installed without a network-connection rule set, so the scan is recorded as network evidence in the captures only. No Wazuh detection was configured or measured for the scan; the SIEM detection experiments use the marker process event.

## 6.3 Correctness check

A benign command (`cmd /c "echo hello-benign"`) was executed to confirm that rule 100100 does not fire without the marker. Across all runs, 244 alerts from rule 100100 were recorded and 0 of them had no marker (false positives).

# 7. Experimental Conditions and Methodology

## 7.1 Conditions

Impairments are applied to the egress queue of both `r2-b` and `r2-c`. The agent's round trip crosses one of each, so its RTT is the sum of the two configured delays. Loss is applied per direction. `tbf` rate limits the same interfaces; `latency 400ms` bounds queueing delay.

| Condition | Delay per link | Target agent RTT | Loss per direction | `tbf` rate | `tbf` burst |
|---|---:|---:|---:|---:|---:|
| Baseline (`base`) | 10 ms | about 20 ms | 0% | 100 Mbit/s | 128 kB |
| Moderate (`mod`) | 50 ms | about 100 ms | 2% | 2 Mbit/s | 10 kB |
| High (`high`) | 100 ms | about 200 ms | 5% | 512 kbit/s | 6 kB |

The bandwidth limits were chosen so that the baseline is effectively unconstrained, the moderate case limits throughput to a typical poor WAN uplink, and the high case is a very constrained link.

![Impairments applied on R2 (`tc qdisc show`)](screens/10-tc-show.png){width=62%}

## 7.2 Procedure

For each run, `scripts/run.sh` (a) applies the condition, (b) measures TCP throughput with a 3-second `iperf3` test from the Arch host to the Wazuh server through the shaped interface, (c) starts a 33-second capture of the agent's TCP 1514 traffic on `br-b`, and (d) the operator runs 10 marker events on the endpoint, 1 second apart. Each condition was run three times, in the order base, mod, high, repeated, giving nine runs and 90 marker events.

## 7.3 Metrics

* **Detection delay:** Wazuh alert timestamp minus the Sysmon event time recorded in the alert, per event, averaged per run.
* **Delivery rate:** alerts received divided by marker events sent (10 per run).
* **RTT:** mean of Wireshark's `tcp.analysis.ack_rtt` for the agent connection, measured on the endpoint side of R2.
* **Retransmissions:** count of `tcp.analysis.retransmission` packets in the run's capture. The capture is taken on the endpoint side of R2, so losses applied on R2's egress are visible as retransmitted segments.
* **Throughput:** `iperf3` receiver rate in Mbit/s.
* **Mean and spread:** mean and sample standard deviation across the three runs of each condition, with minimum and maximum also stored.

# 8. Results

## 8.1 Per-run measurements

| Condition | Run | Alerts / 10 | Mean delay (s) | Min (s) | Max (s) | RTT (ms) | Throughput (Mbit/s) | Retransmissions |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Baseline | 1 | 10 | 1.368 | 1.361 | 1.373 | 29.8 | 94.60 | 0 |
| Baseline | 2 | 10 | 2.421 | 2.411 | 2.429 | 21.1 | 94.60 | 0 |
| Baseline | 3 | 10 | 2.426 | 2.415 | 2.430 | 24.6 | 94.70 | 0 |
| Moderate | 1 | 10 | 2.458 | 2.456 | 2.461 | 100.3 | 1.62 | 1 |
| Moderate | 2 | 10 | 2.463 | 2.454 | 2.470 | 126.2 | 1.62 | 3 |
| Moderate | 3 | 10 | 2.506 | 2.458 | 2.877 | 102.2 | 1.59 | 2 |
| High | 1 | 10 | 2.573 | 2.505 | 3.142 | 199.2 | 0.31 | 3 |
| High | 2 | 10 | 2.511 | 2.503 | 2.522 | 204.8 | 0.31 | 3 |
| High | 3 | 10 | 2.612 | 2.506 | 3.019 | 262.0 | 0.29 | 16 |

## 8.2 Summary by condition (mean ± standard deviation over three runs)

| Condition | Runs | Delivery | Detection delay (s) | RTT (ms) | Throughput (Mbit/s) | Retransmissions |
|---|---:|---:|---:|---:|---:|---:|
| Baseline | 3 | 30/30 (100.0%) | 2.072 ± 0.609 | 25.2 ± 4.4 | 94.63 ± 0.06 | 0.0 ± 0.0 |
| Moderate | 3 | 30/30 (100.0%) | 2.476 ± 0.026 | 109.6 ± 14.4 | 1.61 ± 0.02 | 2.0 ± 1.0 |
| High | 3 | 30/30 (100.0%) | 2.565 ± 0.051 | 222.0 ± 34.8 | 0.30 ± 0.01 | 7.3 ± 7.5 |

Range (min–max across runs): Baseline delay 1.368–2.426 s, RTT 21.1–29.8 ms; Moderate delay 2.458–2.506 s, RTT 100.3–126.2 ms; High delay 2.511–2.612 s, RTT 199.2–262.0 ms.

**Clock note.** No clock-offset correction was applied. Detection delay compares timestamps from the Windows and Ubuntu virtual machines, so absolute values carry the unmeasured offset between those clocks; the offset is constant across runs, so comparisons between conditions are unaffected.

## 8.3 Discussion of results

Mean detection delay was 2.072 s at baseline, 2.476 s under moderate impairment and 2.565 s under high impairment (standard deviations 0.609, 0.026 and 0.051 s).

Detection delay rose with every step of impairment severity.

Every marker event produced an alert under every condition (100%% delivery). TCP's retransmission mechanism recovered the packets dropped by `netem`, so loss cost time rather than events.

The measured TCP acknowledgement RTT averaged 25.2 ms, 109.6 ms and 222.0 ms against configured targets of about 20, 100 and 200 ms.

Mean TCP retransmissions per run on the agent connection were 0.0, 2.0 and 7.3 for the three conditions.

Retransmissions increased where packet loss was applied, as expected for random loss on a reliable transport.

iperf3 throughput through the shaped interface averaged 94.63, 1.61 and 0.30 Mbit/s against `tbf` limits of 100, 2 and 0.512 Mbit/s. Loss and delay also lower TCP throughput, so measured values at or below the configured rate are expected.

The agent's telemetry is small, so the bandwidth limits affect it far less than they affect the bulk iperf3 transfer; they show up mainly in the throughput column.

# 9. Packet Analysis

**ICMP and traceroute.** The capture `01-icmp-traceroute.pcapng` was taken on the Arch host's interface towards R1. Echo requests and replies between 10.10.1.10 and 10.10.2.10 are visible, and traceroute (ICMP mode) shows ICMP Time Exceeded messages from 10.10.1.1 (R1) and 10.10.12.2 (R2) before the final echo reply from 10.10.2.10, with the TTL incrementing by one per probe.

![ICMP echo and Time Exceeded packets during ping and traceroute](screens/06-wireshark-icmp.png){width=62%}

**Nmap scan.** In `02-nmap-scan.pcapng`, each probe is a TCP SYN from 10.10.1.10 to a target port on 10.10.2.10. Open ports (135 and 445) answer with SYN-ACK, which Nmap closes with RST; filtered ports produce no answer. The filter `tcp.flags.syn==1 && tcp.flags.ack==0` isolates the probes.

![Nmap SYN probes, SYN-ACK from open ports and RST](screens/07-wireshark-nmap.png){width=62%}

**Wazuh agent to manager.** In `03-wazuh-agent-1514.pcapng`, the agent at 10.10.2.10 opens a TCP connection to 10.10.3.10 port 1514 (SYN, SYN-ACK, ACK) after a service restart and then sends event data in PSH-ACK segments acknowledged by the manager.

![Agent connection and event data on TCP 1514](screens/08-wireshark-1514.png){width=62%}

**Behaviour under impairment.** The retransmission counts in Section 8 quantify this effect. In runs where retransmissions occurred, segments lost on R2's egress are resent by the endpoint and are flagged by Wireshark, and the time between a data segment and its acknowledgement reflects the configured delays.

![TCP retransmissions in a high-impairment run](screens/09-wireshark-retrans.png){width=62%}

The traces submitted are `01-icmp-traceroute.pcapng`, `02-nmap-scan.pcapng`, `03-wazuh-agent-1514.pcapng` and nine experiment captures (`base-1` to `high-3`).

# 10. Discussion and Limitations

* **Platform.** Namespaces with static routing replaced GNS3/FRR. Functionally this satisfies the routed-topology requirement, but there is no dynamic routing protocol.
* **Path length.** Windows-to-Wazuh telemetry crosses one router (R2). Only the attacker, ICMP and traceroute traffic crosses both.
* **Detection scenario.** Detection was measured on a marker process-creation event rather than on Nmap or failed-login activity, because it gives a deterministic event identity. Nmap activity is evidenced in captures only.
* **Clock offset.** Detection delay compares a Windows clock with a Linux clock in two virtual machines. Unless an offset correction is stated in Section 8, absolute delay values carry an unmeasured clock-offset uncertainty; the offset is constant across runs, so differences between conditions remain meaningful.
* **Enrolment.** The TCP 1515 enrolment exchange occurred before the routed network existed and was not captured.
* **Sample size.** Three runs of ten events per condition gives a small sample; standard deviations are indicative.
* **RTT definition.** RTT is the TCP acknowledgement time for the agent connection, which includes both configured link delays and the manager's acknowledgement time.
* **Loss model.** Loss is random and applied independently per direction, so end-to-end loss for a round trip is about twice the configured per-direction value.

# 11. Conclusion

A routed enterprise-style SIEM lab was built on one laptop with two routers, three subnets and a transit network, with real Windows and Wazuh machines communicating through it. Controlled delay, loss and bandwidth limits were applied on router links and nine experiment runs were measured. The measured detection delay, delivery rate, RTT, retransmissions and throughput are reported in Section 8, together with the saved captures and scripts needed to repeat the work.

# 12. References

1. Wazuh Documentation. https://documentation.wazuh.com
2. Microsoft Sysinternals, Sysmon. https://learn.microsoft.com/sysinternals/downloads/sysmon
3. `tc-netem(8)` manual page. https://man7.org/linux/man-pages/man8/tc-netem.8.html
4. `tc-tbf(8)` manual page. https://man7.org/linux/man-pages/man8/tc-tbf.8.html
5. `ip-netns(8)` manual page. https://man7.org/linux/man-pages/man8/ip-netns.8.html
6. iperf3 documentation. https://iperf.fr/iperf-doc.php
7. Wireshark User's Guide. https://www.wireshark.org/docs/wsug_html_chunked/
8. RFC 791 (IPv4), RFC 792 (ICMP), RFC 9293 (TCP).
