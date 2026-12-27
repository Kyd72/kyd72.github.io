---
lang: fr
title: "Les erreurs Kerberos et ce qu'elles veulent vraiment dire"
permalink: /posts/kerberos-errors-and-what-they-mean/
date: 2026-12-27 08:40:00 +0100
categories: [OSCP Notes, Active Directory]
tags: [oscp, active-directory, kerberos, troubleshooting]
description: "Horloge, noms, realm, tickets : pourquoi une commande Kerberos correcte échoue, et comment corriger chaque cause."
---

## Quand l'utiliser

Quand une commande qui devrait marcher renvoie une erreur `KRB_` ou `KDC_`. Ces codes sont des indices : la plupart désignent l'horloge, un nom ou le ticket, pas la technique.

## Commandes rapides

Avant tout outil Kerberos, régler la résolution de noms et lire l'heure du contrôleur de domaine :

```bash
export DC=10.10.10.5
echo "$DC dc01.corp.local corp.local dc01" | sudo tee -a /etc/hosts
sudo ntpdate -q $DC
```

Puis obtenir un ticket, le vérifier et l'utiliser :

```bash
impacket-getTGT corp.local/user:'password' -dc-ip $DC
export KRB5CCNAME=$PWD/user.ccache
klist
impacket-smbclient -k -no-pass corp.local/user@dc01.corp.local
```

## Ce que veut dire chaque erreur

| Erreur | Cause probable | Que faire |
|---|---|---|
| `KRB_AP_ERR_SKEW` | plus de 5 minutes d'écart entre les deux horloges | aligner l'horloge, ou utiliser `faketime` |
| `KDC_ERR_S_PRINCIPAL_UNKNOWN` | le nom de service (SPN) n'existe pas, ou une IP a été utilisée | utiliser le nom complet, lire le SPN exact |
| `KDC_ERR_C_PRINCIPAL_UNKNOWN` | l'utilisateur n'existe pas dans ce realm | vérifier le nom et le domaine |
| `KDC_ERR_PREAUTH_FAILED` | mauvais mot de passe ou mauvais hash | le problème vient des identifiants, pas de Kerberos |
| `KDC_ERR_CLIENT_REVOKED` | compte désactivé ou verrouillé | s'arrêter, et vérifier la politique de verrouillage |
| `KDC_ERR_ETYPE_NOSUPP` | type de chiffrement refusé, souvent RC4 | utiliser une clé AES ou le mot de passe |
| `KRB_AP_ERR_MODIFIED` | le ticket a été chiffré pour un autre compte | vérifier quel compte porte le SPN, et le DNS |

## Comment ça marche

**L'horloge.** Kerberos refuse une demande décalée de plus de cinq minutes, pour empêcher le rejeu. `ntpdate` corrige l'écart, mais une machine virtuelle se resynchronise souvent sur son hôte quelques secondes plus tard. `faketime` fixe l'heure pour une seule commande :

```bash
faketime '2026-01-15 13:33:50' impacket-getTGT corp.local/user:'password' -dc-ip $DC
```

**Des noms, pas des adresses.** Un ticket est émis pour un service sur une machine nommée. Avec `-k`, visez `dc01.corp.local`, jamais l'IP. Si le port passe par un tunnel, associez ce nom à `127.0.0.1` dans `/etc/hosts`.

**Le realm.** Par convention, il s'écrit en majuscules dans `/etc/krb5.conf`, et les outils fondés sur MIT Kerberos sont sensibles à la casse :

```ini
[libdefaults]
    default_realm = CORP.LOCAL
[realms]
    CORP.LOCAL = {
        kdc = dc01.corp.local
    }
[domain_realm]
    .corp.local = CORP.LOCAL
    corp.local = CORP.LOCAL
```

**Le cache de tickets.** `KRB5CCNAME` indique aux outils quel ticket utiliser. `-k -no-pass` veut dire « utiliser seulement ce ticket ». Si `klist` n'affiche rien, la variable ou le chemin est faux.

**Le SPN.** Il doit correspondre à ce qui est enregistré, avec ou sans le port. Lisez-le, ne le devinez pas :

```bash
impacket-GetUserSPNs corp.local/user:'password' -dc-ip $DC
```

**Les groupes sont dans le ticket.** Après l'ajout à un groupe, un ticket existant ne le sait pas. Demandez-en un nouveau.

## Erreurs fréquentes

- Changer de technique après une erreur qui ne concerne que l'horloge.
- Relancer la commande sans `-debug`, alors qu'Impacket afficherait l'heure du serveur et l'étape précise qui échoue.
- Tester comme compte de domaine un compte local à une machine.
- Répéter `KDC_ERR_PREAUTH_FAILED` jusqu'au verrouillage du compte.

## Détection et atténuation

- L'événement 4771 (échec de pré-authentification) répété sur de nombreux comptes depuis une même source indique un password spraying.
- L'événement 4769 avec un chiffrement RC4 (`0x17`), dans un domaine où AES est la norme, mérite un examen.
- Garder toutes les machines sur la source de temps du domaine : un décalage casse aussi les connexions légitimes et la chronologie d'une enquête.

## Références

- [RFC 4120 : Kerberos V5](https://www.rfc-editor.org/rfc/rfc4120)
- [Événement 4771 (Microsoft)](https://learn.microsoft.com/windows/security/threat-protection/auditing/event-4771)
- [Impacket](https://github.com/fortra/impacket)
