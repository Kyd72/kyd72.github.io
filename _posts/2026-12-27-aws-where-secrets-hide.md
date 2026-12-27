---
lang: en
title: "AWS: where secrets hide"
date: 2026-12-27 15:20:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, secrets, lambda, ec2]
description: "Functions, startup scripts, parameters, vaults and snapshots: what each one reveals, and the right that opens it."
---

## When to use this

When you have an AWS identity with read rights, even limited ones. "Read only" sounds harmless. This note shows why it is not.

## Quick commands

Resources are spread over the regions, so start with a loop. Example with functions:

```bash
REGIONS=$(aws ec2 describe-regions --query 'Regions[].RegionName' --output text)
for r in $REGIONS; do
  aws lambda list-functions --region $r --output text --query "Functions[].['$r',FunctionName,Role]" 2>/dev/null
done
```

## How it works

| Place | What it holds | Right needed |
|---|---|---|
| Lambda function | environment variables, source code | `lambda:GetFunction` |
| machine startup | script with passwords | `ec2:DescribeInstanceAttribute` |
| Parameter Store | settings, encrypted or not | `ssm:GetParameter`, and the key |
| Secrets Manager | passwords and API keys | `secretsmanager:GetSecretValue`, and the key |
| snapshots | a whole disk or a whole database | copy, or public sharing |

### Functions

Variables are readable without running the function, and the second command gives a temporary link to the code:

```bash
aws lambda get-function-configuration --region eu-west-3 --function-name <NAME> --query 'Environment.Variables'
aws lambda get-function --region eu-west-3 --function-name <NAME> --query 'Code.Location' --output text
```

Also note the function's **role**. Being able to change its code (`lambda:UpdateFunctionCode`) means acting with this role.

### Startup scripts

```bash
aws ec2 describe-instance-attribute --region eu-west-3 --instance-id <ID> --attribute userData \
  --query 'UserData.Value' --output text | base64 -d
```

### Parameters and vaults

```bash
aws ssm describe-parameters --region eu-west-3 --query 'Parameters[].[Name,Type]' --output table
aws ssm get-parameter --region eu-west-3 --name <NAME> --with-decryption --query 'Parameter.Value' --output text
aws secretsmanager list-secrets --region eu-west-3 --query 'SecretList[].Name' --output text
aws secretsmanager get-secret-value --region eu-west-3 --secret-id <NAME> --query SecretString --output text
```

A refusal may come from two places: the secret, or the encryption key (KMS). Read the message, it names the missing action.

Being able to list without reading is common. The names already tell you a lot: `prod/billing/db` says what exists and what to protect.

### Snapshots

```bash
aws ec2 describe-snapshots --region eu-west-3 --owner-ids self --query 'Snapshots[].[SnapshotId,Encrypted,Description]' --output table
aws ec2 describe-snapshot-attribute --region eu-west-3 --snapshot-id <ID> --attribute createVolumePermission
aws rds describe-db-snapshots --region eu-west-3 --query 'DBSnapshots[].[DBSnapshotIdentifier,Encrypted]' --output table
```

A snapshot shared with `all` can be copied by anyone into their own account, then opened without any password. This is a data leak, even if the original database is perfectly protected.

An encrypted snapshot cannot be made public. This makes encryption useful well beyond the theft of a disk.

## Common mistakes

- **Staying in one region.** The forgotten test environment is often elsewhere.
- **Displaying secrets in the report.** Show the first characters, and tell the client which one to change.
- **Reading every secret.** Each read is recorded with your name. Two examples are enough to prove the right.
- **Forgetting old versions** of a secret, a function or a parameter.

## Detection and mitigation

- Put secrets in Secrets Manager with rotation, and give each application the right to read **its own** secret only.
- Replace *ReadOnlyAccess* with *ViewOnlyAccess* or a tailored policy when content is not needed.
- Encrypt snapshots with your own key, and block public sharing in each region.
- In CloudTrail, alert when an unusual identity calls `GetSecretValue`, or on `ModifySnapshotAttribute`.
- If a secret has been in a variable or a script, change it. Moving it is not enough.

## References

- [AWS: security in Lambda](https://docs.aws.amazon.com/lambda/latest/dg/lambda-security.html)
- [AWS: block public access for snapshots](https://docs.aws.amazon.com/ebs/latest/userguide/block-public-access-snapshots.html)
- [MITRE ATT&CK T1555.006: Cloud Secrets Management Stores](https://attack.mitre.org/techniques/T1555/006/)
