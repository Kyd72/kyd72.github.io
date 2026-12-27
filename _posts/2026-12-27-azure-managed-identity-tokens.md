---
lang: en
title: "Azure: tokens from managed identities"
date: 2026-12-27 15:50:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, managed-identity, imds]
description: "No password on the machine, but a token for whoever asks. One token per service, and what to do with it."
---

## When to use this

When you have a shell on an Azure machine, or code execution in a web application or an Azure function.

## Quick commands

On a virtual machine:

```bash
curl -s -H 'Metadata: true' \
  'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://management.azure.com/'
```

In App Service or a function, the address and a secret header are in the environment variables:

```bash
curl -s -H "X-IDENTITY-HEADER: $IDENTITY_HEADER" \
  "$IDENTITY_ENDPOINT?api-version=2019-08-01&resource=https://vault.azure.net"
```

## How it works

A managed identity avoids storing a password: Azure gives the resource an identity, and a token to any process that asks for one locally.

| Type | Lifetime | Attention |
|---|---|---|
| system-assigned | tied to the resource | one resource, one identity |
| user-assigned | independent | often shared: one compromised machine is worth all of them |

### One token per service

Unlike AWS, the token only works for the service requested. Ask for one for each target:

| Service | `resource` |
|---|---|
| resources (ARM) | `https://management.azure.com/` |
| vaults | `https://vault.azure.net` |
| storage | `https://storage.azure.com/` |
| directory (Graph) | `https://graph.microsoft.com` |

This token is a [JWT](/posts/jwt-what-the-signature-protects/): decode it locally to read the identity (`oid`), the service (`aud`) and the expiry (`exp`).

### Using it

```bash
TOKEN='<ACCESS_TOKEN>'
curl -s -H "Authorization: Bearer $TOKEN" 'https://management.azure.com/subscriptions?api-version=2020-01-01'
curl -s -H "Authorization: Bearer $TOKEN" \
  'https://management.azure.com/subscriptions/<SUBSCRIPTION>/resources?api-version=2021-04-01'
```

And for a vault, with the second token:

```bash
curl -s -H "Authorization: Bearer $VAULT_TOKEN" 'https://<VAULT>.vault.azure.net/secrets?api-version=7.4'
```

An empty list of subscriptions means that the identity has no role on resources. It may still have access to a vault or to the directory: try the other services.

### And with an SSRF?

The `Metadata: true` header is required, and a request with `X-Forwarded-For` is refused. A simple SSRF therefore fails. It works if the application lets you add a header.

## Common mistakes

- **`Identity not found`.** The machine has no identity. If it has several, specify which one with `client_id`.
- **Using the ARM token on a vault.** The answer is 401: wrong service.
- **Using the token for a long time.** It cannot easily be revoked before its expiry. Do not leave it in a file or a report.

## Detection and mitigation

List the machines with an identity, then their rights:

```bash
az vm list --query "[?identity!=null].{vm:name, type:identity.type, id:identity.principalId}" --output table
az role assignment list --assignee <PRINCIPAL_ID> --all --query '[].[roleDefinitionName,scope]' --output table
```

- Give each identity a specific role on **one** resource. *Contributor* on a subscription turns a web flaw into control of the infrastructure.
- Avoid sharing one user-assigned identity between applications of different sensitivity.
- Follow managed identity sign-ins in Entra logs, and requests to ARM from an address that is not one of yours.
- On a machine, limit local access to `169.254.169.254` to the accounts that need it.

## References

- [Managed identities: getting a token (Microsoft)](https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/how-to-use-vm-token)
- [Azure instance metadata service (Microsoft)](https://learn.microsoft.com/azure/virtual-machines/instance-metadata-service)
- [MITRE ATT&CK T1528: Steal Application Access Token](https://attack.mitre.org/techniques/T1528/)
