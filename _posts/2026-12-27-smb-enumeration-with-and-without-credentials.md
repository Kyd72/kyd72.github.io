---
lang: en
title: "SMB enumeration, with and without credentials"
date: 2026-12-27 08:10:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, smb, netexec, enumeration, active-directory]
description: "What to ask an SMB service in which order, from the fingerprint to the shares, without locking accounts."
---

## When to use this

As soon as port 445 or 139 is open. The order below goes from what costs nothing to what can lock an account.

## Quick commands

### 1. Identify the server

```bash
nxc smb $IP
nmap -p139,445 --script smb-protocols,smb2-security-mode,smb-os-discovery $IP
```

Three answers decide what comes next: is it Windows or Samba, is SMBv1 still enabled, and is signing required. The domain name, if there is one, goes into `/etc/hosts`.

### 2. Without credentials

```bash
nxc smb $IP -u '' -p '' --shares
nxc smb $IP -u 'guest' -p '' --shares
smbclient -L //$IP -N
```

A null session (empty user) and the guest account are two different things: one can be refused while the other works, so test both.

Read the password policy **before** trying any password:

```bash
nxc smb $IP -u '' -p '' --pass-pol
rpcclient -U '' -N $IP -c 'getdompwinfo'
```

Then look for user names:

```bash
nxc smb $IP -u 'guest' -p '' --rid-brute
impacket-lookupsid guest@$IP -no-pass
rpcclient -U '' -N $IP -c 'enumdomusers;querydispinfo'
```

### 3. With credentials

Test them on the whole range you are allowed to test, before digging into one machine:

```bash
nxc smb 10.10.10.0/24 -u "$USER" -p "$PASS"
nxc smb $IP -u "$USER" -p "$PASS" --shares
nxc smb $IP -u "$USER" -p "$PASS" --users
nxc smb $IP -u "$USER" -p "$PASS" -M spider_plus
```

`(Pwn3d!)` next to a host means the account is a local administrator there.

## How it works

**RID cycling.** Windows gives each account a number, the RID, in sequence: 500 is the built-in Administrator, 501 is Guest, and accounts created later start at 1000. Even when listing users is refused, the server may still answer "who is number 1104?", which is enough to rebuild the list.

**Descriptions.** `querydispinfo` and `--users` show the description field of each account. It is readable by many users and sometimes holds an initial password.

**Two account databases.** A domain account is checked by the domain controller, a local account by the machine itself. A hash taken from a local SAM database must be used with `--local-auth`:

```bash
nxc smb $IP -u Administrator -H "$NTHASH" --local-auth
```

### Files worth opening first

| File | What to look for |
|---|---|
| `Groups.xml` in SYSVOL | `cpassword`, whose encryption key is public (MS14-025) |
| `unattend.xml`, `sysprep.xml` | the local administrator password |
| `web.config`, `*.ini`, `*.conf` | database connection strings |
| `*.ps1`, `*.bat`, `*.vbs` | credentials written in scripts |
| `*.kdbx`, `id_rsa`, `*.pfx` | password vaults and keys |

## Common mistakes

- **"Protocol negotiation failed" read as "no SMB".** The server may only speak SMBv1, which recent clients disable:

```bash
smbclient -L //$IP -N --option='client min protocol=NT1'
```

- **Forgetting `--local-auth`.** A valid local hash then looks refused.
- **Confusing NetNTLMv2 and the NT hash.** The first is an answer to a challenge captured on the network: it can be cracked or relayed, not replayed. Only the second works in pass-the-hash.
- **Spraying without the policy.** With a threshold of 5, the fifth failure locks the account. Without a known policy, do not guess.
- **`smbclient -U user password`.** The syntax is `-U 'user%password'`.

## Detection and mitigation

- Disable SMBv1, the guest account and anonymous enumeration.
- Require SMB signing: it blocks relaying to that machine.
- Use LAPS, so that one local administrator hash does not open every machine.
- Watch for one source failing on many accounts (events 4625 and 4771), which is what a spray looks like.
- Remove passwords from descriptions, scripts and old `Groups.xml` files.

## References

- [NetExec wiki](https://www.netexec.wiki/)
- [MS14-025: Group Policy Preferences](https://support.microsoft.com/kb/2962486)
