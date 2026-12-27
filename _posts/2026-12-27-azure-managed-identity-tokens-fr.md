---
lang: fr
title: "Azure : les jetons des identités managées"
permalink: /posts/azure-managed-identity-tokens/
date: 2026-12-27 15:50:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, managed-identity, imds]
description: "Aucun mot de passe sur la machine, mais un jeton pour qui le demande. Un jeton par service, et quoi en faire."
---

## Quand l'utiliser

Quand vous avez un shell sur une machine Azure, ou une exécution de code dans une application web ou une fonction Azure.

## Commandes rapides

Sur une machine virtuelle :

```bash
curl -s -H 'Metadata: true' \
  'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://management.azure.com/'
```

Dans App Service ou une fonction, l'adresse et un en-tête secret sont dans les variables d'environnement :

```bash
curl -s -H "X-IDENTITY-HEADER: $IDENTITY_HEADER" \
  "$IDENTITY_ENDPOINT?api-version=2019-08-01&resource=https://vault.azure.net"
```

## Comment ça marche

Une identité managée évite de stocker un mot de passe : Azure donne une identité à la ressource, et un jeton à tout processus qui en demande un localement.

| Type | Durée de vie | Attention |
|---|---|---|
| attribuée par le système | liée à la ressource | une ressource, une identité |
| attribuée par l'utilisateur | indépendante | souvent partagée : une machine compromise les vaut toutes |

### Un jeton par service

Contrairement à AWS, le jeton ne marche que pour le service demandé. Demandez-en un pour chaque cible :

| Service | `resource` |
|---|---|
| ressources (ARM) | `https://management.azure.com/` |
| coffres | `https://vault.azure.net` |
| stockage | `https://storage.azure.com/` |
| annuaire (Graph) | `https://graph.microsoft.com` |

Ce jeton est un [JWT](/posts/jwt-what-the-signature-protects/) : décodez-le en local pour lire l'identité (`oid`), le service (`aud`) et l'expiration (`exp`).

### L'utiliser

```bash
TOKEN='<ACCESS_TOKEN>'
curl -s -H "Authorization: Bearer $TOKEN" 'https://management.azure.com/subscriptions?api-version=2020-01-01'
curl -s -H "Authorization: Bearer $TOKEN" \
  'https://management.azure.com/subscriptions/<SUBSCRIPTION>/resources?api-version=2021-04-01'
```

Et pour un coffre, avec le second jeton :

```bash
curl -s -H "Authorization: Bearer $VAULT_TOKEN" 'https://<VAULT>.vault.azure.net/secrets?api-version=7.4'
```

Une liste d'abonnements vide veut dire que l'identité n'a aucun rôle sur les ressources. Elle peut quand même avoir accès à un coffre ou à l'annuaire : essayez les autres services.

### Et avec une SSRF ?

L'en-tête `Metadata: true` est obligatoire, et une requête avec `X-Forwarded-For` est refusée. Une SSRF simple échoue donc. Elle marche si l'application laisse ajouter un en-tête.

## Erreurs fréquentes

- **`Identity not found`.** La machine n'a pas d'identité. Si elle en a plusieurs, précisez laquelle avec `client_id`.
- **Utiliser le jeton ARM sur un coffre.** La réponse est 401 : mauvais service.
- **Garder le jeton longtemps.** On ne peut pas facilement le révoquer avant son expiration. Ne le laissez pas dans un fichier ou un rapport.

## Détection et atténuation

Listez les machines qui ont une identité, puis leurs droits :

```bash
az vm list --query "[?identity!=null].{vm:name, type:identity.type, id:identity.principalId}" --output table
az role assignment list --assignee <PRINCIPAL_ID> --all --query '[].[roleDefinitionName,scope]' --output table
```

- Donner à chaque identité un rôle précis sur **une** ressource. *Contributor* sur un abonnement transforme une faille web en contrôle de l'infrastructure.
- Éviter de partager une identité entre des applications de sensibilité différente.
- Suivre les connexions des identités managées dans les journaux Entra, et les requêtes vers ARM depuis une adresse qui n'est pas la vôtre.
- Sur une machine, limiter l'accès local à `169.254.169.254` aux comptes qui en ont besoin.

## Références

- [Identités managées : obtenir un jeton (Microsoft)](https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/how-to-use-vm-token)
- [Service de métadonnées Azure (Microsoft)](https://learn.microsoft.com/azure/virtual-machines/instance-metadata-service)
- [MITRE ATT&CK T1528 : Steal Application Access Token](https://attack.mitre.org/techniques/T1528/)
