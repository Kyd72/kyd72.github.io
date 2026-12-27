---
lang: fr
title: "AWS : où se cachent les secrets"
permalink: /posts/aws-where-secrets-hide/
date: 2026-12-27 15:20:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, secrets, lambda, ec2]
description: "Fonctions, scripts de démarrage, paramètres, coffres et instantanés : ce que chacun révèle, et le droit qui l'ouvre."
---

## Quand l'utiliser

Quand vous avez une identité AWS avec des droits de lecture, même limités. « Lecture seule » paraît inoffensif. Cette note montre pourquoi ça ne l'est pas.

## Commandes rapides

Les ressources sont réparties entre les régions : commencez par une boucle. Exemple avec les fonctions :

```bash
REGIONS=$(aws ec2 describe-regions --query 'Regions[].RegionName' --output text)
for r in $REGIONS; do
  aws lambda list-functions --region $r --output text --query "Functions[].['$r',FunctionName,Role]" 2>/dev/null
done
```

## Comment ça marche

| Endroit | Ce qu'il contient | Droit nécessaire |
|---|---|---|
| fonction Lambda | variables d'environnement, code source | `lambda:GetFunction` |
| démarrage d'une machine | script avec des mots de passe | `ec2:DescribeInstanceAttribute` |
| Parameter Store | réglages, chiffrés ou non | `ssm:GetParameter`, et la clé |
| Secrets Manager | mots de passe et clés d'API | `secretsmanager:GetSecretValue`, et la clé |
| instantanés | un disque entier ou une base entière | copie, ou partage public |

### Les fonctions

Les variables se lisent sans lancer la fonction, et la seconde commande donne un lien temporaire vers le code :

```bash
aws lambda get-function-configuration --region eu-west-3 --function-name <NAME> --query 'Environment.Variables'
aws lambda get-function --region eu-west-3 --function-name <NAME> --query 'Code.Location' --output text
```

Notez aussi le **rôle** de la fonction. Pouvoir changer son code (`lambda:UpdateFunctionCode`) revient à agir avec ce rôle.

### Les scripts de démarrage

```bash
aws ec2 describe-instance-attribute --region eu-west-3 --instance-id <ID> --attribute userData \
  --query 'UserData.Value' --output text | base64 -d
```

### Paramètres et coffres

```bash
aws ssm describe-parameters --region eu-west-3 --query 'Parameters[].[Name,Type]' --output table
aws ssm get-parameter --region eu-west-3 --name <NAME> --with-decryption --query 'Parameter.Value' --output text
aws secretsmanager list-secrets --region eu-west-3 --query 'SecretList[].Name' --output text
aws secretsmanager get-secret-value --region eu-west-3 --secret-id <NAME> --query SecretString --output text
```

Un refus peut venir de deux endroits : le secret, ou la clé de chiffrement (KMS). Lisez le message, il nomme l'action manquante.

Pouvoir lister sans lire est courant. Les noms en disent déjà beaucoup : `prod/billing/db` dit ce qui existe et ce qu'il faut protéger.

### Les instantanés

```bash
aws ec2 describe-snapshots --region eu-west-3 --owner-ids self --query 'Snapshots[].[SnapshotId,Encrypted,Description]' --output table
aws ec2 describe-snapshot-attribute --region eu-west-3 --snapshot-id <ID> --attribute createVolumePermission
aws rds describe-db-snapshots --region eu-west-3 --query 'DBSnapshots[].[DBSnapshotIdentifier,Encrypted]' --output table
```

Un instantané partagé avec `all` peut être copié par n'importe qui dans son propre compte, puis ouvert sans aucun mot de passe. C'est une fuite de données, même si la base d'origine est parfaitement protégée.

Un instantané chiffré ne peut pas être rendu public. Le chiffrement sert donc bien au-delà du vol d'un disque.

## Erreurs fréquentes

- **Rester dans une région.** L'environnement de test oublié est souvent ailleurs.
- **Afficher les secrets dans le rapport.** Montrez les premiers caractères, et dites au client lequel changer.
- **Lire tous les secrets.** Chaque lecture est enregistrée à votre nom. Deux exemples suffisent à prouver le droit.
- **Oublier les anciennes versions** d'un secret, d'une fonction ou d'un paramètre.

## Détection et atténuation

- Placer les secrets dans Secrets Manager avec rotation, et ne donner à chaque application que la lecture de **son propre** secret.
- Remplacer *ReadOnlyAccess* par *ViewOnlyAccess* ou une politique sur mesure quand le contenu n'est pas nécessaire.
- Chiffrer les instantanés avec votre propre clé, et bloquer le partage public dans chaque région.
- Dans CloudTrail, alerter quand une identité inhabituelle appelle `GetSecretValue`, ou sur `ModifySnapshotAttribute`.
- Si un secret est passé par une variable ou un script, le changer. Le déplacer ne suffit pas.

## Références

- [AWS : sécurité de Lambda](https://docs.aws.amazon.com/lambda/latest/dg/lambda-security.html)
- [AWS : bloquer le partage public des instantanés](https://docs.aws.amazon.com/ebs/latest/userguide/block-public-access-snapshots.html)
- [MITRE ATT&CK T1555.006 : Cloud Secrets Management Stores](https://attack.mitre.org/techniques/T1555/006/)
