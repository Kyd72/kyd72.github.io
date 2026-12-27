---
lang: fr
title: "Privilèges de jeton Windows : lire whoami /priv"
permalink: /posts/windows-token-privileges/
date: 2026-12-27 10:50:00 +0100
categories: [OSCP Notes, Privilege Escalation]
tags: [oscp, windows, privilege-escalation, tokens]
description: "Quels privilèges mènent à SYSTEM, pourquoi Disabled ne veut pas dire indisponible, et que faire quand SeImpersonate manque."
---

## Quand l'utiliser

Dès que vous avez un shell Windows, avant tout outil automatique. Cela prend une seconde, et sur un compte de service web ou de base de données, c'est souvent toute la réponse.

## Commandes rapides

```bat
whoami /priv
whoami /groups
systeminfo | findstr /B /C:"OS Name" /C:"OS Version"
```

## Comment ça marche

Un jeton suit chaque processus et liste ses privilèges. `Disabled` signifie que le processus a le privilège mais ne l'a pas activé. Le programme qui en a besoin s'en charge. Ce qui compte, c'est **que la ligne soit présente**.

| Privilège | Ce qu'il permet | Chemin |
|---|---|---|
| `SeImpersonatePrivilege` | agir comme un client qui se connecte à vous | amener SYSTEM à se connecter |
| `SeAssignPrimaryTokenPrivilege` | lancer un processus avec un autre jeton | mêmes outils |
| `SeBackupPrivilege` | lire n'importe quel fichier | `SAM`, `SYSTEM`, `NTDS.dit` |
| `SeRestorePrivilege` | écrire n'importe quel fichier ou clé | remplacer ce qu'un service exécute |
| `SeTakeOwnershipPrivilege` | devenir propriétaire d'un objet | puis s'accorder les droits |
| `SeDebugPrivilege` | ouvrir n'importe quel processus | mémoire de LSASS, jeton SYSTEM |
| `SeLoadDriverPrivilege` | charger un pilote | pilote signé vulnérable, souvent bloqué aujourd'hui |
| `SeManageVolumePrivilege` | gérer un volume | accès en écriture au disque système |

`SeChangeNotifyPrivilege`, `SeShutdownPrivilege`, `SeUndockPrivilege`, `SeTimeZonePrivilege` et `SeIncreaseWorkingSetPrivilege` sont présents partout et ne mènent à rien.

### SeImpersonate

Les comptes de service l'ont par défaut (IIS, SQL Server), car ils agissent au nom de leurs clients. La famille « Potato » amène un composant SYSTEM à se connecter à un canal nommé local, puis prend son identité :

```bat
GodPotato-NET4.exe -cmd "cmd /c whoami"
PrintSpoofer64.exe -i -c cmd
```

Les outils diffèrent par le composant utilisé. PrintSpoofer a besoin du spouleur d'impression. GodPotato passe par DCOM et couvre un grand nombre de versions. Si l'un échoue, lisez son message, puis essayez-en un autre avant d'abandonner.

### SeBackup

```bat
reg save hklm\sam C:\Users\Public\sam.save
reg save hklm\system C:\Users\Public\system.save
robocopy /b C:\Users\Administrator\Desktop C:\Users\Public\copy notes.txt
```

Lisez les ruches avec [la méthode pour SAM](/posts/where-windows-keeps-credentials/). Sur un contrôleur de domaine, la cible est `NTDS.dit`, qui est verrouillé : passez par un cliché instantané (`diskshadow`).

### SeTakeOwnership

```bat
sc.exe qc VulnSvc
takeown /f "C:\Program Files\Vendor\service.exe"
icacls "C:\Program Files\Vendor\service.exe" /save C:\Users\Public\acl.txt
icacls "C:\Program Files\Vendor\service.exe" /grant %USERNAME%:F
```

Enregistrez d'abord les permissions, comme ici, pour pouvoir les remettre. La suite est la même que pour [un binaire de service modifiable](/posts/windows-service-misconfigurations/).

### SeImpersonate manque à un compte de service

Le service a sans doute démarré avec un jeton réduit. Le jeton complet existe toujours dans la session d'ouverture, et une tâche planifiée ou une connexion à un canal nommé local peut le ramener. L'outil FullPowers automatise la méthode de la tâche planifiée.

## Erreurs fréquentes

- **Un administrateur avec peu de privilèges.** L'UAC donne un jeton filtré. Ici les privilèges sont absents, pas désactivés : il faut une session élevée.
- **La mauvaise charge.** Un programme lancé par le gestionnaire de services doit répondre comme un service, sinon il est arrêté au bout de 30 secondes.
- **Un shell 32 bits sur un Windows 64 bits.** Plusieurs outils échouent. Repartez de `C:\Windows\Sysnative\cmd.exe`.
- **Attaquer LSASS en premier.** C'est le chemin le plus bruyant. Avec `SeDebug`, pensez d'abord au registre.

## Détection et atténuation

- Faire tourner les services avec des comptes virtuels, et retirer les privilèges inutiles avec `sc.exe privs`.
- Désactiver le spouleur d'impression sur les serveurs qui n'impriment pas, contrôleurs de domaine en premier.
- Limiter les groupes `Backup Operators` et `Server Operators` : ils valent un administrateur.
- Alerter sur `w3wp.exe` ou `sqlservr.exe` qui lance un shell, sur l'événement 4672 pour des comptes inattendus, et sur des canaux nommés aux noms inhabituels (Sysmon 17 et 18).

## Références

- [Constantes de privilèges (Microsoft)](https://learn.microsoft.com/windows/win32/secauthz/privilege-constants)
- [PrintSpoofer](https://github.com/itm4n/PrintSpoofer) et [FullPowers](https://github.com/itm4n/FullPowers)
- [MITRE ATT&CK T1134 : Access Token Manipulation](https://attack.mitre.org/techniques/T1134/)
