---
lang: fr
title: "Kerberoasting et AS-REP roasting : même idée, cibles différentes"
permalink: /posts/kerberoasting-and-as-rep-roasting/
date: 2026-12-27 08:50:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, kerberos, kerberoasting]
description: "Ce que chaque attaque récupère, ce qu'elle demande, comment la lancer depuis Linux ou Windows, et comment la détecter."
---

## Quand l'utiliser

- **AS-REP roasting** : vous avez une liste de noms d'utilisateurs, avec ou sans mot de passe.
- **Kerberoasting** : vous avez un compte de domaine valide, n'importe lequel. Aucun privilège n'est nécessaire.

Les deux donnent des données chiffrées avec une clé dérivée d'un mot de passe, que l'on essaie ensuite de deviner hors ligne, sans nouvel échec de connexion sur le domaine.

| | AS-REP roasting | Kerberoasting |
|---|---|---|
| Compte nécessaire | non | oui, n'importe lequel |
| Cible | un compte sans pré-authentification | un compte utilisateur avec un SPN |
| Cause | une option inhabituelle sur le compte | le fonctionnement normal de Kerberos et un mot de passe faible |
| Ce qu'on récupère | la partie chiffrée de l'AS-REP | le ticket de service (TGS) |
| Mode Hashcat (RC4) | 18200 | 13100 |

## Commandes rapides

AS-REP roasting, d'abord avec une simple liste de noms, puis avec un compte :

```bash
impacket-GetNPUsers corp.local/ -usersfile users.txt -dc-ip $DC -no-pass -format hashcat -outputfile asrep.txt
nxc ldap $DC -u "$USER" -p "$PASS" --asreproast asrep.txt
```

Kerberoasting : lister les comptes, puis demander un ticket :

```bash
impacket-GetUserSPNs corp.local/"$USER":"$PASS" -dc-ip $DC
impacket-GetUserSPNs corp.local/"$USER":"$PASS" -dc-ip $DC -request-user svc_sql -outputfile tgs.txt
nxc ldap $DC -u "$USER" -p "$PASS" --kerberoasting tgs.txt
```

Depuis une session Windows :

```powershell
.\Rubeus.exe kerberoast /stats
.\Rubeus.exe kerberoast /user:svc_sql /outfile:tgs.txt
```

Deviner le mot de passe hors ligne :

```bash
hashcat -m 18200 asrep.txt wordlist.txt
hashcat -m 13100 tgs.txt wordlist.txt
```

## Comment ça marche

**La pré-authentification** oblige l'utilisateur à prouver qu'il connaît le mot de passe avant que le contrôleur de domaine réponde. Quand l'option « Ne pas demander la pré-authentification Kerberos » est cochée, n'importe qui peut faire la demande pour cet utilisateur, et une partie de la réponse est chiffrée avec la clé de cet utilisateur.

**Un ticket de service** est chiffré avec la clé du compte qui fait tourner le service. Tout utilisateur authentifié peut en demander un : c'est le fonctionnement de Kerberos, pas un bug. La faiblesse, c'est un mot de passe choisi par un humain. Les comptes d'ordinateur et les gMSA ont de longs mots de passe aléatoires, donc leurs tickets ne valent pas la peine d'être essayés.

**RC4 ou AES.** Un ticket RC4 (`$krb5tgs$23$`) se teste bien plus vite qu'un ticket AES (`$krb5tgs$17$` ou `$krb5tgs$18$`, modes 19600 et 19700). Regardez le préfixe avant de choisir le mode.

## Erreurs fréquentes

- **Demander tous les tickets d'un coup.** C'est le comportement le plus facile à détecter. Listez d'abord, regardez les groupes de chaque compte, puis demandez celui qui est utile.
- **Prendre un résultat AS-REP vide pour un échec.** La plupart des comptes ne sont simplement pas concernés.
- **S'acharner sur un mot de passe solide.** Si une bonne liste avec des règles échoue, passez à autre chose.
- **Une erreur d'horloge.** Voir la note sur les [erreurs Kerberos](/posts/kerberos-errors-and-what-they-mean/).

## Détection et atténuation

- Remplacer les comptes de service par des gMSA. Si c'est impossible, utiliser des mots de passe aléatoires d'au moins 25 caractères.
- Décocher partout « Ne pas demander la pré-authentification Kerberos ».
- N'autoriser qu'AES pour les comptes de service, et les retirer des groupes privilégiés.
- Alerter quand un compte demande beaucoup de tickets de service en peu de temps (événement 4769), surtout en RC4.
- Pour l'AS-REP roasting, regarder l'événement 4768 avec un type de pré-authentification 0.
- Créer un compte leurre avec un SPN qu'aucun service n'utilise : toute demande est suspecte.

Pour auditer votre propre domaine :

```powershell
Get-ADUser -Filter 'DoesNotRequirePreAuth -eq $true'
Get-ADUser -Filter 'ServicePrincipalName -like "*"' -Properties ServicePrincipalName, PasswordLastSet, MemberOf
```

## Références

- [MITRE ATT&CK T1558.003 : Kerberoasting](https://attack.mitre.org/techniques/T1558/003/)
- [MITRE ATT&CK T1558.004 : AS-REP Roasting](https://attack.mitre.org/techniques/T1558/004/)
- [Comptes de service administrés de groupe (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-managed-service-accounts/group-managed-service-accounts/group-managed-service-accounts-overview)
