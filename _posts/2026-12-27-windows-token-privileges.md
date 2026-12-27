---
lang: en
title: "Windows token privileges: reading whoami /priv"
date: 2026-12-27 10:50:00 +0100
categories: [OSCP Notes, Privilege Escalation]
tags: [oscp, windows, privilege-escalation, tokens]
description: "Which privileges lead to SYSTEM, why Disabled does not mean unavailable, and what to do when SeImpersonate is missing."
---

## When to use this

As soon as you have a Windows shell, before any automated tool. It takes one second, and on a web or database service account it is often the whole answer.

## Quick commands

```bat
whoami /priv
whoami /groups
systeminfo | findstr /B /C:"OS Name" /C:"OS Version"
```

## How it works

A token follows each process and lists its privileges. `Disabled` means that the process has the privilege but has not switched it on. The program that needs it does that itself. What counts is **whether the line is there**.

| Privilege | What it allows | Path |
|---|---|---|
| `SeImpersonatePrivilege` | act as a client that connects to you | get SYSTEM to connect |
| `SeAssignPrimaryTokenPrivilege` | start a process with another token | same tools |
| `SeBackupPrivilege` | read any file | `SAM`, `SYSTEM`, `NTDS.dit` |
| `SeRestorePrivilege` | write any file or key | replace what a service runs |
| `SeTakeOwnershipPrivilege` | become the owner of an object | then grant yourself the rights |
| `SeDebugPrivilege` | open any process | LSASS memory, SYSTEM token |
| `SeLoadDriverPrivilege` | load a driver | vulnerable signed driver, often blocked today |
| `SeManageVolumePrivilege` | manage a volume | write access to the system disk |

`SeChangeNotifyPrivilege`, `SeShutdownPrivilege`, `SeUndockPrivilege`, `SeTimeZonePrivilege` and `SeIncreaseWorkingSetPrivilege` are present everywhere and lead nowhere.

### SeImpersonate

Service accounts have it by default (IIS, SQL Server), because they act on behalf of their clients. The "Potato" family makes a SYSTEM component connect to a local pipe, then takes its identity:

```bat
GodPotato-NET4.exe -cmd "cmd /c whoami"
PrintSpoofer64.exe -i -c cmd
```

The tools differ in the component they use. PrintSpoofer needs the print spooler. GodPotato uses DCOM and covers a wide range of versions. If one fails, read its message, then try another before giving up.

### SeBackup

```bat
reg save hklm\sam C:\Users\Public\sam.save
reg save hklm\system C:\Users\Public\system.save
robocopy /b C:\Users\Administrator\Desktop C:\Users\Public\copy notes.txt
```

Read the hives with [the method for SAM](/posts/where-windows-keeps-credentials/). On a domain controller, the target is `NTDS.dit`, which is locked: go through a shadow copy (`diskshadow`).

### SeTakeOwnership

```bat
sc.exe qc VulnSvc
takeown /f "C:\Program Files\Vendor\service.exe"
icacls "C:\Program Files\Vendor\service.exe" /save C:\Users\Public\acl.txt
icacls "C:\Program Files\Vendor\service.exe" /grant %USERNAME%:F
```

Save the permissions first, as here, to be able to restore them. The rest is the same as for [a modifiable service binary](/posts/windows-service-misconfigurations/).

### SeImpersonate is missing from a service account

The service was probably started with a reduced token. The full token still exists in the logon session, and a scheduled task or a connection to a local pipe can bring it back. The FullPowers tool automates the scheduled task method.

## Common mistakes

- **An administrator with few privileges.** UAC gives a filtered token. Here the privileges are absent, not disabled: you need an elevated session.
- **The wrong payload.** A program run by the service manager must answer as a service, or it is stopped after 30 seconds.
- **32-bit shell on 64-bit Windows.** Several tools fail. Start again from `C:\Windows\Sysnative\cmd.exe`.
- **Attacking LSASS first.** It is the noisiest path. With `SeDebug`, consider the registry before.

## Detection and mitigation

- Run services with virtual accounts, and remove unnecessary privileges with `sc.exe privs`.
- Disable the print spooler on servers that do not print, domain controllers first.
- Limit the `Backup Operators` and `Server Operators` groups: they are worth an administrator.
- Alert on `w3wp.exe` or `sqlservr.exe` starting a shell, on event 4672 for unexpected accounts, and on named pipes with unusual names (Sysmon 17 and 18).

## References

- [Privilege constants (Microsoft)](https://learn.microsoft.com/windows/win32/secauthz/privilege-constants)
- [PrintSpoofer](https://github.com/itm4n/PrintSpoofer) and [FullPowers](https://github.com/itm4n/FullPowers)
- [MITRE ATT&CK T1134: Access Token Manipulation](https://attack.mitre.org/techniques/T1134/)
