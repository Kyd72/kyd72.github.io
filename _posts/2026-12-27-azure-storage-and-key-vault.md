---
lang: en
title: "Azure: storage accounts and key vaults"
date: 2026-12-27 16:10:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, storage, key-vault]
description: "Four ways into a storage account, two access models for a vault, and why a leaked SAS link is hard to take back."
---

## When to use this

When an address in `blob.core.windows.net` or `vault.azure.net` appears in a page, some code or a configuration file, or when you audit a subscription.

## Quick commands

Without an account:

```bash
curl -s 'https://<ACCOUNT>.blob.core.windows.net/<CONTAINER>?restype=container&comp=list'
```

With your account:

```bash
az storage container list --account-name <ACCOUNT> --auth-mode login --query '[].[name,properties.publicAccess]' --output table
az storage blob list --account-name <ACCOUNT> --container-name <CONTAINER> --auth-mode login --query '[].name'
```

And for vaults:

```bash
az keyvault list --query '[].{name:name, group:resourceGroup}' --output table
az keyvault show --name <VAULT> --query 'properties.{rbac:enableRbacAuthorization, public:publicNetworkAccess, policies:accessPolicies[].objectId}'
az keyvault secret list --vault-name <VAULT> --query '[].name'
az keyvault secret show --vault-name <VAULT> --name <SECRET> --query 'attributes'
```

## How it works

### Four ways into a storage account

| Access | What it opens | Attributed to someone? |
|---|---|---|
| public container | reading, sometimes listing | no |
| account key | **everything**, without limit | no |
| SAS link | what the link says, until its date | no |
| Entra identity | what the role allows | yes |

Only the last one says *who* came. This is the main argument for disabling the others.

A public container has two levels: `blob` allows a file to be read if you know its name, `container` also gives the list. New accounts forbid public access by default. Old ones do not.

### Reading a SAS link

```text
https://<ACCOUNT>.blob.core.windows.net/files/report.pdf?sv=...&sr=c&sp=rwl&se=2030-01-01&sig=...
```

| Part | Meaning |
|---|---|
| `sr=c` | the whole container, not one file (`b`) |
| `sp=rwl` | read, write, list |
| `se=` | expiry date |
| `sig=` | signature |

A link is like a key: whoever has it, enters. If it was signed with the account key, **the only way to cancel it** before its date is to change this key, which breaks everything that uses it. Unless it relies on a stored access policy, which can be deleted.

Links are found in JavaScript files, mobile applications, emails and repositories.

### Two models for a vault

| | Access policies (old) | RBAC |
|---|---|---|
| Rights on | the whole vault | the vault, or a single secret |
| Who can give them | whoever manages the vault | only those who manage roles |

In the old model, a *Contributor* can add themselves to the list, then read the secrets. This is documented by Microsoft, and is the first reason to migrate.

The command above shows the attributes of a secret, not its value: this is enough to prove access.

## Common mistakes

- **Forgetting `--auth-mode login`.** The tool may then look for the account key, and mask what your identity can really do.
- **Confusing a network refusal with a rights refusal.** The message mentions the firewall or the network in the first case.
- **Forgetting deleted secrets.** Soft delete keeps them, 90 days by default.
- **Pasting a SAS link in a report.** Remove the signature.

## Detection and mitigation

```bash
az storage account list --output table \
  --query '[].{name:name, public:allowBlobPublicAccess, key:allowSharedKeyAccess, tls:minimumTlsVersion, network:networkRuleSet.defaultAction}'
```

- Set `allowBlobPublicAccess` and `allowSharedKeyAccess` to `false`, after checking the applications.
- If a link is necessary, sign it with an identity (*user delegation*), for one file, read only, for a few hours.
- One vault per application and per environment, in RBAC, with purge protection.
- Limit the network to private endpoints or known addresses.
- Send storage and vault logs to a workspace, and alert on an unusual volume of reads or `SecretGet`.

## References

- [Shared access signatures (Microsoft)](https://learn.microsoft.com/azure/storage/common/storage-sas-overview)
- [Key Vault: RBAC or access policies (Microsoft)](https://learn.microsoft.com/azure/key-vault/general/rbac-access-policy)
- [MITRE ATT&CK T1530: Data from Cloud Storage](https://attack.mitre.org/techniques/T1530/)
