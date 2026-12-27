---
lang: en
title: "WinRM, RDP and SSH: using the credentials you found"
date: 2026-12-27 12:40:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, winrm, rdp, ssh, lateral-movement]
description: "A valid password is not an access right. Which service accepts a hash, and why the same account works on one port only."
---

## When to use this

As soon as you have a password, a hash, a ticket or a key. The question is no longer "is it valid?" but "where does it open a session?".

## Quick commands

Test one account everywhere:

```bash
nxc winrm 10.10.10.0/24 -u user -p 'password' --continue-on-success
nxc rdp 10.10.10.0/24 -u user -p 'password' --continue-on-success
nxc ssh 10.10.10.0/24 -u user -p 'password' --continue-on-success
```

Then open the session. WinRM (5985, 5986):

```bash
evil-winrm -i 10.10.10.10 -u user -p 'password'
evil-winrm -i 10.10.10.10 -u admin -H <NT_HASH>
KRB5CCNAME=user.ccache evil-winrm -i srv01.corp.local -r CORP.LOCAL
```

RDP (3389):

```bash
xfreerdp3 /v:10.10.10.10 /d:corp.local /u:user /p:'password' /cert:ignore +clipboard
xfreerdp3 /v:10.10.10.10 /u:admin /pth:<NT_HASH> /cert:ignore
```

SSH (22):

```bash
chmod 600 id_ed25519
ssh -i id_ed25519 -o IdentitiesOnly=yes user@10.10.10.10
ssh -v user@10.10.10.10
```

## How it works

| | WinRM | RDP | SSH |
|---|---|---|---|
| Who may enter | Administrators, Remote Management Users | Administrators, Remote Desktop Users | depends on `sshd_config` |
| Password | yes | yes | if allowed |
| NT hash | yes | only in *Restricted Admin* mode | no |
| Kerberos ticket | yes | yes | if configured |
| Key | client certificate | no | yes |

### Reading the NetExec result

- `[+]` alone: the password is right, **but** this account may not be allowed to enter here.
- `[+]` with `(Pwn3d!)`: a session can be opened.
- `[-]`: refusal. Before giving up, try the local account (`--local-auth`) and the other services.

An account that is refused in WinRM can be perfectly valid in SMB or LDAP. Note each result, service by service.

### Why a hash is refused in RDP

RDP normally sends the password to the remote machine, and a hash cannot replace it. *Restricted Admin* mode avoids this sending, and so accepts a hash, for administrators only. `0` means active, a missing value means inactive:

```bat
reg query "HKLM\System\CurrentControlSet\Control\Lsa" /v DisableRestrictedAdmin
```

Turning it on for a test weakens the machine: only with the client's agreement, and restore it afterward.

### The double hop

In a WinRM session, access to another server fails with "access denied", although the account has the right. Your password is not on this machine, so it cannot present it further on. Provide the credentials again in the command, or go to the second server directly.

## Common mistakes

- **Testing a password on the whole network without looking at the lockout threshold.** See [SMB enumeration](/posts/smb-enumeration-with-and-without-credentials/).
- **An SSH key with permissions that are too open.** SSH ignores it. Hence `chmod 600`.
- **"Too many authentication failures".** Your SSH agent offers all your keys. `IdentitiesOnly=yes` solves this.
- **Disconnecting a user in RDP.** On a workstation, only one session is active. Look at who is connected first.
- **An IP address with Kerberos.** The ticket needs the full name.

## Detection and mitigation

- Restrict these ports to administration machines, and never expose RDP or WinRM to the internet.
- Require network level authentication in RDP, multi-factor authentication for administrators, and keys rather than passwords in SSH.
- Use LAPS, so that one local password does not open every machine.
- Follow event 4624 (type 3 for WinRM, type 10 for RDP) and 4625 in bursts, especially one account trying many machines.

## References

- [evil-winrm](https://github.com/Hackplayers/evil-winrm)
- [Restricted Admin and Remote Credential Guard (Microsoft)](https://learn.microsoft.com/windows/security/identity-protection/remote-credential-guard)
- [The double hop in PowerShell (Microsoft)](https://learn.microsoft.com/powershell/scripting/security/remoting/ps-remoting-second-hop)
- [MITRE ATT&CK T1021: Remote Services](https://attack.mitre.org/techniques/T1021/)
