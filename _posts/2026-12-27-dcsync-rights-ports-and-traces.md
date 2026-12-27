---
lang: en
title: "DCSync: the rights, the ports and the traces"
date: 2026-12-27 14:00:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, dcsync, credentials]
description: "Why being an administrator is not required, what to open through a pivot, and the event that gives it away."
---

## When to use this

When an account holds replication rights on the domain, or a right to give them to itself. BloodHound shows it with a `DCSync` or `WriteDacl` edge toward the domain object.

## Quick commands

Ask for one account at a time. With a password, a hash, or a ticket:

```bash
impacket-secretsdump -just-dc-user krbtgt corp.local/user:'password'@dc01.corp.local
impacket-secretsdump -just-dc-user krbtgt -hashes :<NT_HASH> corp.local/user@dc01.corp.local
KRB5CCNAME=user.ccache impacket-secretsdump -k -no-pass -just-dc-user krbtgt dc01.corp.local
```

## How it works

Domain controllers copy their data to each other. DCSync makes the same request with an ordinary account. Nothing runs on the controller, and no file is read: the controller **answers a legitimate request**.

### The rights

Two are needed on the domain object:

- *Replicating Directory Changes*;
- *Replicating Directory Changes All*, which adds the secrets.

Administrators, Domain Admins, Enterprise Admins and controllers have them. A synchronization account, for example toward the cloud, often has them too: it deserves the same protection as an administrator.

With `WriteDacl` on the domain, give yourself both, then remove them:

```bash
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' add dcsync user
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' remove dcsync user
```

### The ports

| Port | Role |
|---|---|
| 445 | first connection (service, remote registry) |
| 135 | tells which port to use next |
| 49152 to 65535 | the replication itself |

This is why the dump often fails through a tunnel that only forwards 445. [Ligolo-ng](/posts/pivoting-with-ligolo-ng/) handles all three cases.

### What to ask for

| Account | Why |
|---|---|
| `krbtgt` | proves control of the domain |
| `administrator` | direct access |
| everything | only if password analysis is planned |

A full dump holds the secrets of every employee. Encrypt it, and destroy it at the end.

## Common mistakes

- **`-just-dc` when only one account is needed.** It is slower, more visible, and you become responsible for the data.
- **`ERROR_DS_DRA_BAD_DN`.** The name was not found: add the domain, `CORP/krbtgt`.
- **`rpc_s_access_denied`.** The right is missing, or has not yet reached this controller. Check on which one it was added.
- **Forgetting old rights.** Rights given during a test remain after a password change.

## Detection and mitigation

- List the accounts with these two rights, and justify each one. It is one of the most profitable checks in a domain.
- Event **4662** on a controller, with the identifiers `1131f6aa-9c07-11d1-f79f-00c04fc2dcd2` and `1131f6ad-9c07-11d1-f79f-00c04fc2dcd2`, coming from an account that is not a controller. Directory access auditing must be enabled.
- On the network, a replication request (DRSUAPI) from an address that is not a controller is almost always an attack.
- After an incident, reset `krbtgt` twice, see [forged tickets](/posts/golden-and-silver-tickets/).

## References

- [Replication rights (Microsoft)](https://learn.microsoft.com/windows/win32/adschema/r-ds-replication-get-changes-all)
- [MITRE ATT&CK T1003.006: DCSync](https://attack.mitre.org/techniques/T1003/006/)
