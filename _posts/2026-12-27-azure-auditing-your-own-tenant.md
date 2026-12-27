---
lang: en
title: "Auditing your own Azure tenant in ten checks"
date: 2026-12-27 16:20:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, entra-id, cloud, audit, hardening]
description: "Directory first, resources next: a short review by hand, with what to expect for each point."
---

## When to use this

For a tenant that you manage, or that you have been asked in writing to review. A reader account is enough: *Global Reader* in the directory and *Reader* on the subscriptions.

## Quick commands

The directory first. The long identifier in the first command is that of the *Global Administrator* role, the same in all tenants:

```bash
az rest --url "https://graph.microsoft.com/v1.0/directoryRoles(roleTemplateId='62e90394-69f5-4237-9190-012177145e10')/members" \
  --query 'value[].[displayName,userPrincipalName]' --output table
az rest --url 'https://graph.microsoft.com/v1.0/policies/identitySecurityDefaultsEnforcementPolicy' --query isEnabled
az rest --url 'https://graph.microsoft.com/v1.0/policies/authorizationPolicy' \
  --query 'defaultUserRolePermissions.{apps:allowedToCreateApps, tenants:allowedToCreateTenants}'
az ad user list --filter "userType eq 'Guest'" --query 'length(@)'
```

Applications and the end date of their secrets:

```bash
az ad app list --all --query '[].{app:displayName, id:appId, end:passwordCredentials[].endDateTime}' --output json
```

Then the resources:

```bash
az role assignment list --all --include-inherited --query "[?roleDefinitionName=='Owner'].[principalName,principalType,scope]" --output table
az network nsg list --query "[].{nsg:name, open:securityRules[?access=='Allow' && direction=='Inbound' && (sourceAddressPrefix=='*' || sourceAddressPrefix=='Internet' || sourceAddressPrefix=='0.0.0.0/0')].destinationPortRange}"
az storage account list --query '[?allowBlobPublicAccess].name'
az keyvault list --query '[].name' --output tsv | xargs -I{} az keyvault show --name {} \
  --query '{vault:name, rbac:properties.enableRbacAuthorization, purge:properties.enablePurgeProtection}'
```

And the logs:

```bash
az monitor diagnostic-settings subscription list
az security pricing list --query 'value[].{plan:name, level:pricingTier}' --output table
```

## How it works

| # | Check | Expected |
|---|---|---|
| 1 | Global Administrators | between two and four, dedicated accounts |
| 2 | second factor for everyone | security defaults, or conditional access |
| 3 | creation of applications by users | no |
| 4 | guests | a list that someone reviews |
| 5 | application secrets | short expiry, none forgotten |
| 6 | *Owner* on subscriptions | few people, no application |
| 7 | ports open to the internet | no 22 or 3389 |
| 8 | public storage | none |
| 9 | vaults | RBAC and purge protection |
| 10 | activity log exported, Defender for Cloud | yes, on production |

Point 2 is read together with licenses: security defaults and conditional access exclude each other. `false` in the first is therefore normal if policies exist. Check that they cover **everyone**, including administrators and service accounts, and list their exceptions.

Two emergency accounts, excluded from these policies, are a good practice. They must have a strong key and an alert at each use.

### Then a tool

```bash
pipx install prowler
prowler azure --az-cli-auth
```

As for [AWS](/posts/aws-auditing-your-own-account/), sort the result by what is exposed and by what it leads to, not by the number of lines.

## Common mistakes

- **Auditing subscriptions and forgetting the directory.** Most intrusions start with an account.
- **Counting only permanent administrators.** Also look at eligible roles in PIM.
- **Deleting an application without checking its use.** Look at its sign-ins first.
- **Missing a subscription.** `az` only works on the active one: loop with `az account set`.

## Detection and mitigation

- Repeat the review each month, and follow what has changed.
- Export sign-in and audit logs beyond the default retention, which is 7 or 30 days depending on the license.
- Alert on the use of emergency accounts, on new Global Administrators, on consent given to an application, and on a deleted policy.
- Block legacy authentication, which ignores the second factor.

## References

- [CIS Benchmarks for Azure](https://www.cisecurity.org/benchmark/azure)
- [Securing privileged access (Microsoft)](https://learn.microsoft.com/entra/identity/role-based-access-control/security-planning)
- [Security defaults (Microsoft)](https://learn.microsoft.com/entra/fundamentals/security-defaults)
