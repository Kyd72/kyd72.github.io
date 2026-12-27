---
lang: en
title: "Kerberos errors and what they really mean"
date: 2026-12-27 08:40:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, kerberos, troubleshooting]
description: "Clock, names, realm, tickets: why a correct Kerberos command fails, and how to fix each cause."
---

## When to use this

When a command that should work returns a `KRB_` or `KDC_` error. These codes are clues: most of them point to the clock, a name or the ticket, not to the technique.

## Quick commands

Before any Kerberos tool, set the name resolution and read the clock of the domain controller:

```bash
export DC=10.10.10.5
echo "$DC dc01.corp.local corp.local dc01" | sudo tee -a /etc/hosts
sudo ntpdate -q $DC
```

Then get a ticket, check it and use it:

```bash
impacket-getTGT corp.local/user:'password' -dc-ip $DC
export KRB5CCNAME=$PWD/user.ccache
klist
impacket-smbclient -k -no-pass corp.local/user@dc01.corp.local
```

## What each error means

| Error | Likely cause | What to do |
|---|---|---|
| `KRB_AP_ERR_SKEW` | more than 5 minutes between the two clocks | align the clock, or use `faketime` |
| `KDC_ERR_S_PRINCIPAL_UNKNOWN` | the service name (SPN) does not exist, or an IP was used | use the full host name, read the exact SPN |
| `KDC_ERR_C_PRINCIPAL_UNKNOWN` | the user does not exist in this realm | check the user name and the domain |
| `KDC_ERR_PREAUTH_FAILED` | wrong password or hash | the credentials are the problem, not Kerberos |
| `KDC_ERR_CLIENT_REVOKED` | the account is disabled or locked | stop, and check the lockout policy |
| `KDC_ERR_ETYPE_NOSUPP` | encryption type refused, often RC4 | use an AES key or the password |
| `KRB_AP_ERR_MODIFIED` | the ticket was encrypted for another account | check which account owns the SPN, and DNS |

## How it works

**The clock.** Kerberos rejects a request that is more than five minutes off, to prevent replays. `ntpdate` fixes it, but a virtual machine often synchronizes back with its host a few seconds later. `faketime` sets the time for one command only:

```bash
faketime '2026-01-15 13:33:50' impacket-getTGT corp.local/user:'password' -dc-ip $DC
```

**Names, not addresses.** A ticket is issued for a service on a named host. With `-k`, target `dc01.corp.local`, never the IP. If the port is forwarded through a tunnel, map that name to `127.0.0.1` in `/etc/hosts`.

**The realm.** By convention it is written in upper case in `/etc/krb5.conf`, and tools based on MIT Kerberos are case-sensitive about it:

```ini
[libdefaults]
    default_realm = CORP.LOCAL
[realms]
    CORP.LOCAL = {
        kdc = dc01.corp.local
    }
[domain_realm]
    .corp.local = CORP.LOCAL
    corp.local = CORP.LOCAL
```

**The ticket cache.** `KRB5CCNAME` tells the tools which ticket to use. `-k -no-pass` means "use only that ticket". If `klist` shows nothing, the variable or the path is wrong.

**The SPN.** It must match what is registered, with or without the port. Read it, do not guess it:

```bash
impacket-GetUserSPNs corp.local/user:'password' -dc-ip $DC
```

**Groups are inside the ticket.** After joining a group, an existing ticket does not know about it. Request a new one.

## Common mistakes

- Changing technique after an error that only concerns the clock.
- Running the command again without `-debug`, when Impacket would print the server time and the exact step that fails.
- Testing an account as a domain account when it is local to one machine.
- Repeating `KDC_ERR_PREAUTH_FAILED` until the account is locked.

## Detection and mitigation

- Event 4771 (pre-authentication failed) repeated on many accounts from one source points to a password spray.
- Event 4769 with RC4 encryption (`0x17`), in a domain where AES is the norm, deserves a look.
- Keep every machine on the domain time source: skew also breaks legitimate logins and the timeline of an investigation.

## References

- [RFC 4120: Kerberos V5](https://www.rfc-editor.org/rfc/rfc4120)
- [Event 4771 (Microsoft)](https://learn.microsoft.com/windows/security/threat-protection/auditing/event-4771)
- [Impacket](https://github.com/fortra/impacket)
