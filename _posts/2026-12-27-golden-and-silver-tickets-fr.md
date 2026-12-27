---
lang: fr
title: "Golden et silver tickets : ce qui marche encore, et ce qui les trahit"
permalink: /posts/golden-and-silver-tickets/
date: 2026-12-27 11:40:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, kerberos, tickets]
description: "La clé nécessaire à chaque ticket, le changement qui a cassé les anciennes recettes, et l'ordre pour réinitialiser krbtgt."
---

## Quand l'utiliser

Un **golden ticket** vient après la prise du domaine, pour montrer que l'accès survit aux changements de mots de passe. Un **silver ticket** vient plus tôt, quand vous tenez la clé d'un seul service. En mission, les deux se décident à l'avance avec le client : ce sont des techniques de persistance.

## Commandes rapides

La clé de `krbtgt` et l'identifiant du domaine :

```bash
impacket-secretsdump -just-dc-user krbtgt corp.local/admin:'password'@dc01.corp.local
impacket-lookupsid corp.local/user:'password'@dc01.corp.local 0
```

Golden ticket :

```bash
impacket-ticketer -aesKey <KRBTGT_AES256> -domain corp.local -domain-sid S-1-5-21-<DOMAIN> \
  -user-id 500 -duration 10 administrator
export KRB5CCNAME=administrator.ccache
impacket-smbclient -k -no-pass dc01.corp.local
```

Silver ticket, pour un service sur une machine :

```bash
impacket-ticketer -nthash <SERVICE_NT_HASH> -domain corp.local -domain-sid S-1-5-21-<DOMAIN> \
  -spn cifs/srv01.corp.local -user-id 500 -duration 10 administrator
export KRB5CCNAME=administrator.ccache
impacket-smbclient -k -no-pass srv01.corp.local
```

## Comment ça marche

Kerberos fait confiance à un ticket parce qu'il est chiffré avec une clé que seul le domaine connaît. Qui tient la clé écrit le ticket qu'il veut.

| | Golden | Silver |
|---|---|---|
| Clé | `krbtgt` | le compte de service ou le compte machine |
| Ticket forgé | TGT | ticket de service |
| Portée | tout le domaine | ce service, sur cette machine |
| Vu par le contrôleur | oui, à chaque demande | **non** |

### Ce qui a changé dans le domaine

Depuis les mises à jour liées à CVE-2021-42287, imposées en octobre 2022, un TGT indique l'identifiant du compte qui l'a demandé, et le contrôleur le vérifie. Deux conséquences :

- un **nom d'utilisateur inventé** ne marche plus : le compte doit exister et correspondre à `-user-id` ;
- les options qui produisent l'ancien format, comme `-old-pac`, sont **refusées** par un contrôleur à jour.

Un silver ticket ne passe pas par le contrôleur, donc cette vérification ne s'applique pas à lui. Le service peut en demander une lui-même, mais peu le font.

### Quelle clé utiliser

La clé AES est préférable au hash NT. Un ticket chiffré en RC4 se remarque dans un domaine qui utilise AES, et peut être refusé. Pour un silver ticket, la clé doit être celle du compte qui **fait tourner** le service : pour `cifs/srv01`, le compte machine `SRV01$`.

### Quel service pour quel usage

| Service | Donne |
|---|---|
| `cifs` | les fichiers et, pour un administrateur, les services à distance |
| `http` | WinRM, applications web |
| `mssqlsvc` | SQL Server |
| `ldap` sur un contrôleur | l'annuaire, réplication comprise |

### Lire un ticket avant de l'accuser

Donnez-lui la clé avec `--aes` ou `--rc4` pour lire le contenu :

```bash
impacket-describeTicket administrator.ccache
```

## Erreurs fréquentes

- **Une adresse IP dans la commande.** Utilisez le nom inscrit dans le ticket, en entier.
- **La durée par défaut.** Dix ans : aucun vrai ticket ne ressemble à cela. Réglez `-duration`, en heures.
- **Une clé de machine trop ancienne.** Les comptes machine changent de mot de passe tous les 30 jours, et le silver ticket meurt avec.
- **`KRB_AP_ERR_MODIFIED`.** La clé n'est pas celle du compte qui fait tourner le service.

## Détection et atténuation

- Réinitialiser le mot de passe de `krbtgt` **deux fois**, car le domaine accepte aussi le précédent. Attendre la réplication et la durée de vie des tickets (10 heures par défaut) entre les deux.
- Avant cela, fermer le chemin qui a mené à `krbtgt`. Sinon, la nouvelle clé partira de la même façon.
- Chercher les demandes de service (4769) sans demande de TGT préalable (4768), les tickets RC4 dans un domaine en AES, et les durées anormales.
- Pour les silver tickets, comparer les connexions sur les serveurs (4624) aux demandes vues par les contrôleurs : une demande manquante est le signal.
- Utiliser des gMSA pour les services : leurs longs mots de passe changent tout seuls.

## Références

- [KB5008380 : changements du PAC (Microsoft)](https://support.microsoft.com/topic/9dafac11-e0d0-4cb8-959a-143bd0201041)
- [Réinitialiser krbtgt (Microsoft)](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-reset-the-krbtgt-password)
- [MITRE ATT&CK T1558.001 : Golden Ticket](https://attack.mitre.org/techniques/T1558/001/) et [T1558.002 : Silver Ticket](https://attack.mitre.org/techniques/T1558/002/)
