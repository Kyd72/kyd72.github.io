---
lang: fr
title: "AWS : d'une clé à ce qu'elle permet"
permalink: /posts/aws-from-a-key-to-its-permissions/
date: 2026-12-27 14:50:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, iam, privilege-escalation]
description: "Trois questions remplacent le scan de ports : qui suis-je, que puis-je faire, qui puis-je devenir. Avec les permissions qui mènent à administrateur."
---

## Quand l'utiliser

Quand vous tenez une clé AWS, qu'elle soit fournie pour une mission ou trouvée dans un fichier, un dépôt ou [les métadonnées d'une instance](/posts/aws-metadata-and-temporary-keys/). Il n'y a rien à scanner : la surface d'attaque est une liste de permissions.

## Commandes rapides

Chargez la clé dans l'environnement, pas dans un fichier. La troisième variable ne sert qu'aux clés temporaires :

```bash
export AWS_ACCESS_KEY_ID=<KEY_ID> AWS_SECRET_ACCESS_KEY=<SECRET>
export AWS_SESSION_TOKEN=<TOKEN>
aws sts get-caller-identity
```

Cette dernière commande ne demande aucune permission. Elle donne le compte et l'identité.

## Comment ça marche

| La clé commence par | Sorte | Durée |
|---|---|---|
| `AKIA` | utilisateur | jusqu'à sa suppression |
| `ASIA` | temporaire, souvent un rôle | quelques heures au plus |

### Que puis-je faire ?

Pour un utilisateur, regardez les politiques attachées, les politiques **en ligne** (inline) et les groupes. Celles en ligne n'apparaissent pas dans la première liste, et sont souvent les plus permissives :

```bash
aws iam list-attached-user-policies --user-name <USER>
aws iam list-user-policies --user-name <USER>
aws iam list-groups-for-user --user-name <USER>
```

Pour un rôle :

```bash
aws iam list-attached-role-policies --role-name <ROLE>
aws iam list-role-policies --role-name <ROLE>
```

Lisez ensuite le contenu d'une politique :

```bash
aws iam get-policy --policy-arn <ARN> --query 'Policy.DefaultVersionId' --output text
aws iam get-policy-version --policy-arn <ARN> --version-id <VERSION>
```

Ces requêtes sont souvent refusées : beaucoup d'identités ne peuvent pas lire leurs propres droits. Un refus est un résultat, notez-le. Essayez alors des lectures simples service par service, ou demandez la politique au client, ce qui fait gagner du temps en audit.

Si la simulation est autorisée, elle répond directement :

```bash
aws iam simulate-principal-policy --policy-source-arn <MY_ARN> \
  --action-names iam:PassRole iam:CreatePolicyVersion iam:AttachUserPolicy lambda:CreateFunction \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output table
```

### Qui puis-je devenir ?

Il n'y a pas de root à atteindre. Gagner des droits, c'est obtenir une permission qui en donne d'autres :

| Permission | Pourquoi elle vaut administrateur |
|---|---|
| `iam:AttachUserPolicy`, `iam:PutUserPolicy` | me donne n'importe quelle politique |
| `iam:CreatePolicyVersion` | réécrit une politique que j'ai déjà |
| `iam:CreateAccessKey` | crée une clé pour quelqu'un d'autre |
| `iam:UpdateAssumeRolePolicy` | me fait entrer dans un rôle |
| `iam:PassRole` + `lambda:CreateFunction` et `lambda:InvokeFunction` | exécute mon code avec un rôle plus fort |
| `iam:PassRole` + `ec2:RunInstances` | pareil, avec une machine |

`iam:PassRole` ne fait rien seul. Il permet de confier un rôle à un service, d'où les combinaisons. Toutes ces permissions dépendent de la *ressource* : avec `"Resource": "*"`, le risque est maximal.

### Les rôles trop confiants

Un rôle dit qui peut le prendre. Cherchez `"AWS": "*"`, ou un compte entier :

```bash
aws iam list-roles --query 'Roles[].[RoleName,AssumeRolePolicyDocument.Statement[].Principal]' --output json
aws sts assume-role --role-arn arn:aws:iam::123456789012:role/<ROLE> --role-session-name audit
```

## Erreurs fréquentes

- **Oublier le jeton de session.** Une clé `ASIA` seule donne `InvalidClientTokenId`.
- **Regarder dans une seule région.** IAM est global, mais pas les machines, les fonctions ni les secrets. Bouclez sur les régions.
- **Lire les droits d'un utilisateur sans ses groupes.**
- **Modifier vraiment une politique pour prouver le point.** En audit, lire la permission suffit en général. Sinon, mettez-vous d'accord avant et restaurez.

## Détection et atténuation

- Préférer les rôles aux clés d'utilisateurs. Supprimer les clés qui ne servent plus.
- Limiter `iam:PassRole` à des rôles nommés, et poser une limite de permissions sur les comptes qui gèrent IAM.
- Exiger plusieurs facteurs d'authentification pour les personnes, et ne jamais utiliser le compte root au quotidien.
- Dans CloudTrail, alerter sur `CreateAccessKey`, `AttachUserPolicy`, `PutUserPolicy`, `CreatePolicyVersion` et `UpdateAssumeRolePolicy`, et sur une rafale d'`AccessDenied`.
- Utiliser IAM Access Analyzer pour trouver les rôles ouverts vers l'extérieur.

## Références

- [AWS : logique d'évaluation des politiques](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html)
- [AWS : règles pour les tests d'intrusion](https://aws.amazon.com/security/penetration-testing/)
- [MITRE ATT&CK T1078.004 : Cloud Accounts](https://attack.mitre.org/techniques/T1078/004/)
