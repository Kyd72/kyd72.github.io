---
lang: fr
title: "DNS et SMTP : tirer des noms de deux services bavards"
permalink: /posts/dns-and-smtp-names-and-users/
date: 2026-12-27 12:30:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, dns, smtp, enumeration]
description: "Demander un transfert de zone, lire les réponses d'un serveur de messagerie, et en tirer des cibles et des noms d'utilisateurs."
---

## Quand l'utiliser

Quand le port 53 ou 25 est ouvert. Aucun des deux ne donne en général un accès. Ils donnent des **noms** : machines et applications d'un côté, comptes de l'autre.

## Commandes rapides

DNS : d'abord toute la zone, puis les enregistrements habituels.

```bash
dig axfr corp.local @10.10.10.10
dig any corp.local @10.10.10.10
dig +short -x 10.10.10.10 @10.10.10.10
```

Dans un domaine, trouvez les contrôleurs :

```bash
dig +short srv _ldap._tcp.dc._msdcs.corp.local @10.10.10.10
```

SMTP : les commandes acceptées, puis les comptes.

```bash
nmap -p25 --script smtp-commands 10.10.10.10
smtp-user-enum -M RCPT -U users.txt -D corp.local -t 10.10.10.10
```

## Comment ça marche

### Le transfert de zone

Un serveur DNS secondaire copie la zone du primaire avec une requête `AXFR`. Si le primaire répond à tout le monde, une seule commande donne tous les noms. Un refus est normal. Dans ce cas, testez des noms à partir d'une liste :

```bash
gobuster dns -d corp.local -r 10.10.10.10 -w /usr/share/seclists/Discovery/DNS/subdomains-top1million-5000.txt
```

| Enregistrement | Ce qu'il vous apprend |
|---|---|
| `A`, `CNAME` | machines et applications : `dev`, `vpn`, `intranet` |
| `TXT` | services utilisés, parfois un secret |
| `SRV` | les serveurs d'un domaine |
| `MX` | qui reçoit le courrier |

Ajoutez chaque nom à `/etc/hosts` : un serveur web peut montrer un site différent pour chacun, voir [l'énumération web](/posts/web-enumeration-before-attacking/).

### Lire les réponses d'un serveur de messagerie

À la main, comparez toujours avec un compte qui ne peut pas exister :

```text
nc -nvC 10.10.10.10 25
EHLO test.local
MAIL FROM:<test@test.local>
RCPT TO:<nobody-9481@corp.local>
RCPT TO:<admin@corp.local>
QUIT
```

| Code | Sens |
|---|---|
| 250 | accepté |
| 252 | « je ne peux pas vérifier, mais j'essaierai » : ne prouve rien |
| 550 | utilisateur inconnu, ou refus : lisez le texte |
| 503 | commandes dans le mauvais ordre |

Si le compte inventé reçoit aussi un 250, le serveur accepte tout et l'énumération ne vaut rien. `RCPT TO` est plus fiable que `VRFY`, souvent désactivé.

Il est normal qu'un serveur ne demande pas de mot de passe ici : il doit recevoir le courrier du monde entier **pour son propre domaine**. Le problème commence quand il en accepte aussi **pour d'autres domaines** (relais ouvert).

## Erreurs fréquentes

- **Oublier le serveur dans `dig`.** Sans `@10.10.10.10`, vous interrogez votre propre résolveur.
- **N'essayer le transfert que sur le domaine principal.** Essayez aussi les sous-domaines et la zone inverse.
- **S'arrêter à l'UDP.** Le transfert de zone passe par le port 53 en TCP.
- **Utiliser `nc` sans `-C`.** SMTP attend des lignes terminées par CRLF.
- **Envoyer des courriels de test à de vraies personnes.** Arrêtez-vous à `RCPT TO` sauf si c'est prévu au périmètre.

## Détection et atténuation

- N'autoriser le transfert de zone qu'aux serveurs secondaires, par adresse et par clé (TSIG).
- Séparer le DNS interne du DNS public.
- Désactiver `VRFY` et `EXPN`, ralentir les clients qui envoient beaucoup de destinataires inconnus, et interdire le relais sans authentification.
- Alerter sur les requêtes `AXFR`, et sur les rafales de codes 550 depuis une même adresse.

## Références

- [RFC 5936 : transfert de zone DNS](https://www.rfc-editor.org/rfc/rfc5936)
- [RFC 5321 : SMTP](https://www.rfc-editor.org/rfc/rfc5321)
- [MITRE ATT&CK T1590.002 : DNS](https://attack.mitre.org/techniques/T1590/002/)
