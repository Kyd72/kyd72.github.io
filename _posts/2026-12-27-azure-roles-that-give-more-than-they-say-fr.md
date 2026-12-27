---
lang: fr
title: "Azure : ces rôles qui donnent plus qu'ils ne disent"
permalink: /posts/azure-roles-that-give-more-than-they-say/
date: 2026-12-27 16:00:00 +0100
categories: [Cloud Security, Azure]
tags: [azure, cloud, rbac, privilege-escalation]
description: "Contributor ne peut pas donner de droits, mais il lance des commandes sur les machines et lit les clés de stockage. Les chemins indirects à chercher."
---

## Quand l'utiliser

Quand vous connaissez vos rôles, voir [deux systèmes de permissions](/posts/azure-two-permission-systems/), et qu'aucun n'est *Owner*. La question devient : lequel y mène quand même ?

## Commandes rapides

Lisez ce que contient vraiment un rôle, puis les rôles créés par l'entreprise :

```bash
az role definition list --name 'Virtual Machine Contributor' --query '[].permissions[].{actions:actions, data:dataActions}'
az role definition list --custom-role-only true --query '[].{name:roleName, actions:permissions[].actions}'
```

## Comment ça marche

| Rôle | Ce qu'on croit | Ce qu'il permet aussi |
|---|---|---|
| Contributor | « tout sauf les droits » | commandes sur les machines, clés de stockage, code des fonctions |
| Virtual Machine Contributor | « redémarre les machines » | des commandes **en administrateur** dessus |
| User Access Administrator | « gère les accès » | se nomme Owner |
| Key Vault Contributor | « gère le coffre, pas son contenu » | dans l'ancien modèle, se donne accès au contenu |
| Automation Contributor | « gère des scripts » | lance un script avec l'identité du compte d'automatisation |

Un rôle sépare les *actions* (gérer la ressource) et les *data actions* (lire son contenu). Le piège est dans les actions qui **donnent une clé** : lire les clés d'un compte de stockage est une « action », et ouvre toutes ses données.

### De Contributor à une identité plus forte

1. Trouvez une machine ou une fonction qui a une identité managée.
2. Lancez-y une commande inoffensive :

```bash
az vm run-command invoke --resource-group <GROUP> --name <VM> \
  --command-id RunShellScript --scripts 'id; hostname'
```

3. Depuis cette machine, [demandez son jeton](/posts/azure-managed-identity-tokens/).
4. Regardez les rôles de cette identité. Ils peuvent dépasser les vôtres.

Sous Linux, la commande tourne en `root`, sous Windows en `SYSTEM`. Aucun port n'est ouvert, aucun mot de passe n'est nécessaire.

### De Contributor aux données

```bash
az storage account keys list --resource-group <GROUP> --account-name <ACCOUNT> --query '[].keyName'
```

Lister les **noms** des clés prouve déjà le droit. Inutile d'afficher leur valeur dans un rapport.

### Ce qu'il faut vraiment pour donner un droit

Ajouter un rôle exige `Microsoft.Authorization/roleAssignments/write`. Cherchez cette ligne, ou `*`, dans les rôles personnalisés : elle y est souvent par erreur.

## Erreurs fréquentes

- **Juger un rôle à son nom.** Lisez ses actions, surtout pour un rôle personnalisé.
- **Oublier les droits hérités.** Un rôle posé sur un groupe d'administration s'applique partout en dessous.
- **Lancer une commande en production sans prévenir.** Elle est enregistrée, peut déclencher une alerte, et une seule peut tourner à la fois sur la machine.
- **S'arrêter au premier groupe de ressources.** La même personne a souvent d'autres droits ailleurs.

## Détection et atténuation

Qui peut donner des droits ?

```bash
az role assignment list --all --include-inherited --output table \
  --query "[?roleDefinitionName=='Owner' || roleDefinitionName=='User Access Administrator'].[principalName,scope]"
```

- Remplacer *Contributor* par des rôles précis, par groupe de ressources.
- Ajouter une condition aux attributions déléguées, pour interdire de donner *Owner*.
- Placer les machines dont l'identité est puissante dans un groupe avec moins de contributeurs.
- Désactiver l'accès par clé sur les comptes de stockage, et utiliser le modèle RBAC pour les coffres.
- Dans le journal d'activité, alerter sur `runCommand/action`, `listKeys/action` et `roleAssignments/write`.

## Références

- [Rôles intégrés d'Azure (Microsoft)](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles)
- [Run Command (Microsoft)](https://learn.microsoft.com/azure/virtual-machines/run-command-overview)
- [MITRE ATT&CK T1651 : Cloud Administration Command](https://attack.mitre.org/techniques/T1651/)
