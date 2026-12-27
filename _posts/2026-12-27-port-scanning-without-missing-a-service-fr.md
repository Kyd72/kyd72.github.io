---
lang: fr
title: "Scanner les ports sans rater un service"
permalink: /posts/port-scanning-without-missing-a-service/
date: 2026-12-27 08:00:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, nmap, rustscan, enumeration]
description: "Un scan TCP en deux passes, les ports UDP à vérifier, et les réglages qui font rater des ports à un scan rapide."
---

## Quand l'utiliser

Tout au début, sur chaque machine. Un port raté ici est un service que vous ne regarderez jamais, et le temps perdu ensuite dépasse largement les quelques minutes gagnées.

## Commandes rapides

Trouver d'abord tous les ports TCP ouverts, puis lancer les scripts et la détection de version sur ces seuls ports :

```bash
export IP=10.10.10.10
nmap -p- --min-rate 2000 -Pn -n --open $IP -oN ports.txt
PORTS=$(grep -oP '^\d+(?=/tcp)' ports.txt | paste -sd,)
nmap -p "$PORTS" -sC -sV -Pn $IP -oA tcp
```

La même idée en une commande avec RustScan. Tout ce qui suit `--` est transmis à Nmap :

```bash
rustscan -b 500 -t 2000 -a $IP -- -sC -sV -Pn -oN tcp.txt
```

L'UDP, dans un second terminal pendant la lecture des résultats TCP :

```bash
sudo nmap -sU --top-ports 50 -Pn $IP -oN udp.txt
sudo nmap -sU -sV -p 53,69,123,161,500 -Pn $IP -oN udp-services.txt
```

## Comment ça marche

La détection de version et les scripts de Nmap sont lents : les lancer sur 65 535 ports fait perdre du temps. Séparer le travail garde la couverture complète et réserve la partie lente aux ports qui répondent.

L'UDP est différent : un port ouvert reste souvent muet, donc Nmap doit attendre et réessayer. C'est pourquoi un scan UDP complet vaut rarement le coup, contrairement à une courte liste.

| Port UDP | Service | Intérêt |
|---|---|---|
| 53 | DNS | transfert de zone, noms de machines |
| 69 | TFTP | fichiers lisibles sans authentification |
| 123 | NTP | l'heure, utile pour Kerberos |
| 161 | SNMP | processus, utilisateurs, parfois des mots de passe en argument |
| 500 | IKE | une terminaison VPN IPsec |

Le TTL d'une réponse donne un premier indice sur le système : environ 64 pour Linux, environ 128 pour Windows, moins un par routeur traversé. Deux services sur la même adresse avec des TTL différents laissent penser que l'un des deux est redirigé vers une autre machine.

### Quand un pare-feu filtre sur le port source

D'anciennes règles laissent passer le trafic qui vient du port 53, en supposant que c'est du DNS. C'est rapide à tester sur un port filtré :

```bash
sudo nmap -sS -Pn -n -p 50000 --source-port 53 $IP
ncat -nv --source-port 53 $IP 50000
```

## Erreurs fréquentes

- **Trop vite.** Un lot trop grand et un délai trop court font rater des ports sur une liaison lente. Avec RustScan, baissez `-b` et montez `-t` ; avec Nmap, baissez `--min-rate`. Si un résultat paraît maigre, rescannez lentement avant de continuer.
- **Pas de `-Pn`.** Une machine qui ignore le ping est déclarée éteinte et sautée.
- **Oublier l'UDP.** SNMP justifie à lui seul le second scan.
- **`-oN` avant le `--` dans RustScan.** C'est une option de Nmap, elle va après.

## Détection et atténuation

- Un scan complet est bruyant : une source qui touche des centaines de ports en quelques secondes fait une règle de pare-feu ou d'IDS simple et fiable.
- Filtrer sur l'état de la connexion, jamais sur le seul port source.
- Fermer ou restreindre SNMP, et utiliser SNMPv3 là où il est nécessaire.

## Références

- [Guide de référence Nmap](https://nmap.org/book/man.html)
- [RustScan](https://github.com/bee-san/RustScan)
