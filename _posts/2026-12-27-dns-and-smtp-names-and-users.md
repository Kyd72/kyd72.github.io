---
lang: en
title: "DNS and SMTP: getting names out of two talkative services"
date: 2026-12-27 12:30:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, dns, smtp, enumeration]
description: "Ask for a zone transfer, read the answers of a mail server, and turn both into targets and user names."
---

## When to use this

When port 53 or 25 is open. Neither usually gives access. They give **names**: machines and applications on one side, accounts on the other.

## Quick commands

DNS: the whole zone first, then the usual records.

```bash
dig axfr corp.local @10.10.10.10
dig any corp.local @10.10.10.10
dig +short -x 10.10.10.10 @10.10.10.10
```

On a domain, find the controllers:

```bash
dig +short srv _ldap._tcp.dc._msdcs.corp.local @10.10.10.10
```

SMTP: the accepted commands, then the accounts.

```bash
nmap -p25 --script smtp-commands 10.10.10.10
smtp-user-enum -M RCPT -U users.txt -D corp.local -t 10.10.10.10
```

## How it works

### The zone transfer

A secondary DNS server copies the zone from the primary one with an `AXFR` request. If the primary answers everyone, a single command gives every name. Refusal is normal. In that case, test names from a list:

```bash
gobuster dns -d corp.local -r 10.10.10.10 -w /usr/share/seclists/Discovery/DNS/subdomains-top1million-5000.txt
```

| Record | What it tells you |
|---|---|
| `A`, `CNAME` | machines and applications: `dev`, `vpn`, `intranet` |
| `TXT` | services in use, sometimes a secret |
| `SRV` | the servers of a domain |
| `MX` | who receives the mail |

Add each name to `/etc/hosts`: a web server may show a different site for each, see [web enumeration](/posts/web-enumeration-before-attacking/).

### Reading a mail server's answers

By hand, always compare with an account that cannot exist:

```text
nc -nvC 10.10.10.10 25
EHLO test.local
MAIL FROM:<test@test.local>
RCPT TO:<nobody-9481@corp.local>
RCPT TO:<admin@corp.local>
QUIT
```

| Code | Meaning |
|---|---|
| 250 | accepted |
| 252 | "I cannot verify, but I will try": proves nothing |
| 550 | unknown user, or refusal: read the text |
| 503 | wrong order of commands |

If the invented account also gets a 250, the server accepts everything and enumeration is worthless. `RCPT TO` is more reliable than `VRFY`, which is often disabled.

It is normal for a server not to ask for a password here: it must receive mail from the whole world **for its own domain**. It becomes a problem when it also accepts mail **for other domains** (open relay).

## Common mistakes

- **Forgetting the server in `dig`.** Without `@10.10.10.10`, you are asking your own resolver.
- **Trying the transfer only on the main domain.** Also try subdomains and the reverse zone.
- **Stopping at UDP.** Zone transfers go through TCP port 53.
- **Using `nc` without `-C`.** SMTP expects lines ending with CRLF.
- **Sending test mail to real people.** Stop at `RCPT TO` unless this is in the scope.

## Detection and mitigation

- Allow zone transfers only to the secondary servers, by address and by key (TSIG).
- Separate internal and public DNS.
- Disable `VRFY` and `EXPN`, slow down clients that send many unknown recipients, and forbid relaying without authentication.
- Alert on `AXFR` requests, and on bursts of 550 codes from the same address.

## References

- [RFC 5936: DNS zone transfer](https://www.rfc-editor.org/rfc/rfc5936)
- [RFC 5321: SMTP](https://www.rfc-editor.org/rfc/rfc5321)
- [MITRE ATT&CK T1590.002: DNS](https://attack.mitre.org/techniques/T1590/002/)
