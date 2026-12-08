# Addressing plan

| Segment | Network | Node | Interface | Address | Gateway |
|---|---|---|---|---|---|
| Subnet A | 10.10.1.0/24 | Arch host (test workstation) | h-r1 | 10.10.1.10/24 | 10.10.1.1 |
| Subnet A | 10.10.1.0/24 | R1 (netns r1) | r1-h | 10.10.1.1/24 | |
| Transit | 10.10.12.0/30 | R1 | r1-r2 | 10.10.12.1/30 | |
| Transit | 10.10.12.0/30 | R2 (netns r2) | r2-r1 | 10.10.12.2/30 | |
| Subnet B | 10.10.2.0/24 | R2 | r2-b | 10.10.2.1/24 | |
| Subnet B | 10.10.2.0/24 | Windows 11 SOC-ENDPOINT-01 | e1000e NIC on bridge br-b | 10.10.2.10/24 | 10.10.2.1 |
| Subnet C | 10.10.3.0/24 | R2 | r2-c | 10.10.3.1/24 | |
| Subnet C | 10.10.3.0/24 | Ubuntu Wazuh server | virtio NIC on bridge br-c | 10.10.3.10/24 | 10.10.3.1 |

Static routes: R1 sends 10.10.2.0/24 and 10.10.3.0/24 to 10.10.12.2. R2 sends 10.10.1.0/24 to 10.10.12.1. The Arch host sends 10.10.2.0/24, 10.10.3.0/24 and 10.10.12.0/30 to 10.10.1.1.

Ports: TCP 1514 (agent events), TCP 1515 (agent enrolment), TCP 443 (dashboard), TCP 5201 (iperf3), TCP 135 and 445 (Nmap targets on the endpoint).
