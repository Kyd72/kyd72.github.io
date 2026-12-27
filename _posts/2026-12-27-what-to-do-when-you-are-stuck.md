---
lang: en
title: "What to do when you are stuck"
date: 2026-12-27 14:40:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, methodology, enumeration]
description: "A short method for getting moving again: what I have, what I have not looked at, and which note to open."
---

## When to use this

When nothing has moved for an hour. Being stuck rarely comes from a missing exploit. Most often, a piece of information was seen and not used, or a place was never looked at.

## Quick commands

No command here, but a table to keep from the start. One line per item found:

```text
| Item | Where found | Tested on | Result |
|------|-------------|-----------|--------|
| user / password | web.config | smb, winrm, mssql | smb only |
```

An empty box in "Tested on" is your next action.

## How it works

### Start from what you have

| I have | Next | Note |
|---|---|---|
| an address | all TCP ports, then the main UDP ports | [Port scanning](/posts/port-scanning-without-missing-a-service/) |
| a website | names, folders, source code, parameters | [Web enumeration](/posts/web-enumeration-before-attacking/) |
| a field that reacts strangely | database, system, template | [SQL](/posts/sql-injection-by-hand/), [commands](/posts/command-injection-from-a-form-to-the-shell/), [SSTI](/posts/ssti-when-the-template-calculates/) |
| a file read | configuration files, then keys | [File inclusion](/posts/file-inclusion-from-reading-to-execution/) |
| user names | accounts without pre-authentication, careful password test | [Roasting](/posts/kerberoasting-and-as-rep-roasting/) |
| a password | **every** service, **every** machine | [WinRM, RDP, SSH](/posts/winrm-rdp-and-ssh-using-what-you-found/) |
| a hash | is it an NT hash, or a response to crack? | [Cracking](/posts/cracking-hashes-and-protected-files/) |
| a Linux shell | `sudo -l`, SUID, tasks, groups | [Sudo and SUID](/posts/sudo-and-suid-on-linux/) |
| a Windows shell | `whoami /priv`, services, credentials | [Privileges](/posts/windows-token-privileges/) |
| a domain account | BloodHound, then permissions, delegation, certificates | [Permissions](/posts/abusing-active-directory-permissions/) |
| a machine with two networks | a tunnel, then start again from the first line | [Ligolo-ng](/posts/pivoting-with-ligolo-ng/) |

### The five questions

1. **Have I scanned all the ports?** All 65,535, and UDP.
2. **Have I tried each password everywhere?** Including as a local account, and for another user.
3. **Have I used the names I found?** In `/etc/hosts`, in user lists, as passwords.
4. **Have I read, or only launched a tool?** Reopen the outputs. The answer is often already there.
5. **Have I done it again with my new rights?** Each new account sees other shares, other pages, another domain.

### Limit the time

Give a lead thirty minutes. At the end, write in one line what you tried and why it failed, then change. If an exploit needs to be modified for the third time, it is probably not the right path.

Before leaving a lead, check that the failure really comes from the target: address, port, architecture, firewall, clock.

## Common mistakes

- **Launching a second tool that does the same thing.** Change the question, not the tool.
- **Looking for a complicated path.** A reused password comes before a memory exploit.
- **Not taking notes.** Without a trace, you try the same thing three times.
- **Ignoring an unknown port.** Connect to it by hand: it is rarely there by chance.

## Detection and mitigation

This table can be read from the defender's side. What gets an attacker moving again is almost always one of these four points:

- a password used in two places;
- an account with more rights than necessary;
- a forgotten service, on a port that nobody watches;
- a flat network, where one machine leads to all the others.

Fixing these four points often does more than one more tool.

## References

- [MITRE ATT&CK: tactics](https://attack.mitre.org/tactics/enterprise/)
- [OWASP Web Security Testing Guide](https://owasp.org/www-project-web-security-testing-guide/)
