---
lang: en
title: "SNMP: the UDP service that says too much"
date: 2026-12-27 10:10:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, snmp, enumeration, udp]
description: "Find a community string, read users, processes and their arguments, and look at the scripts the agent exposes."
---

## When to use this

When UDP port 161 answers. A TCP scan never shows it, which is why it is so often missed.

## Quick commands

```bash
sudo nmap -sU -p 161 --open -sV 10.10.10.0/24
onesixtyone -c /usr/share/seclists/Discovery/SNMP/snmp.txt 10.10.10.10
snmpbulkwalk -v2c -c public 10.10.10.10 > snmp.txt
grep -iE "passw|secret|token|key" snmp.txt
```

Then the three most useful branches: process arguments, scripts added by the administrator, Windows users.

```bash
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.2.1.25.4.2.1.5
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.4.1.8072.1.3.2
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.4.1.77.1.2.25
```

## How it works

SNMP presents the machine as a tree of numbers, the OIDs. In versions 1 and 2c, the only protection is the community string, a password sent in clear text. `public` is still a common value for read access.

| OID | Content |
|---|---|
| `1.3.6.1.2.1.1` | system, name, contact, location |
| `1.3.6.1.2.1.25.4.2.1.2` | process names |
| `1.3.6.1.2.1.25.4.2.1.5` | process **arguments** |
| `1.3.6.1.2.1.25.6.3.1.2` | installed software |
| `1.3.6.1.2.1.6.13.1.3` | local TCP ports |
| `1.3.6.1.2.1.4.22.1.3` | neighbors seen by ARP |
| `1.3.6.1.4.1.77.1.2.25` | Windows users |
| `1.3.6.1.4.1.8072.1.3.2` | scripts declared with `extend` (Net-SNMP) |

### Why arguments matter

A process started with `--password=...` shows its password to anyone who can read this branch. `snmp-check` gives a clean summary but does not show everything: keep the full walk in a file and search in it.

### The extend scripts

With `extend`, an administrator adds the result of a command to the tree. The answer contains the command, its path and its output. If the community also has **write** access, this same mechanism can run a command on the server: it is a critical finding to report.

### Names instead of numbers

`Unknown Object Identifier` means that the MIB files are missing. Numbers always work. To get the names on Kali:

```bash
sudo apt install snmp-mibs-downloader
sudo download-mibs
sudo sed -i 's/^mibs :/#mibs :/' /etc/snmp/snmp.conf
```

## Common mistakes

- **Stopping at `public`.** Try a list, then the names of the company and the machine.
- **Trusting `open|filtered`.** In UDP, no answer proves nothing. `onesixtyone` decides.
- **A single snapshot.** The process list changes: run the arguments branch again a few times to catch a scheduled task.
- **Forgetting reuse.** A custom community string may also be a password elsewhere.

## Detection and mitigation

- Disable SNMP where it is not used. Elsewhere, move to version 3 with authentication and encryption (`authPriv`).
- If 2c is unavoidable: a long community, read only, restricted to the address of the monitoring server and to the useful branches.
- Never put a password in a command line. Use a protected file or an environment variable.
- Alert on SNMP requests that do not come from the monitoring server, and on series of refused communities.

## References

- [Net-SNMP: snmpd.conf and the extend directive](https://www.net-snmp.org/docs/man/snmpd.conf.html)
- [onesixtyone](https://github.com/trailofbits/onesixtyone)
- [MITRE ATT&CK T1602.001: SNMP (MIB Dump)](https://attack.mitre.org/techniques/T1602/001/)
