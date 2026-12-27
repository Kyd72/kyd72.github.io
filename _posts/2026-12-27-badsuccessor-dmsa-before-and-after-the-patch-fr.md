---
lang: fr
title: "BadSuccessor : les dMSA avant et après le correctif"
permalink: /posts/badsuccessor-dmsa-before-and-after-the-patch/
date: 2026-12-27 14:30:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, dmsa, windows-server-2025]
description: "Un droit sur une seule unité d'organisation suffisait pour hériter des privilèges d'un administrateur. Ce que corrige CVE-2025-53779, et quoi vérifier."
---

## Quand l'utiliser

Quand un domaine a **au moins un contrôleur sous Windows Server 2025**. Cette note explique comment reconnaître l'exposition et la corriger.

## Commandes rapides

Qui peut créer ce type de compte, et où ?

```bash
nxc ldap 10.10.10.10 -u user -p 'password' -M badsuccessor
```

Quelles versions tournent sur les contrôleurs, et quelles sont les dernières mises à jour de celui-ci ?

```powershell
Get-ADDomainController -Filter * | Select-Object Name, OperatingSystem, OperatingSystemVersion
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 5
```

## Comment ça marche

Un *delegated Managed Service Account* (dMSA) remplace un ancien compte de service sans interruption. Pendant la migration, il reçoit les droits du compte auquel il succède. Deux attributs décrivent ce lien sur le nouveau compte :

| Attribut | Rôle |
|---|---|
| `msDS-ManagedAccountPrecededByLink` | quel compte il remplace |
| `msDS-DelegatedMSAState` | état de la migration, `2` veut dire terminée |

### La faille

Avant le correctif, le contrôleur croyait ces deux attributs sans rien vérifier sur le compte remplacé. Quelqu'un qui pouvait créer un objet dans **une** unité d'organisation pouvait créer un dMSA, écrire qu'il succédait à un administrateur, puis demander un ticket. Le contrôleur y mettait les groupes de l'administrateur.

Aucun droit sur l'administrateur n'était nécessaire, et aucune appartenance à un groupe ne changeait. C'est ce qui la rendait difficile à voir.

### Ce que change le correctif

Microsoft a corrigé ce comportement en août 2025 (**CVE-2025-53779**). Le contrôleur vérifie maintenant que le lien existe **dans les deux sens** : le compte remplacé doit aussi désigner le dMSA. Créer un objet dans une unité d'organisation ne suffit donc plus.

Ce qui reste n'est plus une vulnérabilité mais une question de droits : qui peut déjà écrire sur le compte cible peut encore établir le lien. C'est une raison de plus de regarder les [permissions](/posts/abusing-active-directory-permissions/).

### Quoi écrire dans le rapport

| Situation | Constat |
|---|---|
| aucun contrôleur 2025 | non exposé, préparer les droits avant de migrer |
| 2025 pas à jour, droit de création pour un compte standard | critique |
| 2025 à jour, même droit | délégation excessive, à réduire |

## Erreurs fréquentes

- **Se fier au module seul.** Il liste des droits. Il ne dit pas si le contrôleur est à jour.
- **Ne vérifier qu'un contrôleur.** Tous les contrôleurs 2025 doivent être à jour.
- **Recopier un numéro de CVE depuis un article.** Certains guides en donnent un faux. Vérifiez chez l'éditeur.

## Détection et atténuation

- Installer la mise à jour d'août 2025, ou une plus récente, sur chaque contrôleur Windows Server 2025.
- Revoir qui peut créer des objets dans les unités d'organisation : les équipes de support ont souvent plus de droits que nécessaire.
- Auditer la création d'objets `msDS-DelegatedManagedServiceAccount` (événement **5137**) et les changements de `msDS-ManagedAccountPrecededByLink` (événement **5136**).
- Chercher les dMSA existants dont le compte remplacé est privilégié.

## Références

- [CVE-2025-53779 (Microsoft)](https://msrc.microsoft.com/update-guide/vulnerability/CVE-2025-53779)
- [BadSuccessor (Akamai)](https://www.akamai.com/blog/security-research/abusing-dmsa-for-privilege-escalation-in-active-directory)
- [Delegated Managed Service Accounts (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/delegated-managed-service-accounts/delegated-managed-service-accounts-overview)
