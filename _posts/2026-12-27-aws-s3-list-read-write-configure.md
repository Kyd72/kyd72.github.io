---
lang: en
title: "S3: list, read, write, configure"
date: 2026-12-27 15:10:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, s3, storage]
description: "Four separate rights to test, with and without an account, and the settings that decide who really sees the files."
---

## When to use this

When a page loads images or scripts from `s3.amazonaws.com`, when a bucket name appears in some code, or when you audit an account.

## Quick commands

Without an account:

```bash
aws s3 ls s3://<BUCKET> --no-sign-request
aws s3 cp s3://<BUCKET>/<FILE> . --no-sign-request
```

With an account, content then settings:

```bash
aws s3 ls
aws s3 ls s3://<BUCKET> --recursive --summarize | tail -20
aws s3api get-bucket-policy --bucket <BUCKET> --query Policy --output text
aws s3api get-bucket-acl --bucket <BUCKET>
aws s3api get-public-access-block --bucket <BUCKET>
```

## How it works

A bucket has a name that is unique in the world. It can therefore be guessed, and its existence checked without an account:

```bash
curl -sI https://<BUCKET>.s3.amazonaws.com/ | grep -iE "^HTTP|x-amz-bucket-region"
```

`404`: it does not exist. `403`: it exists, access is refused. `200`: it can be listed.

### Four separate rights

| Right | Test | Risk |
|---|---|---|
| list | `aws s3 ls` | reveals the names |
| read | `aws s3 cp` to your machine | data leak |
| write | see below | altered site, trapped script or package |
| configure | `put-bucket-policy` | gives oneself the first three |

Each one is independent. A bucket that refuses listing may allow reading if you know the exact name of the file.

Test them twice: **anonymously** (`--no-sign-request`), then **with any AWS account**. An old setting, *Authenticated Users*, means "everyone with an AWS account", not "the employees of the company".

To prove writing without damage, get agreement, then upload a small text file with a unique name and delete it. Never replace an existing file.

### Who decides?

Several settings add up. Access is refused if only one of them refuses explicitly:

1. **Block Public Access**, on the account then on the bucket. Active, it overrides the rest for the public.
2. The bucket policy and the permissions of the identity.
3. The ACLs, disabled by default on buckets created since April 2023.

Old buckets keep their old settings: this is where to look first.

### Deleted is not erased

If versioning is active, the previous version of a file remains readable, including a password that was removed:

```bash
aws s3api list-object-versions --bucket <BUCKET> --prefix config \
  --query '[Versions[].[Key,VersionId,LastModified], DeleteMarkers[].[Key,LastModified]]'
aws s3api get-object --bucket <BUCKET> --key config.php --version-id <ID> old-config.php
```

## Common mistakes

- **Concluding from a refused listing.** Try reading a known file.
- **Downloading everything.** List, choose two or three pieces of evidence, stop. You become responsible for what you copy.
- **Guessing names outside the scope.** A bucket named after the company may belong to someone else.
- **Forgetting snapshots.** Machine disks and databases can also be shared publicly, see [where secrets hide](/posts/aws-where-secrets-hide/).

## Detection and mitigation

Find public buckets:

```bash
for b in $(aws s3api list-buckets --query 'Buckets[].Name' --output text); do
  echo "$b $(aws s3api get-bucket-policy-status --bucket "$b" --query PolicyStatus.IsPublic --output text 2>/dev/null)"
done
```

- Enable Block Public Access **at the account level**. For a public website, go through CloudFront.
- Disable ACLs, and write policies that name the authorized identities.
- Set an expiry for old versions, and change any secret that was in a file.
- Enable access logs for sensitive buckets, and alert on `PutBucketPolicy` and `DeletePublicAccessBlock`.

## References

- [AWS: Block Public Access](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html)
- [AWS: S3 security best practices](https://docs.aws.amazon.com/AmazonS3/latest/userguide/security-best-practices.html)
- [MITRE ATT&CK T1530: Data from Cloud Storage](https://attack.mitre.org/techniques/T1530/)
