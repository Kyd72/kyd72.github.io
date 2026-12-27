---
lang: fr
title: "Stratégies de groupe : une écriture, beaucoup de machines"
permalink: /posts/group-policy-one-write-many-machines/
date: 2026-12-27 14:20:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, gpo, privilege-escalation]
description: "Vérifier où une stratégie s'applique avant d'y toucher, limiter l'effet à une machine, et comprendre pourquoi un nouvel admin est encore refusé."
---

## Quand l'utiliser

Quand BloodHound montre `GenericAll`, `GenericWrite`, `WriteDacl` ou `WriteOwner` de votre compte vers une **GPO**.

## Commandes rapides

Quelles stratégies puis-je modifier, et où sont-elles liées ?

```bash
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' get writable --otype gpo
ldapsearch -x -LLL -H ldap://dc01.corp.local -D 'user@corp.local' -W -b "DC=corp,DC=local" \
  "(gPLink=*<GPO_GUID>*)" distinguishedName
```

## Comment ça marche

Une stratégie a deux parties : un objet dans l'annuaire, et des fichiers dans le partage `SYSVOL`. Les machines la lisent régulièrement et appliquent ce qu'elle contient, **en SYSTEM** pour les réglages d'ordinateur.

Il faut deux conditions : pouvoir écrire, et que la stratégie soit liée à quelque chose d'utile.

| Liée à | Effet |
|---|---|
| `OU=Domain Controllers` | tout le domaine |
| une unité de serveurs ou de postes | ces machines |
| au domaine | **toutes** les machines |
| rien | rien |

### Avant de toucher à quoi que ce soit

C'est l'une des techniques les plus dangereuses sur un vrai réseau : une erreur est recopiée sur toutes les machines. En mission, obtenez un accord écrit, et choisissez la stratégie la moins liée. Sauvegardez ses fichiers :

```bash
smbclient //dc01.corp.local/SYSVOL -U 'corp.local/user' \
  -c 'prompt OFF; recurse ON; cd corp.local\Policies\{<GPO_GUID>}; mget *'
```

### Un test limité à une machine

Une tâche immédiate s'exécute au prochain rafraîchissement. Le filtre la restreint à une seule machine :

```bash
python3 pygpoabuse.py corp.local/user:'password' -gpo-id <GPO_GUID> -dc-ip 10.10.10.10 \
  -taskname 'pentest-check' -command 'whoami > C:\Windows\Temp\proof.txt' \
  -filter-enabled -target-dns-name srv01.corp.local
```

Les machines se rafraîchissent toutes les 90 minutes, avec un délai aléatoire de 30 au plus, et les contrôleurs toutes les 5 minutes. Avec un accès à la cible :

```bat
gpupdate /force
gpresult /r /scope computer
```

Sans l'option `-command`, cet outil crée un administrateur local avec un mot de passe par défaut **public**. Précisez toujours la commande. Une fois la tâche exécutée, relancez l'appel avec `--cleanup` à la place des options de tâche, puis comparez avec votre copie.

### « Je suis administrateur, mais l'accès est refusé »

Si vous utilisez la stratégie pour ajouter votre compte aux administrateurs locaux, votre session ouverte ne change pas. Windows construit la liste des groupes à l'ouverture de session.

```bat
whoami /groups | findstr /i "S-1-5-32-544 Mandatory"
```

| Résultat | Que faire |
|---|---|
| pas de `S-1-5-32-544` | ouvrir une nouvelle session |
| `S-1-5-32-544` en refus seulement, niveau *Medium* | l'UAC limite la session : passer par une session distante, ou une tâche en SYSTEM |
| niveau *High* | vous avez tous les droits, cherchez ailleurs |

## Erreurs fréquentes

- **Viser une stratégie sans vérifier ses liens.** Au mieux il ne se passe rien, au pire tout.
- **Relancer l'outil après une erreur.** Le numéro de version et les fichiers peuvent ne plus correspondre. Vérifiez d'abord le contenu de `SYSVOL`.
- **Retirer la tâche et oublier la stratégie.** Elle reviendra au prochain rafraîchissement. Restaurez les fichiers et les attributs.

## Détection et atténuation

- Limiter qui peut modifier les stratégies, surtout celles liées au domaine et aux contrôleurs. Revoir ces droits avec BloodHound.
- L'événement **5136** sur les objets de type `groupPolicyContainer`, et tout changement dans `SYSVOL` hors d'une fenêtre de maintenance.
- Sauvegarder les stratégies régulièrement, et les comparer automatiquement à la version approuvée.
- Sur les machines, surveiller les nouvelles tâches planifiées (4698), en particulier celles qui se suppriment seules.

## Références

- [pyGPOAbuse](https://github.com/Hackndo/pyGPOAbuse)
- [Traitement des stratégies de groupe (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing)
- [MITRE ATT&CK T1484.001 : Group Policy Modification](https://attack.mitre.org/techniques/T1484/001/)
