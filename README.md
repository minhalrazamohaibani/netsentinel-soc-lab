# NetSentinel SIEM Lab

Minhal Raza

A routed enterprise-style lab on one laptop: a Windows 11 endpoint (Sysmon + Wazuh agent) sends telemetry to a Wazuh SIEM server through a topology of two routers (Linux network namespaces), three subnets and a transit network. The project measures how delay, packet loss and bandwidth limits applied with `tc netem` and `tc tbf` on router links change security-event delivery and alert-detection time.

> Implementation note: the proposal named GNS3 + FRRouting. The implementation uses **plain Linux network namespaces with static routing** (permitted by the course) because the laptop has 16 GB of RAM.

## Architecture

See `diagram/architecture.png` (source `diagram/architecture.svg`) and `docs/addressing_plan.md`.

| Subnet | Network | Host |
|---|---|---|
| A (test LAN) | 10.10.1.0/24 | Arch host 10.10.1.10, R1 gateway 10.10.1.1 |
| Transit | 10.10.12.0/30 | R1 10.10.12.1, R2 10.10.12.2 |
| B (endpoint LAN) | 10.10.2.0/24 | Windows 10.10.2.10, R2 gateway 10.10.2.1 |
| C (SIEM LAN) | 10.10.3.0/24 | Wazuh 10.10.3.10, R2 gateway 10.10.3.1 |

Ports: TCP 1514 (agent events), 1515 (enrolment), 443 (dashboard), 5201 (iperf3).

## Requirements

* Host: Arch Linux with QEMU/KVM, libvirt, virt-manager, 16 GB RAM. Packages: `nmap wireshark-qt tcpdump traceroute openbsd-netcat iperf3 python pandoc-cli wkhtmltopdf` (the last two only for building the report).
* VM 1 `wazuh-server`: Ubuntu Server 24.04, 6 GB RAM, 4 vCPU, Wazuh 4.14.8 all-in-one (`curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh && sudo bash wazuh-install.sh -a`). Install `iperf3` (`sudo apt-get install -y iperf3`).
* VM 2 `win11_soc`: Windows 11 Enterprise Evaluation, 4 GB RAM, 2 vCPU, Wazuh agent 4.14.8, Sysmon.
* No cloud service is needed.

## Repository layout

| Path | Content |
|---|---|
| `scripts/topo-up.sh`, `topo-down.sh` | Create / remove the namespace topology |
| `scripts/cond.sh` | Apply, show or clear `tc netem` + `tc tbf` conditions (`base`, `mod`, `high`) |
| `scripts/run.sh` | One experiment run (impairment, iperf3, capture, metrics) |
| `scripts/analyze.py` | Detection delay, delivery and summary statistics |
| `scripts/make_report.py`, `build_report.sh` | Build the report from the template and the CSV results |
| `scripts/collect_evidence.sh`, `timeserver.py`, `ubuntu_offset.sh` | Evidence collection and optional clock-offset measurement |
| `config/` | Wazuh rule, netplan file, Windows setup script, Sysmon / agent configuration |
| `captures/` | `.pcapng` traces |
| `results/` | Raw CSV, summary, scan output, routing tables |
| `screens/` | Annotated screenshots |
| `tests/test_cases.md` | Test cases |
| `docs/` | Addressing plan, demo checklist |
| `report/` | Technical report |

## Reproduce the lab

All commands run on the Arch host unless a machine is named.

### 1. Build the routed topology

```bash
cd ~/netsentinel/scripts
chmod +x *.sh
sudo ./topo-up.sh
```

Run this **before** starting the VMs (it rebuilds the bridges). Verify:

```bash
sudo ip -n r1 route
sudo ip -n r2 route
ping -c 2 10.10.2.1
ping -c 2 10.10.3.1
traceroute -n 10.10.3.1
```

### 2. Attach the VMs to the bridges (VMs shut off)

```bash
sudo virsh detach-interface wazuh-server network --mac 52:54:00:60:67:6e --config
sudo virsh attach-interface wazuh-server bridge br-c --mac 52:54:00:60:67:6e --model virtio --config
sudo virsh detach-interface win11_soc network --mac 52:54:00:32:74:e9 --config
sudo virsh attach-interface win11_soc bridge br-b --mac 52:54:00:32:74:e9 --model e1000e --config
sudo virsh domiflist wazuh-server
sudo virsh domiflist win11_soc
```

Use the MAC addresses shown by `sudo virsh domiflist <vm>` on your system.

### 3. Configure the guests

* Ubuntu: copy `config/netplan-ubuntu-wazuh.yaml` to `/etc/netplan/60-netsentinel.yaml` (adjust the interface name with `ip -br link`), `sudo chmod 600` it, `sudo netplan apply`.
* Windows (PowerShell as Administrator): run the commands in `config/windows_setup.ps1`. They set 10.10.2.10/24 with gateway 10.10.2.1, open ICMP and TCP 135/445 for the lab scan, and change the agent's manager address to 10.10.3.10.
* Verify from Arch: `ping -c 3 10.10.3.10` (TTL 62) and `sudo traceroute -I -n 10.10.2.10`.

### 4. Sysmon and agent

Follow `config/sysmon-install.md`. Check on Ubuntu: `sudo /var/ossec/bin/agent_control -l` must show `SOC-ENDPOINT-01` Active with IP 10.10.2.10.

### 5. Detection rule (Ubuntu)

```bash
sudo tee -a /var/ossec/etc/rules/local_rules.xml < ~/local_rules_netsentinel.xml
sudo /var/ossec/bin/wazuh-analysisd -t
sudo systemctl restart wazuh-manager
```

(Copy `config/local_rules_netsentinel.xml` to the server first, for example with `scp`.)

## Run the proof of concept

1. Windows: `cmd /c "echo NSRUN=poc-1 ID=1"`
2. Ubuntu: `sudo grep '"id":"100100"' /var/ossec/logs/alerts/alerts.json | tail -1 | cut -c1-420`
3. Capture and test, on Arch (replace `~/netsentinel` if elsewhere):

```bash
sudo dumpcap -q -i h-r1 -f "icmp" -a duration:25 -w ~/netsentinel/captures/01-icmp-traceroute.pcapng &
sleep 2; ping -c 4 10.10.2.10; sudo traceroute -I -n 10.10.2.10; wait

sudo dumpcap -q -i h-r1 -f "host 10.10.2.10" -a duration:30 -w ~/netsentinel/captures/02-nmap-scan.pcapng &
sleep 2; sudo nmap -sS -Pn -p 22,80,135,139,445,3389 10.10.2.10 | tee ~/netsentinel/results/nmap-scan.txt; wait

sudo dumpcap -q -i br-b -f "host 10.10.3.10 and tcp port 1514" -a duration:40 -w ~/netsentinel/captures/03-wazuh-agent-1514.pcapng &
```

then on Windows `Restart-Service WazuhSvc` and a few marker events; finally `wait` and `sudo chown -R $USER ~/netsentinel`.

## Repeat the experiments

Conditions (set by `scripts/cond.sh`, applied to the egress of `r2-b` and `r2-c`):

| Condition | Delay per link | Agent RTT | Loss per direction | `tbf` rate | burst |
|---|---:|---:|---:|---:|---:|
| `base` | 10 ms | about 20 ms | 0% | 100 Mbit/s | 128 kB |
| `mod` | 50 ms | about 100 ms | 2% | 2 Mbit/s | 10 kB |
| `high` | 100 ms | about 200 ms | 5% | 512 kbit/s | 6 kB |

Apply, inspect and remove manually:

```bash
sudo ~/netsentinel/scripts/cond.sh mod
sudo ~/netsentinel/scripts/cond.sh show
sudo ~/netsentinel/scripts/cond.sh clear
```

Run the experiment (Ubuntu once: `iperf3 -s -D`). For each of `base 1`, `mod 1`, `high 1`, `base 2`, `mod 2`, `high 2`, `base 3`, `mod 3`, `high 3`:

```bash
cd ~/netsentinel && ./scripts/run.sh base 1
```

The script applies the condition, measures throughput with iperf3, starts a 33-second capture on `br-b` and prints the PowerShell command to paste on the Windows VM (10 marker events, 1 second apart). It appends one line to `results/net.csv` (iperf3 Mbit/s, mean TCP ACK RTT, retransmissions).

After all nine runs:

```bash
sudo ./scripts/cond.sh clear
# Ubuntu:  sudo grep '"id":"100100"' /var/ossec/logs/alerts/alerts.json > ~/alerts-100100.json
scp anonymous@10.10.3.10:alerts-100100.json ~/netsentinel/results/alerts.json
cd ~/netsentinel && python3 scripts/analyze.py 0
column -s, -t results/runs.csv
column -s, -t results/summary.csv
```

`analyze.py` takes an optional clock-offset correction in seconds as its argument (see below); `0` means none.

### Optional clock-offset correction

1. Arch: `python3 ~/netsentinel/scripts/timeserver.py` (leave running in another terminal).
2. Windows PowerShell, prints the offset (Arch minus Windows) in seconds as `OW`:

```powershell
$u = New-Object System.Net.Sockets.UdpClient
$u.Client.ReceiveTimeout = 2000
$u.Connect('10.10.1.10', 9999)
$offs = @()
1..9 | ForEach-Object {
  $t1 = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0
  [void]$u.Send([byte[]](0), 1)
  $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
  $b = $u.Receive([ref]$ep)
  $t2 = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0
  $s = [double][System.Text.Encoding]::ASCII.GetString($b)
  $offs += ($s - ($t1 + $t2) / 2)
}
($offs | Sort-Object)[4]
```

3. Arch: `~/netsentinel/scripts/ubuntu_offset.sh` prints the offset (Arch minus Ubuntu) as `OU`.
4. Run `python3 scripts/analyze.py <OU minus OW>`.

## Build the report and package

```bash
~/netsentinel/scripts/build_report.sh
~/netsentinel/scripts/package.sh
```

## Results and evidence locations

* Captures: `captures/` (three key captures plus nine run captures).
* Raw data: `results/net.csv`, `results/runs.csv`, `results/summary.csv`, `results/alerts.json` (rule 100100 alerts only).
* Report: `report/`. Screenshots: `screens/`.

## Known limitations

* Namespaces with static routing replaced GNS3/FRR.
* Windows to Wazuh telemetry crosses R2 only; attacker, ICMP and traceroute traffic crosses R1 and R2.
* Detection is measured on a marker process event, not on Nmap or failed logins.
* The TCP 1515 enrolment exchange was not captured on the routed network.
* Absolute detection delay depends on the clock offset between the VMs (see report).

## Cleanup

```bash
sudo ./scripts/cond.sh clear
sudo virsh shutdown win11_soc; sudo virsh shutdown wazuh-server
sudo ./scripts/topo-down.sh
```

(Run `topo-down.sh` only after both VMs are shut off.)

## After a reboot

The routed topology starts automatically (`config/netsentinel-topo.service`). Start the VMs with `sudo virsh start wazuh-server` and `sudo virsh start win11_soc`, wait about 90 seconds, then check `ping -c 2 10.10.3.10` and, on the Wazuh server, `sudo /var/ossec/bin/agent_control -l`.
