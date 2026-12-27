---
lang: fr
title: "Énumérer SMB, avec et sans identifiants"
permalink: /posts/smb-enumeration-with-and-without-credentials/
date: 2026-12-27 08:10:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, smb, netexec, enumeration, active-directory]
description: "Quoi demander à un service SMB et dans quel ordre, de l'empreinte aux partages, sans verrouiller de compte."
---

## Quand l'utiliser

Dès que le port 445 ou 139 est ouvert. L'ordre ci-dessous va de ce qui ne coûte rien à ce qui peut verrouiller un compte.

## Commandes rapides

### 1. Identifier le serveur

```bash
nxc smb $IP
nmap -p139,445 --script smb-protocols,smb2-security-mode,smb-os-discovery $IP
```

Trois réponses décident de la suite : est-ce Windows ou Samba, SMBv1 est-il encore actif, la signature est-elle exigée. Le nom de domaine, s'il y en a un, va dans `/etc/hosts`.

### 2. Sans identifiants

```bash
nxc smb $IP -u '' -p '' --shares
nxc smb $IP -u 'guest' -p '' --shares
smbclient -L //$IP -N
```

La session nulle (utilisateur vide) et le compte invité sont deux choses différentes : l'une peut être refusée quand l'autre passe, donc testez les deux.

Lire la politique de mot de passe **avant** d'essayer le moindre mot de passe :

```bash
nxc smb $IP -u '' -p '' --pass-pol
rpcclient -U '' -N $IP -c 'getdompwinfo'
```

Chercher ensuite des noms d'utilisateurs :

```bash
nxc smb $IP -u 'guest' -p '' --rid-brute
impacket-lookupsid guest@$IP -no-pass
rpcclient -U '' -N $IP -c 'enumdomusers;querydispinfo'
```

### 3. Avec des identifiants

Les tester sur toute la plage que vous êtes autorisé à tester, avant de fouiller une machine :

```bash
nxc smb 10.10.10.0/24 -u "$USER" -p "$PASS"
nxc smb $IP -u "$USER" -p "$PASS" --shares
nxc smb $IP -u "$USER" -p "$PASS" --users
nxc smb $IP -u "$USER" -p "$PASS" -M spider_plus
```

`(Pwn3d!)` à côté d'une machine signifie que le compte y est administrateur local.

## Comment ça marche

**Énumération des RID.** Windows donne à chaque compte un numéro, le RID, à la suite : 500 est l'Administrateur intégré, 501 l'invité, et les comptes créés ensuite commencent à 1000. Même quand lister les utilisateurs est refusé, le serveur peut encore répondre à « qui est le numéro 1104 ? », ce qui suffit à reconstruire la liste.

**Les descriptions.** `querydispinfo` et `--users` affichent le champ description de chaque compte. Beaucoup d'utilisateurs peuvent le lire et il contient parfois un mot de passe initial.

**Deux bases de comptes.** Un compte de domaine est vérifié par le contrôleur de domaine, un compte local par la machine elle-même. Un hash tiré d'une base SAM locale s'utilise avec `--local-auth` :

```bash
nxc smb $IP -u Administrator -H "$NTHASH" --local-auth
```

### Les fichiers à ouvrir en premier

| Fichier | Ce qu'on y cherche |
|---|---|
| `Groups.xml` dans SYSVOL | `cpassword`, dont la clé de chiffrement est publique (MS14-025) |
| `unattend.xml`, `sysprep.xml` | le mot de passe de l'administrateur local |
| `web.config`, `*.ini`, `*.conf` | des chaînes de connexion à une base de données |
| `*.ps1`, `*.bat`, `*.vbs` | des identifiants écrits dans les scripts |
| `*.kdbx`, `id_rsa`, `*.pfx` | des coffres de mots de passe et des clés |

## Erreurs fréquentes

- **Lire « protocol negotiation failed » comme « pas de SMB ».** Le serveur ne parle peut-être que SMBv1, désactivé sur les clients récents :

```bash
smbclient -L //$IP -N --option='client min protocol=NT1'
```

- **Oublier `--local-auth`.** Un hash local valide semble alors refusé.
- **Confondre NetNTLMv2 et hash NT.** Le premier est la réponse à un défi, capturée sur le réseau : il se casse ou se relaie, il ne se rejoue pas. Seul le second fonctionne en pass-the-hash.
- **Tester des mots de passe sans connaître la politique.** Avec un seuil de 5, le cinquième échec verrouille le compte. Sans politique connue, ne devinez pas.
- **`smbclient -U user password`.** La syntaxe est `-U 'user%password'`.

## Détection et atténuation

- Désactiver SMBv1, le compte invité et l'énumération anonyme.
- Exiger la signature SMB : elle bloque le relais vers cette machine.
- Utiliser LAPS, pour qu'un hash d'administrateur local n'ouvre pas toutes les machines.
- Surveiller une même source qui échoue sur de nombreux comptes (événements 4625 et 4771) : c'est la signature d'un password spraying.
- Retirer les mots de passe des descriptions, des scripts et des anciens `Groups.xml`.

## Références

- [Wiki NetExec](https://www.netexec.wiki/)
- [MS14-025 : préférences de stratégie de groupe](https://support.microsoft.com/kb/2962486)
