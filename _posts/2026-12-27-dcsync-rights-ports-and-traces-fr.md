---
lang: fr
title: "DCSync : les droits, les ports et les traces"
permalink: /posts/dcsync-rights-ports-and-traces/
date: 2026-12-27 14:00:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, dcsync, credentials]
description: "Pourquoi il n'est pas nécessaire d'être administrateur, quoi ouvrir à travers un pivot, et l'événement qui le trahit."
---

## Quand l'utiliser

Quand un compte a des droits de réplication sur le domaine, ou un droit qui permet de se les donner. BloodHound le montre par un lien `DCSync` ou `WriteDacl` vers l'objet du domaine.

## Commandes rapides

Demandez un compte à la fois. Avec un mot de passe, un hash ou un ticket :

```bash
impacket-secretsdump -just-dc-user krbtgt corp.local/user:'password'@dc01.corp.local
impacket-secretsdump -just-dc-user krbtgt -hashes :<NT_HASH> corp.local/user@dc01.corp.local
KRB5CCNAME=user.ccache impacket-secretsdump -k -no-pass -just-dc-user krbtgt dc01.corp.local
```

## Comment ça marche

Les contrôleurs de domaine se copient leurs données entre eux. DCSync fait la même demande avec un compte ordinaire. Rien ne s'exécute sur le contrôleur, et aucun fichier n'est lu : le contrôleur **répond à une demande légitime**.

### Les droits

Il en faut deux sur l'objet du domaine :

- *Replicating Directory Changes* ;
- *Replicating Directory Changes All*, qui ajoute les secrets.

Administrators, Domain Admins, Enterprise Admins et les contrôleurs les ont. Un compte de synchronisation, par exemple vers le cloud, les a souvent aussi : il mérite la même protection qu'un administrateur.

Avec `WriteDacl` sur le domaine, donnez-vous les deux, puis retirez-les :

```bash
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' add dcsync user
bloodyAD -d corp.local --host dc01.corp.local -u user -p 'password' remove dcsync user
```

### Les ports

| Port | Rôle |
|---|---|
| 445 | première connexion (service, registre distant) |
| 135 | indique quel port utiliser ensuite |
| 49152 à 65535 | la réplication elle-même |

C'est pour cela que l'extraction échoue souvent à travers un tunnel qui ne transmet que le 445. [Ligolo-ng](/posts/pivoting-with-ligolo-ng/) gère les trois cas.

### Quoi demander

| Compte | Pourquoi |
|---|---|
| `krbtgt` | prouve le contrôle du domaine |
| `administrator` | accès direct |
| tout | seulement si l'analyse des mots de passe est prévue |

Une extraction complète contient les secrets de tous les employés. Chiffrez-la, et détruisez-la à la fin.

## Erreurs fréquentes

- **`-just-dc` quand un seul compte suffit.** C'est plus lent, plus visible, et vous devenez responsable des données.
- **`ERROR_DS_DRA_BAD_DN`.** Le nom n'a pas été trouvé : ajoutez le domaine, `CORP/krbtgt`.
- **`rpc_s_access_denied`.** Le droit manque, ou n'est pas encore arrivé sur ce contrôleur. Vérifiez sur lequel il a été ajouté.
- **Oublier d'anciens droits.** Des droits donnés pendant un test restent après un changement de mot de passe.

## Détection et atténuation

- Lister les comptes qui ont ces deux droits, et justifier chacun. C'est l'un des contrôles les plus rentables dans un domaine.
- L'événement **4662** sur un contrôleur, avec les identifiants `1131f6aa-9c07-11d1-f79f-00c04fc2dcd2` et `1131f6ad-9c07-11d1-f79f-00c04fc2dcd2`, venant d'un compte qui n'est pas un contrôleur. L'audit de l'accès à l'annuaire doit être activé.
- Sur le réseau, une demande de réplication (DRSUAPI) depuis une adresse qui n'est pas un contrôleur est presque toujours une attaque.
- Après un incident, réinitialiser `krbtgt` deux fois, voir [les tickets forgés](/posts/golden-and-silver-tickets/).

## Références

- [Droits de réplication (Microsoft)](https://learn.microsoft.com/windows/win32/adschema/r-ds-replication-get-changes-all)
- [MITRE ATT&CK T1003.006 : DCSync](https://attack.mitre.org/techniques/T1003/006/)
