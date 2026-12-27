---
lang: fr
title: "S3 : lister, lire, écrire, configurer"
permalink: /posts/aws-s3-list-read-write-configure/
date: 2026-12-27 15:10:00 +0100
categories: [Cloud Security, AWS]
tags: [aws, cloud, s3, storage]
description: "Quatre droits distincts à tester, avec et sans compte, et les réglages qui décident qui voit vraiment les fichiers."
---

## Quand l'utiliser

Quand une page charge des images ou des scripts depuis `s3.amazonaws.com`, quand un nom de bucket apparaît dans du code, ou quand vous auditez un compte.

## Commandes rapides

Sans compte :

```bash
aws s3 ls s3://<BUCKET> --no-sign-request
aws s3 cp s3://<BUCKET>/<FILE> . --no-sign-request
```

Avec un compte, le contenu puis les réglages :

```bash
aws s3 ls
aws s3 ls s3://<BUCKET> --recursive --summarize | tail -20
aws s3api get-bucket-policy --bucket <BUCKET> --query Policy --output text
aws s3api get-bucket-acl --bucket <BUCKET>
aws s3api get-public-access-block --bucket <BUCKET>
```

## Comment ça marche

Un bucket a un nom unique au monde. On peut donc le deviner, et vérifier son existence sans compte :

```bash
curl -sI https://<BUCKET>.s3.amazonaws.com/ | grep -iE "^HTTP|x-amz-bucket-region"
```

`404` : il n'existe pas. `403` : il existe, l'accès est refusé. `200` : on peut le lister.

### Quatre droits distincts

| Droit | Test | Risque |
|---|---|---|
| lister | `aws s3 ls` | révèle les noms |
| lire | `aws s3 cp` vers votre machine | fuite de données |
| écrire | voir ci-dessous | site modifié, script ou paquet piégé |
| configurer | `put-bucket-policy` | se donner les trois premiers |

Chacun est indépendant. Un bucket qui refuse la liste peut autoriser la lecture si vous connaissez le nom exact du fichier.

Testez-les deux fois : **anonymement** (`--no-sign-request`), puis **avec un compte AWS quelconque**. Un vieux réglage, *Authenticated Users*, veut dire « toute personne qui a un compte AWS », pas « les employés de l'entreprise ».

Pour prouver l'écriture sans dégât, obtenez un accord, puis envoyez un petit fichier texte au nom unique et supprimez-le. Ne remplacez jamais un fichier existant.

### Qui décide ?

Plusieurs réglages s'additionnent. L'accès est refusé si un seul d'entre eux refuse explicitement :

1. **Block Public Access**, sur le compte puis sur le bucket. Actif, il l'emporte sur le reste pour le public.
2. La politique du bucket et les permissions de l'identité.
3. Les ACL, désactivées par défaut sur les buckets créés depuis avril 2023.

Les anciens buckets gardent leurs anciens réglages : c'est là qu'il faut regarder en premier.

### Supprimé ne veut pas dire effacé

Si le versionnement est actif, la version précédente d'un fichier reste lisible, y compris un mot de passe retiré :

```bash
aws s3api list-object-versions --bucket <BUCKET> --prefix config \
  --query '[Versions[].[Key,VersionId,LastModified], DeleteMarkers[].[Key,LastModified]]'
aws s3api get-object --bucket <BUCKET> --key config.php --version-id <ID> old-config.php
```

## Erreurs fréquentes

- **Conclure d'une liste refusée.** Essayez de lire un fichier connu.
- **Tout télécharger.** Listez, choisissez deux ou trois preuves, arrêtez-vous. Vous devenez responsable de ce que vous copiez.
- **Deviner des noms hors périmètre.** Un bucket au nom de l'entreprise peut appartenir à quelqu'un d'autre.
- **Oublier les instantanés.** Les disques des machines et les bases peuvent aussi être partagés publiquement, voir [où se cachent les secrets](/posts/aws-where-secrets-hide/).

## Détection et atténuation

Trouvez les buckets publics :

```bash
for b in $(aws s3api list-buckets --query 'Buckets[].Name' --output text); do
  echo "$b $(aws s3api get-bucket-policy-status --bucket "$b" --query PolicyStatus.IsPublic --output text 2>/dev/null)"
done
```

- Activer Block Public Access **au niveau du compte**. Pour un site public, passer par CloudFront.
- Désactiver les ACL, et écrire des politiques qui nomment les identités autorisées.
- Fixer une expiration aux anciennes versions, et changer tout secret qui était dans un fichier.
- Activer les journaux d'accès des buckets sensibles, et alerter sur `PutBucketPolicy` et `DeletePublicAccessBlock`.

## Références

- [AWS : Block Public Access](https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html)
- [AWS : bonnes pratiques de sécurité S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/security-best-practices.html)
- [MITRE ATT&CK T1530 : Data from Cloud Storage](https://attack.mitre.org/techniques/T1530/)
