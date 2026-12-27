---
lang: en
title: "BadSuccessor: dMSA before and after the patch"
date: 2026-12-27 14:30:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, dmsa, windows-server-2025]
description: "A right on a single organizational unit was enough to inherit an administrator's privileges. What CVE-2025-53779 fixes, and what to check."
---

## When to use this

When a domain has **at least one controller on Windows Server 2025**. This note explains how to recognize the exposure and fix it.

## Quick commands

Who can create this kind of account, and where?

```bash
nxc ldap 10.10.10.10 -u user -p 'password' -M badsuccessor
```

Which versions run on the controllers, and what are the latest updates on this one?

```powershell
Get-ADDomainController -Filter * | Select-Object Name, OperatingSystem, OperatingSystemVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 5
```

## How it works

A *delegated Managed Service Account* (dMSA) replaces an old service account without interruption. During migration, it receives the rights of the account it succeeds. Two attributes describe this link on the new account:

| Attribute | Role |
|---|---|
| `msDS-ManagedAccountPrecededByLink` | which account it replaces |
| `msDS-DelegatedMSAState` | migration status, `2` means finished |

### The flaw

Before the patch, the controller believed these two attributes without checking anything on the replaced account. Someone who could create an object in **one** organizational unit could create a dMSA, write that it succeeded an administrator, then request a ticket. The controller put the administrator's groups in it.

No right on the administrator was needed, and no group membership changed. This made it hard to see.

### What the patch changes

Microsoft fixed this behavior in August 2025 (**CVE-2025-53779**). The controller now checks that the link exists **in both directions**: the replaced account must also designate the dMSA. Creating an object in an organizational unit is therefore no longer enough.

What remains is no longer a vulnerability but a matter of rights: whoever can already write to the target account can still establish the link. This is one more reason to look at [permissions](/posts/abusing-active-directory-permissions/).

### What to write in the report

| Situation | Finding |
|---|---|
| no 2025 controller | not exposed, prepare the rights before migrating |
| 2025 not updated, creation right for a standard account | critical |
| 2025 updated, same right | excessive delegation, to be reduced |

## Common mistakes

- **Trusting the module alone.** It lists rights. It does not say whether the controller is up to date.
- **Checking only one controller.** All 2025 controllers must be updated.
- **Copying a CVE number from an article.** Some guides give a wrong one. Check with the vendor.

## Detection and mitigation

- Install the August 2025 update, or a later one, on every Windows Server 2025 controller.
- Review who can create objects in organizational units: support teams often have more rights than necessary.
- Audit the creation of `msDS-DelegatedManagedServiceAccount` objects (event **5137**) and changes to `msDS-ManagedAccountPrecededByLink` (event **5136**).
- Look for existing dMSAs whose replaced account is privileged.

## References

- [CVE-2025-53779 (Microsoft)](https://msrc.microsoft.com/update-guide/vulnerability/CVE-2025-53779)
- [BadSuccessor (Akamai)](https://www.akamai.com/blog/security-research/abusing-dmsa-for-privilege-escalation-in-active-directory)
- [Delegated Managed Service Accounts (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview)
