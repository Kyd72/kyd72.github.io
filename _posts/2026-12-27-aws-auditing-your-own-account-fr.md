---
lang: fr
title: "Auditer son propre compte AWS en dix contrôles"
permalink: /posts/aws-auditing-your-own-account/
date: 2026-12-27 15:30:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, audit, hardening]
description: "Une revue courte à faire à la main avant de lancer un scanner, avec la commande de chaque point et la façon de lire le rapport d'un outil."
---

## Quand l'utiliser

Pour un compte qui vous appartient, ou qu'on vous a demandé par écrit de revoir. C'est aussi le meilleur entraînement : vous savez ce qui devrait être trouvé.

## Commandes rapides

Commencez par les identités, car tout le reste en dépend :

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

Ensuite, ce qui est ouvert sur internet :

```bash
aws s3control get-public-access-block --account-id $(aws sts get-caller-identity --query Account --output text)
aws ec2 describe-security-groups --region eu-west-3 --filters Name=ip-permission.cidr,Values=0.0.0.0/0 \
  --query 'SecurityGroups[].[GroupId,GroupName,IpPermissions[].[FromPort,ToPort]]'
aws rds describe-db-instances --region eu-west-3 --query 'DBInstances[?PubliclyAccessible].DBInstanceIdentifier'
```

Et enfin, ce qui permet de voir et de récupérer :

```bash
aws cloudtrail describe-trails --query 'trailList[].[Name,IsMultiRegionTrail,LogFileValidationEnabled]'
aws guardduty list-detectors --region eu-west-3
aws ec2 get-ebs-encryption-by-default --region eu-west-3
```

## Comment ça marche

| # | Contrôle | Attendu |
|---|---|---|
| 1 | clé d'accès sur le compte root | aucune |
| 2 | plusieurs facteurs d'authentification sur le compte root | oui |
| 3 | utilisateurs avec un mot de passe et sans second facteur | aucun |
| 4 | clés de plus de 90 jours ou jamais utilisées | aucune |
| 5 | identités avec *AdministratorAccess* | une liste courte que vous savez justifier |
| 6 | Block Public Access au niveau du compte | quatre fois `true` |
| 7 | ports ouverts à tous | 80 et 443, rien d'autre sans raison |
| 8 | bases de données publiques | aucune |
| 9 | journal multirégion (CloudTrail) | oui, avec validation |
| 10 | GuardDuty et chiffrement des disques par défaut | actifs dans chaque région utilisée |

Les points 7, 8 et 10 dépendent de la région : répétez-les dans chacune. Une région inutilisée peut être bloquée par une politique d'organisation.

### Ensuite, un outil

Un scanner couvre des centaines de points et voit ce que vous avez oublié :

```bash
pipx install prowler
prowler aws --list-compliance
prowler aws --severity critical high
```

Son rapport est une matière première, pas un résultat. Pour chaque ligne, posez trois questions : la ressource est-elle utilisée, est-elle joignable, et vers quoi mène-t-elle ? Un port public sur une machine de test vide passe après un rôle trop large sur une application exposée.

C'est la différence entre une liste de 300 lignes et un plan de dix actions.

## Erreurs fréquentes

- **Corriger dans l'ordre de l'outil.** La gravité ne connaît pas votre contexte.
- **Corriger à la main ce qui est écrit en code.** Avec Terraform ou CloudFormation, l'erreur reviendra au prochain déploiement. Corrigez la source.
- **Retirer un droit sans vérifier son usage.** Regardez d'abord le dernier accès (`generate-service-last-accessed-details`).
- **Laisser la clé d'audit active.** Utilisez un rôle temporaire, limité à *SecurityAudit*.

## Détection et atténuation

- Refaire la revue automatiquement, au moins une fois par mois, et suivre l'écart plutôt que le total.
- Envoyer les journaux CloudTrail vers un compte séparé, où les administrateurs de production ne peuvent pas les effacer.
- Poser une alerte sur la connexion du compte root, et sur `StopLogging` et `DeleteTrail`.
- Poser une alerte de budget : une facture inhabituelle est parfois le premier signe d'une intrusion.

## Références

- [CIS Benchmarks pour AWS](https://www.cisecurity.org/benchmark/amazon_web_services)
- [AWS : bonnes pratiques de sécurité IAM](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [Prowler](https://docs.prowler.com/)
