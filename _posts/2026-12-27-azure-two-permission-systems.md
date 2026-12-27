---
lang: en
title: "Azure: two permission systems, not one"
date: 2026-12-27 15:40:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, entra-id, cloud, iam]
description: "Entra ID manages people, Azure RBAC manages resources. Enumerate both separately, then look for the bridges."
---

## When to use this

When you have an Azure account, or an application's identifier and secret. If you come from AWS, set aside what you know: the model is different.

## Quick commands

```bash
az login
az account list --all --output table
az ad signed-in-user show --query '{name:displayName, upn:userPrincipalName, id:id}'
```

For an application:

```bash
az login --service-principal --username <APP_ID> --password <SECRET> --tenant <TENANT_ID>
```

## How it works

| | Entra ID | Azure RBAC |
|---|---|---|
| Manages | people, groups, applications | machines, storage, databases, vaults |
| Strongest role | Global Administrator | Owner |
| Scope | the whole tenant | a level of the hierarchy, and everything below |
| Tool | Microsoft Graph | Azure Resource Manager |

A Global Administrator has no right on a virtual machine by default. An Owner of a subscription cannot reset an employee's password. You must therefore ask **both** questions.

### On resources

```bash
az role assignment list --assignee <OBJECT_ID> --all --include-inherited --include-groups \
  --query '[].{role:roleDefinitionName, scope:scope}' --output table
az resource list --query '[].{name:name, type:type, group:resourceGroup}' --output table
```

The *scope* matters as much as the role. Rights go down: tenant, management group, subscription, resource group, resource. *Contributor* on a subscription is worth more than *Owner* on a single disk.

### In the directory

```bash
az rest --url 'https://graph.microsoft.com/v1.0/me/transitiveMemberOf?$select=displayName,id' --query 'value[].displayName'
az rest --url 'https://graph.microsoft.com/v1.0/directoryRoles?$select=displayName,id' --query 'value[].[displayName,id]' --output table
az rest --url 'https://graph.microsoft.com/v1.0/directoryRoles/<ROLE_ID>/members' --query 'value[].displayName'
```

By default, an ordinary member can read a large part of the directory. This is expected behavior, not a flaw.

### The bridges

This is where the interesting paths are:

| Bridge | Effect |
|---|---|
| Global Administrator | can grant itself access to all subscriptions, with one setting |
| owner of an application | can add a secret to it, then act with its rights |
| machine with a [managed identity](/posts/azure-managed-identity-tokens/) | whoever controls the machine has its rights |
| group with a role on resources | whoever manages the group gives the role |

Applications deserve the most attention: some have more rights than any person, and no second factor. See which ones you own:

```bash
az rest --url 'https://graph.microsoft.com/v1.0/me/ownedObjects?$select=displayName,id' --query 'value[].[displayName,id]'
```

## Common mistakes

- **Concluding from an empty `az resource list`.** The account may have no subscription, and still have rights in the directory.
- **Forgetting `--include-groups`.** Most rights come from a group.
- **Confusing application and service principal.** The first is the definition, the second the identity in the tenant. Rights are on the second.
- **Checking only active roles.** With PIM, a person may be *eligible*: the role appears only when it is activated.

## Detection and mitigation

- Fewer than five Global Administrators, separate accounts from daily use, and phishing-resistant authentication.
- Activate strong roles on request (PIM), with a duration and a reason.
- Give rights to groups, at the lowest level, and review them.
- Restrict who can register applications and accept permissions.
- Alert on *Add service principal credentials*, *Add member to role* and *elevateAccess* in the logs.

## References

- [Azure roles and Entra roles (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/rbac-and-directory-admin-roles)
- [Elevate access for a Global Administrator (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/elevate-access-global-admin)
- [Rules of engagement for tests (Microsoft)](https://www.microsoft.com/msrc/pentest-rules-of-engagement)
