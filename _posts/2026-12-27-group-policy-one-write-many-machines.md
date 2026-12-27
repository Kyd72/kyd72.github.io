---
lang: en
title: "Group Policy: one write, many machines"
date: 2026-12-27 14:20:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, gpo, privilege-escalation]
description: "Check where a policy applies before touching it, limit the effect to one machine, and understand why a new admin still gets refused."
---

## When to use this

When BloodHound shows `GenericAll`, `GenericWrite`, `WriteDacl` or `WriteOwner` from your account to a **GPO**.

## Quick commands

Which policies can I write, and where are they linked?

```bash
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' get writable --otype gpo
ldapsearch -x -LLL -H ldap://dc01.corp.local -D 'user@corp.local' -W -b "DC=corp,DC=local" \
  "(gPLink=*<GPO_GUID>*)" distinguishedName
```

## How it works

A policy is made of two parts: an object in the directory, and files in the `SYSVOL` share. Machines read it regularly and apply what it contains, **as SYSTEM** for computer settings.

Two conditions are needed: being able to write, and the policy being linked to something useful.

| Linked to | Effect |
|---|---|
| `OU=Domain Controllers` | the whole domain |
| a server or workstation unit | these machines |
| the domain | **every** machine |
| nothing | nothing |

### Before touching anything

This is one of the most dangerous techniques in a real network: an error is copied to every machine. In an assignment, get written approval, and choose the least linked policy. Save its files:

```bash
smbclient //dc01.corp.local/SYSVOL -U 'corp.local/user' \
  -c 'prompt OFF; recurse ON; cd corp.local\Policies\{<GPO_GUID>}; mget *'
```

### A test limited to one machine

An immediate task runs at the next refresh. The filter restricts it to a single machine:

```bash
python3 pygpoabuse.py corp.local/user:'password' -gpo-id <GPO_GUID> -dc-ip 10.10.10.10 \
  -taskname 'pentest-check' -command 'whoami > C:\Windows\Temp\proof.txt' \
  -filter-enabled -target-dns-name srv01.corp.local
```

Machines refresh every 90 minutes, with a random delay of up to 30, and controllers every 5 minutes. With access to the target:

```bat
gpupdate /force
gpresult /r /scope computer
```

Without the `-command` option, this tool creates a local administrator with a **public** default password. Always specify the command. When the task has run, repeat the call with `--cleanup` instead of the task options, then compare with your copy.

### "I am an administrator, but access is denied"

If you use the policy to add your account to the local administrators, your open session does not change. Windows builds the list of groups at logon.

```bat
whoami /groups | findstr /i "S-1-5-32-544 Mandatory"
```

| Result | What to do |
|---|---|
| no `S-1-5-32-544` | open a new session |
| `S-1-5-32-544` for deny only, *Medium* level | UAC limits the session: go through a remote session, or a task as SYSTEM |
| *High* level | you have full rights, look elsewhere |

## Common mistakes

- **Targeting a policy without checking its links.** At best nothing happens, at worst everything does.
- **Relaunching the tool after an error.** The version number and the files may no longer match. Check the content of `SYSVOL` first.
- **Removing the task and forgetting the policy.** It will come back at the next refresh. Restore the files and the attributes.

## Detection and mitigation

- Limit who can modify policies, especially those linked to the domain and to controllers. Review these rights with BloodHound.
- Event **5136** on objects of type `groupPolicyContainer`, and any change in `SYSVOL` outside a maintenance window.
- Save policies regularly, and compare them automatically with the approved version.
- On machines, watch for new scheduled tasks (4698), in particular those that delete themselves.

## References

- [pyGPOAbuse](https://github.com/Hackndo/pyGPOAbuse)
- [Group Policy processing (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing)
- [MITRE ATT&CK T1484.001: Group Policy Modification](https://attack.mitre.org/techniques/T1484/001/)
