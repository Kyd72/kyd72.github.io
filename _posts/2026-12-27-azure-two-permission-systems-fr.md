---
lang: fr
title: "Azure : deux systèmes de permissions, pas un"
permalink: /posts/azure-two-permission-systems/
date: 2026-12-27 15:40:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, entra-id, cloud, iam]
description: "Entra ID gère les personnes, Azure RBAC gère les ressources. Énumérer les deux séparément, puis chercher les ponts."
---

## Quand l'utiliser

Quand vous avez un compte Azure, ou l'identifiant et le secret d'une application. Si vous venez d'AWS, mettez de côté ce que vous savez : le modèle est différent.

## Commandes rapides

```bash
az login
az account list --all --output table
az ad signed-in-user show --query '{name:displayName, upn:userPrincipalName, id:id}'
```

Pour une application :

```bash
az login --service-principal --username <APP_ID> --password <SECRET> --tenant <TENANT_ID>
```

## Comment ça marche

| | Entra ID | Azure RBAC |
|---|---|---|
| Gère | personnes, groupes, applications | machines, stockage, bases, coffres |
| Rôle le plus fort | Global Administrator | Owner |
| Portée | tout le tenant | un niveau de la hiérarchie, et tout ce qui est dessous |
| Outil | Microsoft Graph | Azure Resource Manager |

Un Global Administrator n'a par défaut aucun droit sur une machine virtuelle. Un Owner d'abonnement ne peut pas réinitialiser le mot de passe d'un employé. Il faut donc poser **les deux** questions.

### Sur les ressources

```bash
az role assignment list --assignee <OBJECT_ID> --all --include-inherited --include-groups \
  --query '[].{role:roleDefinitionName, scope:scope}' --output table
az resource list --query '[].{name:name, type:type, group:resourceGroup}' --output table
```

La *portée* compte autant que le rôle. Les droits descendent : tenant, groupe d'administration, abonnement, groupe de ressources, ressource. *Contributor* sur un abonnement vaut plus que *Owner* sur un seul disque.

### Dans l'annuaire

```bash
az rest --url 'https://graph.microsoft.com/v1.0/me/transitiveMemberOf?$select=displayName,id' --query 'value[].displayName'
az rest --url 'https://graph.microsoft.com/v1.0/directoryRoles?$select=displayName,id' --query 'value[].[displayName,id]' --output table
az rest --url 'https://graph.microsoft.com/v1.0/directoryRoles/<ROLE_ID>/members' --query 'value[].displayName'
```

Par défaut, un membre ordinaire peut lire une grande partie de l'annuaire. C'est un comportement prévu, pas une faille.

### Les ponts

C'est là que se trouvent les chemins intéressants :

| Pont | Effet |
|---|---|
| Global Administrator | peut s'accorder l'accès à tous les abonnements, avec un réglage |
| propriétaire d'une application | peut lui ajouter un secret, puis agir avec ses droits |
| machine avec une [identité managée](/posts/azure-managed-identity-tokens/) | qui contrôle la machine a ses droits |
| groupe avec un rôle sur des ressources | qui gère le groupe donne le rôle |

Les applications méritent le plus d'attention : certaines ont plus de droits que n'importe quelle personne, et aucun second facteur. Voyez lesquelles vous possédez :

```bash
az rest --url 'https://graph.microsoft.com/v1.0/me/ownedObjects?$select=displayName,id' --query 'value[].[displayName,id]'
```

## Erreurs fréquentes

- **Conclure d'un `az resource list` vide.** Le compte peut n'avoir aucun abonnement, et avoir quand même des droits dans l'annuaire.
- **Oublier `--include-groups`.** La plupart des droits viennent d'un groupe.
- **Confondre application et principal de service.** La première est la définition, le second l'identité dans le tenant. Les droits sont sur le second.
- **Ne vérifier que les rôles actifs.** Avec PIM, une personne peut être *éligible* : le rôle n'apparaît que lorsqu'il est activé.

## Détection et atténuation

- Moins de cinq Global Administrators, des comptes distincts de l'usage quotidien, et une authentification résistante au hameçonnage.
- Activer les rôles forts à la demande (PIM), avec une durée et un motif.
- Donner les droits à des groupes, au niveau le plus bas, et les revoir.
- Restreindre qui peut enregistrer des applications et accepter des permissions.
- Alerter sur *Add service principal credentials*, *Add member to role* et *elevateAccess* dans les journaux.

## Références

- [Rôles Azure et rôles Entra (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/rbac-and-directory-admin-roles)
- [Élever l'accès d'un Global Administrator (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/elevate-access-global-admin)
- [Règles pour les tests (Microsoft)](https://www.microsoft.com/msrc/pentest-rules-of-engagement)
