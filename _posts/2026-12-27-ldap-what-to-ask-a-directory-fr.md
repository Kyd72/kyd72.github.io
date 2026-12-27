---
lang: fr
title: "LDAP : quoi demander à un annuaire"
permalink: /posts/ldap-what-to-ask-a-directory/
date: 2026-12-27 11:50:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, ldap, active-directory, enumeration]
description: "Distinguer Active Directory d'OpenLDAP, construire le bon nom de connexion, et lire les attributs qui mènent quelque part."
---

## Quand l'utiliser

Quand le port 389, 636, 3268 ou 3269 est ouvert. LDAP ne donne pas de shell : il dit qui existe, qui peut faire quoi, et parfois un mot de passe que quelqu'un a noté dans un champ de description.

## Commandes rapides

Sans compte, demandez la racine de l'annuaire, puis essayez de le lire :

```bash
ldapsearch -x -H ldap://10.10.10.10 -s base namingContexts vendorName dnsHostName
ldapsearch -x -H ldap://10.10.10.10 -b "DC=corp,DC=local" -s sub "(objectClass=*)" | head -50
```

Avec un compte :

```bash
ldapsearch -x -LLL -H ldap://10.10.10.10 -D 'user@corp.local' -W -b "DC=corp,DC=local" \
  "(objectClass=user)" sAMAccountName description info
```

Les mêmes questions avec NetExec :

```bash
nxc ldap 10.10.10.10 -u user -p 'password' --users
nxc ldap 10.10.10.10 -u user -p 'password' --kerberoasting spn.txt
nxc ldap 10.10.10.10 -u user -p 'password' --asreproast asrep.txt
nxc ldap 10.10.10.10 -u user -p 'password' --find-delegation
nxc ldap 10.10.10.10 -u user -p 'password' -M laps
nxc ldap 10.10.10.10 -u user -p 'password' --gmsa
```

## Comment ça marche

Un annuaire est un arbre. La **base** est le point de départ d'une recherche, et se construit depuis le domaine : `corp.local` donne `DC=corp,DC=local`. Le **DN** est le chemin complet d'un objet, lu de gauche à droite.

### Active Directory ou OpenLDAP ?

| | Active Directory | OpenLDAP |
|---|---|---|
| Indice | `dnsHostName`, contextes en `DC=`, ports 3268 et 3269 | `uid=`, `ou=people`, `posixAccount` |
| Nom de connexion | `user@corp.local` | le DN complet |
| Lecture anonyme | presque rien, par défaut | selon la configuration |
| À chercher | groupes, délégation, SPN, LAPS | `userPassword`, répertoires personnels |

Cette différence cause la plupart des erreurs « invalid credentials » avec un bon mot de passe. Sur OpenLDAP :

```bash
ldapsearch -x -LLL -H ldap://10.10.10.20 -D 'uid=user,ou=people,dc=corp,dc=local' -W \
  -b "dc=corp,dc=local" "(objectClass=posixAccount)"
```

### Ce qui mérite l'attention

| Attribut | Pourquoi |
|---|---|
| `description`, `info`, `comment` | mots de passe laissés par des administrateurs, lisibles par tous |
| `servicePrincipalName` sur un utilisateur | [Kerberoasting](/posts/kerberoasting-and-as-rep-roasting/) |
| `msDS-AllowedToDelegateTo` | [délégation](/posts/kerberos-delegation-three-types/) |
| `ms-Mcs-AdmPwd`, `msLAPS-Password` | mot de passe administrateur local, si votre compte peut le lire |
| `ms-DS-MachineAccountQuota` | pouvez-vous créer des comptes machine ? |

### Lire un filtre binaire

`userAccountControl` contient plusieurs réglages oui/non dans un seul nombre. Ce filtre demande les comptes où un bit précis est actif, ici « pas de pré-authentification » :

```text
(userAccountControl:1.2.840.113556.1.4.803:=4194304)
```

Remplacez le nombre par `32` (mot de passe non requis), `524288` (délégation non contrainte) ou `2` (compte désactivé).

## Erreurs fréquentes

- **Oublier `-x`.** Sans lui, l'outil essaie un autre type d'authentification et échoue avec un message obscur.
- **Conclure d'un résultat vide.** Une connexion anonyme peut être acceptée sans rien voir. Comparez avec la requête sur la racine.
- **Ne chercher que dans un domaine.** Le port 3268 répond pour toute la forêt, mais avec moins d'attributs.
- **Taper le mot de passe avec `-w`.** Il reste dans l'historique du shell. `-W` le demande.

## Détection et atténuation

- Refuser les connexions anonymes sur OpenLDAP, et exiger le chiffrement pour s'authentifier.
- Chercher régulièrement des mots de passe dans les champs de description : c'est une requête d'une ligne, pour vous aussi.
- Vérifier qui peut lire les mots de passe LAPS et les secrets gMSA.
- Sur les contrôleurs, exiger la signature LDAP et la liaison de canal, et surveiller les comptes qui lisent tout l'annuaire en quelques secondes.

## Références

- [Manuel de ldapsearch](https://www.openldap.org/software/man.cgi?query=ldapsearch)
- [Valeurs de userAccountControl (Microsoft)](https://learn.microsoft.com/troubleshoot/windows-server/active-directory/useraccountcontrol-manipulate-account-properties)
- [MITRE ATT&CK T1087.002 : Domain Account Discovery](https://attack.mitre.org/techniques/T1087/002/)
