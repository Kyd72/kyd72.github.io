---
lang: en
title: "Auditing your own AWS account in ten checks"
date: 2026-12-27 15:30:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, audit, hardening]
description: "A short review to do by hand before launching a scanner, with the command for each point and how to read a tool's report."
---

## When to use this

For an account that belongs to you, or that you have been asked in writing to review. It is also the best training: you know what should be found.

## Quick commands

Start with the identities, since everything else depends on them:

```bash
aws iam get-account-summary --query 'SummaryMap.{RootKeys:AccountAccessKeysPresent,RootMFA:AccountMFAEnabled}'
aws iam generate-credential-report
aws iam get-credential-report --query Content --output text | base64 -d \
  | cut -d, -f1,4,8,9,10,11,14,15,16 | column -s, -t
```

```bash
aws iam list-entities-for-policy --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
aws accessanalyzer list-analyzers --region eu-west-3 --query 'analyzers[].[name,status]'
```

Then what is open to the internet:

```bash
aws s3control get-public-access-block --account-id $(aws sts get-caller-identity --query Account --output text)
aws ec2 describe-security-groups --region eu-west-3 --filters Name=ip-permission.cidr,Values=0.0.0.0/0 \
  --query 'SecurityGroups[].[GroupId,GroupName,IpPermissions[].[FromPort,ToPort]]'
aws rds describe-db-instances --region eu-west-3 --query 'DBInstances[?PubliclyAccessible].DBInstanceIdentifier'
```

And finally what lets you see and recover:

```bash
aws cloudtrail describe-trails --query 'trailList[].[Name,IsMultiRegionTrail,LogFileValidationEnabled]'
aws guardduty list-detectors --region eu-west-3
aws ec2 get-ebs-encryption-by-default --region eu-west-3
```

## How it works

| # | Check | Expected |
|---|---|---|
| 1 | access key on the root account | none |
| 2 | multi-factor authentication on the root account | yes |
| 3 | users with a password and without a second factor | none |
| 4 | keys older than 90 days or never used | none |
| 5 | identities with *AdministratorAccess* | a short list that you can justify |
| 6 | Block Public Access at the account level | four times `true` |
| 7 | ports open to everyone | 80 and 443, nothing else without a reason |
| 8 | public databases | none |
| 9 | multi-region trail (CloudTrail) | yes, with validation |
| 10 | GuardDuty and disk encryption by default | active in each region used |

Points 7, 8 and 10 depend on the region: repeat them in each one. A region that is not used can be blocked by an organization policy.

### Then a tool

A scanner covers hundreds of points and sees what you have forgotten:

```bash
pipx install prowler
prowler aws --list-compliance
prowler aws --severity critical high
```

Its report is raw material, not a result. For each line, ask three questions: is the resource used, is it reachable, and what does it lead to? A public port on an empty test machine comes after a role that is too broad on an exposed application.

This makes the difference between a list of 300 lines and a plan with ten actions.

## Common mistakes

- **Fixing in the order of the tool.** Severity does not know your context.
- **Correcting by hand what is written in code.** With Terraform or CloudFormation, the error will return at the next deployment. Correct the source.
- **Removing a right without checking its use.** Look at the last access first (`generate-service-last-accessed-details`).
- **Leaving the audit key active.** Use a temporary role, limited to *SecurityAudit*.

## Detection and mitigation

- Repeat the review automatically, at least once a month, and follow the difference rather than the total.
- Send CloudTrail logs to a separate account, where production administrators cannot erase them.
- Set an alert on root account logon, and on `StopLogging` and `DeleteTrail`.
- Set a budget alert: an unusual invoice is sometimes the first sign of an intrusion.

## References

- [CIS Benchmarks for AWS](https://www.cisecurity.org/benchmark/amazon_web_services)
- [AWS: IAM security best practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Prowler](https://docs.prowler.com/)
