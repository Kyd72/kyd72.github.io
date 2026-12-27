---
lang: en
title: "Port scanning without missing a service"
date: 2026-12-27 08:00:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, nmap, rustscan, enumeration]
description: "A two-pass TCP scan, the UDP ports worth checking, and the settings that make a fast scan miss ports."
---

## When to use this

At the very start, on every host. A port missed here is a service you never look at, and the time lost later is far greater than the few minutes saved.

## Quick commands

Find every open TCP port first, then run scripts and version detection on those ports only:

```bash
export IP=10.10.10.10
nmap -p- --min-rate 2000 -Pn -n --open $IP -oN ports.txt
PORTS=$(grep -oP '^\d+(?=/tcp)' ports.txt | paste -sd,)
nmap -p "$PORTS" -sC -sV -Pn $IP -oA tcp
```

The same idea in one command with RustScan. Everything after `--` is passed to Nmap:

```bash
rustscan -b 500 -t 2000 -a $IP -- -sC -sV -Pn -oN tcp.txt
```

UDP, in a second terminal while you read the TCP results:

```bash
sudo nmap -sU --top-ports 50 -Pn $IP -oN udp.txt
sudo nmap -sU -sV -p 53,69,123,161,500 -Pn $IP -oN udp-services.txt
```

## How it works

Nmap's version detection and scripts are slow, so running them on 65,535 ports wastes time. Splitting the work keeps the full coverage and reserves the slow part for ports that answer.

UDP is different: an open port often stays silent, so Nmap has to wait and retry. That is why a full UDP scan is rarely worth it and a short list is.

| UDP port | Service | Why it matters |
|---|---|---|
| 53 | DNS | zone transfer, host names |
| 69 | TFTP | files readable without authentication |
| 123 | NTP | the clock, useful for Kerberos |
| 161 | SNMP | processes, users, sometimes passwords in arguments |
| 500 | IKE | an IPsec VPN endpoint |

The TTL of a reply gives a first hint on the system: around 64 for Linux, around 128 for Windows, minus one per hop crossed. Two services on the same address with different TTLs suggest that one of them is forwarded to another machine.

### When a firewall filters by source port

Some old rules let traffic through when it comes from port 53, assuming it is DNS. It is quick to test on a filtered port:

```bash
sudo nmap -sS -Pn -n -p 50000 --source-port 53 $IP
ncat -nv --source-port 53 $IP 50000
```

## Common mistakes

- **Too fast.** A large batch and a short timeout miss ports on a slow link. With RustScan, lower `-b` and raise `-t`; with Nmap, lower `--min-rate`. If a result looks thin, scan again slowly before moving on.
- **No `-Pn`.** A host that ignores ping is reported as down and skipped.
- **Forgetting UDP.** SNMP alone justifies the second scan.
- **`-oN` before the `--` in RustScan.** It is an Nmap option, so it goes after.

## Detection and mitigation

- A full port scan is noisy: one source reaching hundreds of ports in seconds is a simple and reliable firewall or IDS rule.
- Filter on connection state, never on source port alone.
- Close or restrict SNMP, and use SNMPv3 where it is needed.

## References

- [Nmap reference guide](https://nmap.org/book/man.html)
- [RustScan](https://github.com/bee-san/RustScan)
