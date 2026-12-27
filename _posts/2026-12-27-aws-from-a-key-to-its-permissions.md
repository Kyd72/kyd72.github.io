---
lang: en
title: "AWS: from a key to what it can do"
date: 2026-12-27 14:50:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, iam, privilege-escalation]
description: "Three questions replace the port scan: who am I, what can I do, whom can I become. With the permissions that lead to administrator."
---

## When to use this

When you hold an AWS key, whether it was provided for an assignment or found in a file, a repository or [an instance's metadata](/posts/aws-metadata-and-temporary-keys/). There is nothing to scan: the attack surface is a list of permissions.

## Quick commands

Load the key into the environment, not into a file. The third variable is only needed for temporary keys:

```bash
export AWS_ACCESS_KEY_ID=<KEY_ID> AWS_SECRET_ACCESS_KEY=<SECRET>
export AWS_SESSION_TOKEN=<TOKEN>
aws sts get-caller-identity
```

This last command requires no permission. It gives the account and the identity.

## How it works

| Key starts with | Kind | Lifetime |
|---|---|---|
| `AKIA` | user | until it is deleted |
| `ASIA` | temporary, often a role | a few hours at most |

### What can I do?

For a user, look at attached policies, **inline** policies and groups. Inline ones do not appear in the first list, and are often the most permissive:

```bash
aws iam list-attached-user-policies --user-name <USER>
aws iam list-user-policies --user-name <USER>
aws iam list-groups-for-user --user-name <USER>
```

For a role:

```bash
aws iam list-attached-role-policies --role-name <ROLE>
aws iam list-role-policies --role-name <ROLE>
```

Then read the content of a policy:

```bash
aws iam get-policy --policy-arn <ARN> --query 'Policy.DefaultVersionId' --output text
aws iam get-policy-version --policy-arn <ARN> --version-id <VERSION>
```

These requests are often refused: many identities cannot read their own rights. A refusal is a result, note it. Then try simple reads service by service, or ask the client for the policy, which saves time in an audit.

If the simulation is allowed, it answers directly:

```bash
aws iam simulate-principal-policy --policy-source-arn <MY_ARN> \
  --action-names iam:PassRole iam:CreatePolicyVersion iam:AttachUserPolicy lambda:CreateFunction \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output table
```

### Whom can I become?

There is no root to reach. Gaining rights means obtaining a permission that gives others:

| Permission | Why it is worth administrator |
|---|---|
| `iam:AttachUserPolicy`, `iam:PutUserPolicy` | gives me any policy |
| `iam:CreatePolicyVersion` | rewrites a policy I already have |
| `iam:CreateAccessKey` | creates a key for someone else |
| `iam:UpdateAssumeRolePolicy` | lets me into a role |
| `iam:PassRole` + `lambda:CreateFunction` and `lambda:InvokeFunction` | runs my code with a stronger role |
| `iam:PassRole` + `ec2:RunInstances` | same, with a machine |

`iam:PassRole` does nothing alone. It allows a role to be handed to a service, hence the combinations. All these permissions depend on the *resource*: with `"Resource": "*"`, the risk is maximal.

### Roles that trust too much

A role says who may take it. Look for `"AWS": "*"`, or a whole account:

```bash
aws iam list-roles --query 'Roles[].[RoleName,AssumeRolePolicyDocument.Statement[].Principal]' --output json
aws sts assume-role --role-arn arn:aws:iam::123456789012:role/<ROLE> --role-session-name audit
```

## Common mistakes

- **Forgetting the session token.** An `ASIA` key alone gives `InvalidClientTokenId`.
- **Looking in one region.** IAM is global, but machines, functions and secrets are not. Loop over the regions.
- **Reading a user's rights without its groups.**
- **Really modifying a policy to prove the point.** In an audit, reading the permission is usually enough. Otherwise, agree on it first and restore.

## Detection and mitigation

- Prefer roles to user keys. Delete keys that are no longer used.
- Limit `iam:PassRole` to named roles, and put a permission boundary on accounts that manage IAM.
- Require multi-factor authentication for people, and never use the root account every day.
- In CloudTrail, alert on `CreateAccessKey`, `AttachUserPolicy`, `PutUserPolicy`, `CreatePolicyVersion` and `UpdateAssumeRolePolicy`, and on a burst of `AccessDenied`.
- Use IAM Access Analyzer to find roles open to the outside.

## References

- [AWS: policy evaluation logic](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html)
- [AWS: penetration testing policy](https://aws.amazon.com/security/penetration-testing/)
- [MITRE ATT&CK T1078.004: Cloud Accounts](https://attack.mitre.org/techniques/T1078/004/)
