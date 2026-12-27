---
lang: en
title: "AWS: metadata and temporary keys"
date: 2026-12-27 15:00:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, imds, ssrf]
description: "Why one address inside a machine hands out keys, what version 2 really blocks, and where containers look instead."
---

## When to use this

When you have a shell on an EC2 machine or in a container, or an [SSRF](/posts/ssrf-and-xxe-making-the-server-ask/) in an application hosted on AWS.

## Quick commands

From the machine, with version 2 of the service:

```bash
TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 300')
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/iam/security-credentials/
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/iam/security-credentials/<ROLE>
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/user-data
```

If version 1 is still accepted, a simple request is enough:

```bash
curl -s http://169.254.169.254/latest/meta-data/iam/security-credentials/
```

In an ECS container, the address is different:

```bash
env | grep AWS_
curl -s "http://169.254.170.2$AWS_CONTAINER_CREDENTIALS_RELATIVE_URI"
```

## How it works

An application that runs on AWS needs keys to read a file or a database. Rather than storing them on disk, AWS gives the machine a **role**, and the metadata service provides temporary keys. It answers only from the machine itself, without asking who is calling.

### Version 1 and version 2

| | Version 1 | Version 2 |
|---|---|---|
| Request | one `GET` | a `PUT` to obtain a token, then a `GET` with a header |
| Usual SSRF | succeeds | fails: method and header are imposed |
| Shell on the machine | succeeds | succeeds |

Version 2 blocks most SSRFs. It does **not** protect against someone who can already run commands.

An SSRF that lets you choose the method and headers, for example a proxy that copies the whole request, still gets through.

### The hop limit

The response to the `PUT` can only cross a certain number of network hops. With `1`, a container on a separate network does not receive it. With `2`, it does. The value depends on how the machine was launched: check it instead of assuming.

### Three places, three identities

| Where I am | Address | Identity |
|---|---|---|
| EC2 machine | `169.254.169.254` | the machine's role |
| ECS container | `169.254.170.2` and the variable | the task's role |
| Lambda function | environment variables | the function's role |

In ECS on EC2, both may answer. The machine's role is often broader than the task's.

The rest is in [from a key to what it can do](/posts/aws-from-a-key-to-its-permissions/).

## Common mistakes

- **An empty response.** The machine may have no role. This is not a failure of the technique.
- **Forgetting `Token` when loading the keys.** All three values are needed.
- **Using the keys from your own computer without thinking.** AWS detects a machine's keys used from elsewhere (GuardDuty). Tell the client, or work from the machine.
- **Neglecting `user-data`.** The startup script often contains a password.

## Detection and mitigation

List the machines that still accept version 1 (`optional`):

```bash
aws ec2 describe-instances --region eu-west-3 --output table \
  --query 'Reservations[].Instances[].[InstanceId,MetadataOptions.HttpTokens,MetadataOptions.HttpPutResponseHopLimit]'
```

Then require version 2. Check first in CloudWatch, with the `MetadataNoToken` metric, that no application still uses version 1:

```bash
aws ec2 modify-instance-metadata-options --region eu-west-3 --instance-id <ID> \
  --http-tokens required --http-put-response-hop-limit 1
```

- Give each machine the smallest possible role: this is what limits the damage when the rest fails.
- Set the requirement at the account level, so that new machines inherit it.
- Enable GuardDuty and follow the `InstanceCredentialExfiltration` findings.
- Never put a secret in `user-data`.

## References

- [AWS: instance metadata service](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)
- [AWS: IAM roles for ECS tasks](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-iam-roles.html)
- [MITRE ATT&CK T1552.005: Cloud Instance Metadata API](https://attack.mitre.org/techniques/T1552/005/)
