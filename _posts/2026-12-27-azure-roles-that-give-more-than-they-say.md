---
lang: en
title: "Azure: roles that give more than they say"
date: 2026-12-27 16:00:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, rbac, privilege-escalation]
description: "Contributor cannot grant rights, but it runs commands on machines and reads storage keys. The indirect paths to look for."
---

## When to use this

When you know your roles, see [two permission systems](/posts/azure-two-permission-systems/), and none of them is *Owner*. The question becomes: which one leads there anyway?

## Quick commands

Read what a role really contains, then the roles created by the company:

```bash
az role definition list --name 'Virtual Machine Contributor' --query '[].permissions[].{actions:actions, data:dataActions}'
az role definition list --custom-role-only true --query '[].{name:roleName, actions:permissions[].actions}'
```

## How it works

| Role | What people think | What it also allows |
|---|---|---|
| Contributor | "everything except rights" | commands on machines, storage keys, code of functions |
| Virtual Machine Contributor | "restarts machines" | commands **as administrator** on them |
| User Access Administrator | "manages access" | makes itself Owner |
| Key Vault Contributor | "manages the vault, not its content" | in the old model, gives itself access to the content |
| Automation Contributor | "manages scripts" | runs a script with the automation account's identity |

A role separates *actions* (managing the resource) and *data actions* (reading its content). The trap is in actions that **give a key**: reading a storage account's keys is an "action", and opens all its data.

### From Contributor to a stronger identity

1. Find a machine or a function that has a managed identity.
2. Run a harmless command there:

```bash
az vm run-command invoke --resource-group <GROUP> --name <VM> \
  --command-id RunShellScript --scripts 'id; hostname'
```

3. From this machine, [ask for its token](/posts/azure-managed-identity-tokens/).
4. Look at this identity's roles. They may exceed yours.

On Linux the command runs as `root`, on Windows as `SYSTEM`. No port is open, no password is needed.

### From Contributor to data

```bash
az storage account keys list --resource-group <GROUP> --account-name <ACCOUNT> --query '[].keyName'
```

Listing the **names** of the keys already proves the right. There is no need to display their value in a report.

### What is really required for a grant

Adding a role requires `Microsoft.Authorization/roleAssignments/write`. Look for this line, or `*`, in custom roles: it is often there by mistake.

## Common mistakes

- **Judging a role by its name.** Read its actions, especially for a custom role.
- **Forgetting inherited rights.** A role placed on a management group applies everywhere below.
- **Running a command in production without warning.** It is recorded, may trigger an alert, and only one can run at a time on the machine.
- **Stopping at the first resource group.** The same person often has other rights elsewhere.

## Detection and mitigation

Who can give rights?

```bash
az role assignment list --all --include-inherited --output table \
  --query "[?roleDefinitionName=='Owner' || roleDefinitionName=='User Access Administrator'].[principalName,scope]"
```

- Replace *Contributor* with precise roles, by resource group.
- Add a condition to delegated assignments, to forbid giving *Owner*.
- Put machines whose identity is powerful in a group with fewer contributors.
- Disable access by key on storage accounts, and use the RBAC model for vaults.
- In the activity log, alert on `runCommand/action`, `listKeys/action` and `roleAssignments/write`.

## References

- [Azure built-in roles (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles)
- [Run Command (Microsoft)](https://learn.microsoft.com/azure/virtual-machines/run-command-overview)
- [MITRE ATT&CK T1651: Cloud Administration Command](https://attack.mitre.org/techniques/T1651/)
