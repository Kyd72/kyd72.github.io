---
lang: fr
title: "Redirection de ports avec SSH, Chisel et socat"
permalink: /posts/port-forwarding-with-ssh-chisel-and-socat/
date: 2026-12-27 09:10:00 +0100
categories: [OSCP Notes, Pivoting]
tags: [oscp, pivoting, ssh, chisel, socat]
description: "Quelle redirection choisir pour un service local, une socket Unix ou tout un réseau, et comment vérifier qu'elle fonctionne."
---

## Quand l'utiliser

Un service existe mais vous ne pouvez pas l'atteindre : il écoute sur `127.0.0.1`, sur une socket Unix, ou sur un réseau derrière une autre machine. Pour accéder à tout un réseau avec beaucoup d'outils, voir [Ligolo-ng](/posts/pivoting-with-ligolo-ng/) ; pour un seul service, une redirection est plus rapide.

D'abord, trouver ce qui écoute localement. La seconde commande montre les sockets Unix, souvent oubliées :

```bash
ss -tlnp
ss -xlp
```

## Laquelle choisir

| Vous avez | Vous voulez | Utilisez |
|---|---|---|
| Un accès SSH | un port | `ssh -L` |
| Un accès SSH | une socket Unix | `ssh -L port:/chemin` |
| Un accès SSH | tout un réseau | `ssh -D`, ou `sshuttle` |
| Un accès SSH | que la cible joigne votre machine | `ssh -R` |
| Un shell, et seul HTTP sort | un port ou un réseau | Chisel |
| Un shell | un simple relais | socat |

## Commandes rapides

**Redirection locale** : amener un service distant sur votre machine. La destination est résolue depuis le serveur SSH :

```bash
ssh -f -N -o ExitOnForwardFailure=yes -L 8080:127.0.0.1:8080 user@target
ssh -f -N -o ExitOnForwardFailure=yes -L 3306:10.10.20.5:3306 user@pivot
```

**Vers une socket Unix**, avec un chemin à la place de l'hôte et du port :

```bash
ssh -f -N -o ExitOnForwardFailure=yes -L 127.0.0.1:5432:/var/run/postgresql/.s.PGSQL.5432 user@target
psql -h 127.0.0.1 -p 5432 -U postgres
```

**Redirection distante** : rendre un port de votre machine disponible sur la cible :

```bash
ssh -N -R 4444:127.0.0.1:4444 user@target
```

**Redirection dynamique** : un proxy SOCKS vers tout un réseau :

```bash
ssh -f -N -D 1080 user@pivot
proxychains -q nmap -sT -Pn -n -p 22,80,445 10.10.20.5
```

**sshuttle** : le même résultat sans `proxychains`, si Python est présent sur le pivot :

```bash
sshuttle -r user@pivot 10.10.20.0/24
```

**Chisel** : le serveur sur votre machine, puis l'un des deux clients sur la cible :

```bash
./chisel server --reverse -p 8000
```

```bash
./chisel client <ATTACKER_IP>:8000 R:5432:127.0.0.1:5432
./chisel client <ATTACKER_IP>:8000 R:socks
```

**socat** : relayer un port, ou exposer une socket en TCP :

```bash
socat TCP-LISTEN:9000,fork,reuseaddr TCP:10.10.20.5:80
socat TCP-LISTEN:5432,bind=127.0.0.1,fork,reuseaddr UNIX-CONNECT:/var/run/postgresql/.s.PGSQL.5432
```

## Comment ça marche

SSH négocie la redirection séparément du shell. Avec `-N`, aucune commande n'est demandée : un compte dont le shell est `/usr/sbin/nologin` peut donc souvent ouvrir un tunnel, sauf si le serveur l'interdit. Un tel compte n'est pas inoffensif.

Vérifiez toujours le tunnel avant d'accuser le service :

```bash
ss -tlnp | grep 8080
curl -I http://127.0.0.1:8080
```

## Erreurs fréquentes

- **Pas de `ExitOnForwardFailure=yes`.** Si le port est déjà pris, SSH reste connecté sans tunnel, et vous testez un port vide.
- **Un scan SYN ou un ping à travers SOCKS.** Seules les connexions TCP complètes passent : utilisez `-sT -Pn`.
- **Croire que `-R` écoute sur toutes les interfaces.** Par défaut, il n'écoute que sur le localhost de la cible, tant que `GatewayPorts` n'est pas activé sur le serveur.
- **Ouvrir un relais sur `0.0.0.0` sans nécessité.** Vous exposez un service interne à tous ceux qui atteignent la machine.

## Détection et atténuation

- Dans `sshd_config`, mettre `AllowTcpForwarding no` et `AllowStreamLocalForwarding no` pour les comptes qui n'en ont pas besoin. Un shell `nologin` ne suffit pas.
- Protéger les services locaux par une authentification : `127.0.0.1` n'est plus une barrière une fois un compte compromis.
- Surveiller les processus `ssh` lancés avec `-L`, `-R` ou `-D`, et les nouveaux ports en écoute sur les serveurs.
- Inspecter le HTTP sortant : Chisel utilise une connexion WebSocket de longue durée.

## Références

- [Manuel de ssh(1)](https://man.openbsd.org/ssh)
- [Chisel](https://github.com/jpillora/chisel)
- [sshuttle](https://github.com/sshuttle/sshuttle)
