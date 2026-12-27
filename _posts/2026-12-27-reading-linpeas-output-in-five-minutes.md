---
lang: en
title: "Reading LinPEAS output in five minutes"
date: 2026-12-27 08:20:00 +0100
categories: [OSCP Notes, Privilege Escalation]
tags: [oscp, linux, privilege-escalation, linpeas]
description: "The order in which to read LinPEAS, three questions to sort each finding, and what can be ignored."
---

## When to use this

After a first shell on a Linux host. LinPEAS prints thousands of lines, and the risk is not the time spent on noise: it is scrolling past the one line that matters.

## Quick commands

```bash
sudo -l
./linpeas.sh -a | tee linpeas.txt
sed -r 's/\x1b\[[0-9;]*m//g' linpeas.txt > clean.txt
grep -iE 'NOPASSWD|env_keep|SETENV' clean.txt
grep -iE 'cap_(setuid|dac_override|dac_read_search|sys_admin)' clean.txt
```

The same checks by hand, useful when no script can be run:

```bash
find / -perm -4000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.d; systemctl list-timers --all
find /etc /opt /usr/local -writable -type f 2>/dev/null
```

## How it works

Do not read from top to bottom. Red on yellow marks what the tool considers a very likely path, so start there and then follow this order:

| Order | Section | What to look for |
|---|---|---|
| 1 | Sudo rights | a command allowed as root, checked on GTFOBins |
| 2 | SUID and SGID files | an unusual binary, or one listed on GTFOBins |
| 3 | Capabilities | `cap_setuid` or `cap_dac_*` on an interpreter |
| 4 | Cron jobs, timers, services | a script run by root that you can write to |
| 5 | Writable files | `/etc/passwd`, unit files, directories in root's `PATH` |
| 6 | Credentials | history files, application configuration, SSH keys |
| 7 | Groups | `docker`, `lxd`, `disk` |
| 8 | Kernel and sudo versions | last resort |

### Three questions for each finding

1. **Do I control it?** Write access to the file, or a sudo right on it.
2. **Does it run as root, or as another useful user?**
3. **Can I trigger it?** Run it, wait for the timer, or wait for a restart.

Three times yes is a path. A single no makes it a secondary lead: write it down and move on.

### What can usually be ignored

- Standard SUID binaries such as `passwd`, `su`, `mount` or `chsh`.
- Default files in `/etc/cron.daily`, when they are not writable.
- "Analyzing … files" sections with nothing under them.
- Package vulnerability lists based on version numbers only: distributions fix bugs without changing the upstream version.
- macOS and cloud sections on a host that is neither.

## Common mistakes

- **Starting with a kernel exploit.** It can crash the machine. Finish with the misconfigurations first.
- **Trusting the colour alone.** Verify by hand before acting.
- **Reading only the static cron list.** `pspy` shows what root really runs, including jobs you cannot read.
- **Ignoring credentials.** A password found in a configuration file and reused for `su` is often the shortest path.

## Detection and mitigation

- Grant sudo on precise commands, never on an editor, an interpreter or a wildcard.
- Audit SUID files and capabilities regularly and compare with a known-good list.
- Scripts run by root must be owned by root, in directories only root can write to.
- Treat membership of `docker`, `lxd` or `disk` as root access.
- A burst of `find` over the whole disk by a service account is a good `auditd` or EDR signal.

## References

- [PEASS-ng (LinPEAS)](https://github.com/peass-ng/PEASS-ng)
- [GTFOBins](https://gtfobins.github.io/)
- [pspy](https://github.com/DominicBreuker/pspy)
