---
lang: fr
title: "Auditer son propre tenant Azure en dix contrôles"
permalink: /posts/azure-auditing-your-own-tenant/
date: 2026-12-27 16:20:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, entra-id, cloud, audit, hardening]
description: "L'annuaire d'abord, les ressources ensuite : une revue courte à la main, avec ce qu'il faut attendre de chaque point."
---

## Quand l'utiliser

Pour un tenant que vous gérez, ou qu'on vous a demandé par écrit de revoir. Un compte de lecture suffit : *Global Reader* dans l'annuaire et *Reader* sur les abonnements.

## Commandes rapides

L'annuaire d'abord. Le long identifiant de la première commande est celui du rôle *Global Administrator*, le même dans tous les tenants :

```bash
az rest --url "https://graph.microsoft.com/v1.0/directoryRoles(roleTemplateId='62e90394-69f5-4237-9190-012177145e10')/members" \
  --query 'value[].[displayName,userPrincipalName]' --output table
az rest --url 'https://graph.microsoft.com/v1.0/policies/identitySecurityDefaultsEnforcementPolicy' --query isEnabled
az rest --url 'https://graph.microsoft.com/v1.0/policies/authorizationPolicy' \
  --query 'defaultUserRolePermissions.{apps:allowedToCreateApps, tenants:allowedToCreateTenants}'
az ad user list --filter "userType eq 'Guest'" --query 'length(@)'
```

Les applications et la date de fin de leurs secrets :

```bash
az ad app list --all --query '[].{app:displayName, id:appId, end:passwordCredentials[].endDateTime}' --output json
```

Ensuite les ressources :

```bash
az role assignment list --all --include-inherited --query "[?roleDefinitionName=='Owner'].[principalName,principalType,scope]" --output table
az network nsg list --query "[].{nsg:name, open:securityRules[?access=='Allow' && direction=='Inbound' && (sourceAddressPrefix=='*' || sourceAddressPrefix=='Internet' || sourceAddressPrefix=='0.0.0.0/0')].destinationPortRange}"
az storage account list --query '[?allowBlobPublicAccess].name'
az keyvault list --query '[].name' --output tsv | xargs -I{} az keyvault show --name {} \
  --query '{vault:name, rbac:properties.enableRbacAuthorization, purge:properties.enablePurgeProtection}'
```

Et les journaux :

```bash
az monitor diagnostic-settings subscription list
az security pricing list --query 'value[].{plan:name, level:pricingTier}' --output table
```

## Comment ça marche

| # | Contrôle | Attendu |
|---|---|---|
| 1 | Global Administrators | entre deux et quatre, comptes dédiés |
| 2 | second facteur pour tous | paramètres de sécurité par défaut, ou accès conditionnel |
| 3 | création d'applications par les utilisateurs | non |
| 4 | invités | une liste que quelqu'un revoit |
| 5 | secrets des applications | expiration courte, aucun oublié |
| 6 | *Owner* sur les abonnements | peu de personnes, aucune application |
| 7 | ports ouverts sur internet | ni 22 ni 3389 |
| 8 | stockage public | aucun |
| 9 | coffres | RBAC et protection contre la purge |
| 10 | journal d'activité exporté, Defender for Cloud | oui, sur la production |

Le point 2 se lit avec les licences : les paramètres par défaut et l'accès conditionnel s'excluent. `false` dans le premier est donc normal si des stratégies existent. Vérifiez qu'elles couvrent **tout le monde**, administrateurs et comptes de service compris, et listez leurs exceptions.

Deux comptes de secours, exclus de ces stratégies, sont une bonne pratique. Ils doivent avoir une clé forte et une alerte à chaque usage.

### Ensuite, un outil

```bash
pipx install prowler
prowler azure --az-cli-auth
```

Comme pour [AWS](/posts/aws-auditing-your-own-account/), triez le résultat par ce qui est exposé et par ce vers quoi cela mène, pas par le nombre de lignes.

## Erreurs fréquentes

- **Auditer les abonnements et oublier l'annuaire.** La plupart des intrusions commencent par un compte.
- **Ne compter que les administrateurs permanents.** Regardez aussi les rôles éligibles dans PIM.
- **Supprimer une application sans vérifier son usage.** Regardez d'abord ses connexions.
- **Rater un abonnement.** `az` ne travaille que sur l'abonnement actif : bouclez avec `az account set`.

## Détection et atténuation

- Refaire la revue chaque mois, et suivre ce qui a changé.
- Exporter les journaux de connexion et d'audit au-delà de la durée par défaut, qui est de 7 ou 30 jours selon la licence.
- Alerter sur l'usage des comptes de secours, les nouveaux Global Administrators, le consentement donné à une application, et une stratégie supprimée.
- Bloquer l'authentification héritée, qui ignore le second facteur.

## Références

- [CIS Benchmarks pour Azure](https://www.cisecurity.org/benchmark/azure)
- [Sécuriser l'accès privilégié (Microsoft)](https://learn.microsoft.com/entra/identity/role-based-access-control/security-planning)
- [Paramètres de sécurité par défaut (Microsoft)](https://learn.microsoft.com/entra/fundamentals/security-defaults)
