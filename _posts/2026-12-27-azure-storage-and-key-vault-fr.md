---
lang: fr
title: "Azure : comptes de stockage et coffres de clés"
permalink: /posts/azure-storage-and-key-vault/
date: 2026-12-27 16:10:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, storage, key-vault]
description: "Quatre façons d'entrer dans un compte de stockage, deux modèles d'accès pour un coffre, et pourquoi un lien SAS qui fuit est difficile à reprendre."
---

## Quand l'utiliser

Quand une adresse en `blob.core.windows.net` ou `vault.azure.net` apparaît dans une page, du code ou un fichier de configuration, ou quand vous auditez un abonnement.

## Commandes rapides

Sans compte :

```bash
curl -s 'https://<ACCOUNT>.blob.core.windows.net/<CONTAINER>?restype=container&comp=list'
```

Avec votre compte :

```bash
az storage container list --account-name <ACCOUNT> --auth-mode login --query '[].[name,properties.publicAccess]' --output table
az storage blob list --account-name <ACCOUNT> --container-name <CONTAINER> --auth-mode login --query '[].name'
```

Et pour les coffres :

```bash
az keyvault list --query '[].{name:name, group:resourceGroup}' --output table
az keyvault show --name <VAULT> --query 'properties.{rbac:enableRbacAuthorization, public:publicNetworkAccess, policies:accessPolicies[].objectId}'
az keyvault secret list --vault-name <VAULT> --query '[].name'
az keyvault secret show --vault-name <VAULT> --name <SECRET> --query 'attributes'
```

## Comment ça marche

### Quatre façons d'entrer dans un compte de stockage

| Accès | Ce qu'il ouvre | Attribué à quelqu'un ? |
|---|---|---|
| conteneur public | la lecture, parfois la liste | non |
| clé du compte | **tout**, sans limite | non |
| lien SAS | ce que dit le lien, jusqu'à sa date | non |
| identité Entra | ce que permet le rôle | oui |

Seule la dernière dit *qui* est venu. C'est le principal argument pour désactiver les autres.

Un conteneur public a deux niveaux : `blob` permet de lire un fichier dont on connaît le nom, `container` donne aussi la liste. Les nouveaux comptes interdisent l'accès public par défaut. Pas les anciens.

### Lire un lien SAS

```text
https://<ACCOUNT>.blob.core.windows.net/files/report.pdf?sv=...&sr=c&sp=rwl&se=2030-01-01&sig=...
```

| Partie | Sens |
|---|---|
| `sr=c` | tout le conteneur, pas un fichier (`b`) |
| `sp=rwl` | lire, écrire, lister |
| `se=` | date d'expiration |
| `sig=` | signature |

Un lien est comme une clé : qui l'a, entre. S'il a été signé avec la clé du compte, **la seule façon de l'annuler** avant sa date est de changer cette clé, ce qui casse tout ce qui l'utilise. Sauf s'il s'appuie sur une stratégie d'accès stockée, qu'on peut supprimer.

On trouve des liens dans les fichiers JavaScript, les applications mobiles, les courriels et les dépôts.

### Deux modèles pour un coffre

| | Stratégies d'accès (ancien) | RBAC |
|---|---|---|
| Droits sur | tout le coffre | le coffre, ou un seul secret |
| Qui peut les donner | qui gère le coffre | seulement ceux qui gèrent les rôles |

Dans l'ancien modèle, un *Contributor* peut s'ajouter lui-même à la liste, puis lire les secrets. C'est documenté par Microsoft, et c'est la première raison de migrer.

La commande ci-dessus montre les attributs d'un secret, pas sa valeur : cela suffit à prouver l'accès.

## Erreurs fréquentes

- **Oublier `--auth-mode login`.** L'outil peut alors chercher la clé du compte, et masquer ce que votre identité peut vraiment faire.
- **Confondre un refus réseau et un refus de droits.** Dans le premier cas, le message parle du pare-feu ou du réseau.
- **Oublier les secrets supprimés.** La suppression réversible les garde, 90 jours par défaut.
- **Coller un lien SAS dans un rapport.** Retirez la signature.

## Détection et atténuation

```bash
az storage account list --output table \
  --query '[].{name:name, public:allowBlobPublicAccess, key:allowSharedKeyAccess, tls:minimumTlsVersion, network:networkRuleSet.defaultAction}'
```

- Mettre `allowBlobPublicAccess` et `allowSharedKeyAccess` à `false`, après avoir vérifié les applications.
- Si un lien est nécessaire, le signer avec une identité (*user delegation*), pour un fichier, en lecture seule, pour quelques heures.
- Un coffre par application et par environnement, en RBAC, avec protection contre la purge.
- Limiter le réseau à des points de terminaison privés ou à des adresses connues.
- Envoyer les journaux du stockage et des coffres vers un espace de travail, et alerter sur un volume inhabituel de lectures ou de `SecretGet`.

## Références

- [Signatures d'accès partagé (Microsoft)](https://learn.microsoft.com/azure/storage/common/storage-sas-overview)
- [Key Vault : RBAC ou stratégies d'accès (Microsoft)](https://learn.microsoft.com/azure/key-vault/general/rbac-access-policy)
- [MITRE ATT&CK T1530 : Data from Cloud Storage](https://attack.mitre.org/techniques/T1530/)
