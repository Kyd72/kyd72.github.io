---
lang: en
title: "Cracking hashes and protected files"
date: 2026-12-27 09:40:00 +0100
categories: [OSCP Notes, Passwords]
tags: [oscp, passwords, hashcat, john]
description: "Identify the hash, pick the right mode, extract one from a protected file, and spray without locking accounts."
---

## When to use this

When you hold a hash, a protected file or a list of accounts. Cracking happens on your machine and makes no noise. Trying passwords on a service does, and can lock accounts: keep it for second.

## Quick commands

Identify, then crack:

```bash
hashid -m hash.txt
hashcat --identify hash.txt
```

```bash
hashcat -m 1000 hashes.txt /usr/share/wordlists/rockyou.txt
hashcat -m 1000 hashes.txt /usr/share/wordlists/rockyou.txt -r /usr/share/hashcat/rules/best64.rule
hashcat -m 1000 hashes.txt --show
```

A protected file: turn it into a hash first.

```bash
ssh2john id_rsa > ssh.hash
zip2john archive.zip > zip.hash
keepass2john vault.kdbx > keepass.hash
office2john report.docx > office.hash
pdf2john protected.pdf > pdf.hash
john --wordlist=/usr/share/wordlists/rockyou.txt ssh.hash
john --show ssh.hash
```

## How it works

### The most useful Hashcat modes

| Mode | Hash | Where it comes from |
|---|---|---|
| 1000 | NT | SAM, NTDS |
| 5600 | NetNTLMv2 | Responder, coerced authentication |
| 13100 | Kerberos TGS, RC4 | Kerberoasting |
| 18200 | Kerberos AS-REP, RC4 | AS-REP roasting |
| 2100 | Cached domain logon (DCC2) | `SECURITY` hive |
| 1800 | sha512crypt, `$6$` | `/etc/shadow` |
| 500 | md5crypt, `$1$` | older Linux, network devices |
| 3200 | bcrypt, `$2a$`, `$2b$`, `$2y$` | web applications |
| 13400 | KeePass | `.kdbx` |

A hash that starts with `$y$` is yescrypt, the default on recent Debian and Ubuntu. John reads it with `--format=crypt`.

### Fast and slow hashes

An NT hash is computed billions of times per second on a graphics card, bcrypt only thousands. On a fast hash, use a large list and rules. On a slow one, a short and well-chosen list is worth more than a full `rockyou`.

Words from the target make a good short list:

```bash
cewl -d 2 -m 5 --with-numbers -w words.txt http://corp.local/
hashcat --stdout words.txt -r /usr/share/hashcat/rules/best64.rule | sort -u > candidates.txt
```

### NT hash or NetNTLMv2?

They look alike in notes and are not used the same way. An **NT hash** can be used directly to log in (pass-the-hash). A **NetNTLMv2** response only answers one challenge: you can crack it or relay it, not reuse it.

### Trying passwords on a service

Read the lockout policy first, then test one password on all accounts, never the reverse:

```bash
nxc smb 10.10.10.10 -u user -p 'password' --pass-pol
nxc smb 10.10.10.10 -u users.txt -p 'Winter2026!' --continue-on-success
nxc ssh 10.10.10.20 -u users.txt -p passwords.txt --no-bruteforce --continue-on-success
```

With `--no-bruteforce`, line 1 of the first file goes with line 1 of the second: ideal to check pairs you already have.

## Common mistakes

- **Forcing a format on an SSH key.** `ssh2john` produces its own format: let John detect it.
- **Forgetting previous results.** Hashcat skips a hash already cracked. Use `--show`.
- **Keeping the user name in the file.** Add `--username`, or keep only the hash.
- **Spraying without knowing the counter.** If the policy locks at five attempts, stay well under, and wait for the full reset window.
- **Not trying the password elsewhere.** A cracked password is tested on every account and every service, once.

## Detection and mitigation

- Require long passwords and check them against known leaked lists. Length counts more than symbols.
- Store application passwords with Argon2id or bcrypt, never with MD5 or SHA-1 alone.
- Use MFA on exposed access, and a password manager for service accounts.
- Alert on one source failing on many accounts: events 4625 and 4771 on Windows, `sshd` failures on Linux.

## References

- [Hashcat: example hashes](https://hashcat.net/wiki/doku.php?id=example_hashes)
- [John the Ripper](https://www.openwall.com/john/)
- [MITRE ATT&CK T1110: Brute Force](https://attack.mitre.org/techniques/T1110/)
