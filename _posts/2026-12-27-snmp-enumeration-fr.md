---
lang: fr
title: "SNMP : le service UDP qui en dit trop"
permalink: /posts/snmp-enumeration/
date: 2026-12-27 10:10:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, snmp, enumeration, udp]
description: "Trouver une chaîne de communauté, lire les utilisateurs, les processus et leurs arguments, et regarder les scripts exposés par l'agent."
---

## Quand l'utiliser

Quand le port UDP 161 répond. Un scan TCP ne le montre jamais, c'est pourquoi on le rate si souvent.

## Commandes rapides

```bash
sudo nmap -sU -p 161 --open -sV 10.10.10.0/24
onesixtyone -c /usr/share/seclists/Discovery/SNMP/snmp.txt 10.10.10.10
snmpbulkwalk -v2c -c public 10.10.10.10 > snmp.txt
grep -iE "passw|secret|token|key" snmp.txt
```

Puis les trois branches les plus utiles : arguments des processus, scripts ajoutés par l'administrateur, utilisateurs Windows.

```bash
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.2.1.25.4.2.1.5
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.4.1.8072.1.3.2
snmpwalk -v2c -c public 10.10.10.10 1.3.6.1.4.1.77.1.2.25
```

## Comment ça marche

SNMP présente la machine comme un arbre de numéros, les OID. En versions 1 et 2c, la seule protection est la chaîne de communauté, un mot de passe envoyé en clair. `public` reste une valeur courante pour l'accès en lecture.

| OID | Contenu |
|---|---|
| `1.3.6.1.2.1.1` | système, nom, contact, emplacement |
| `1.3.6.1.2.1.25.4.2.1.2` | noms des processus |
| `1.3.6.1.2.1.25.4.2.1.5` | **arguments** des processus |
| `1.3.6.1.2.1.25.6.3.1.2` | logiciels installés |
| `1.3.6.1.2.1.6.13.1.3` | ports TCP locaux |
| `1.3.6.1.2.1.4.22.1.3` | voisins vus par ARP |
| `1.3.6.1.4.1.77.1.2.25` | utilisateurs Windows |
| `1.3.6.1.4.1.8072.1.3.2` | scripts déclarés avec `extend` (Net-SNMP) |

### Pourquoi les arguments comptent

Un processus lancé avec `--password=...` montre son mot de passe à quiconque peut lire cette branche. `snmp-check` donne un résumé propre mais ne montre pas tout : gardez le parcours complet dans un fichier et cherchez dedans.

### Les scripts extend

Avec `extend`, un administrateur ajoute le résultat d'une commande à l'arbre. La réponse contient la commande, son chemin et sa sortie. Si la communauté a aussi un accès en **écriture**, ce même mécanisme peut exécuter une commande sur le serveur : c'est un constat critique à signaler.

### Des noms au lieu des numéros

`Unknown Object Identifier` signifie que les fichiers MIB manquent. Les numéros marchent toujours. Pour avoir les noms sous Kali :

```bash
sudo apt install snmp-mibs-downloader
sudo download-mibs
sudo sed -i 's/^mibs :/#mibs :/' /etc/snmp/snmp.conf
```

## Erreurs fréquentes

- **S'arrêter à `public`.** Essayez une liste, puis les noms de l'entreprise et de la machine.
- **Se fier à `open|filtered`.** En UDP, l'absence de réponse ne prouve rien. `onesixtyone` tranche.
- **Un seul relevé.** La liste des processus change : relancez plusieurs fois la branche des arguments pour attraper une tâche planifiée.
- **Oublier la réutilisation.** Une chaîne de communauté personnalisée peut aussi servir de mot de passe ailleurs.

## Détection et atténuation

- Désactiver SNMP là où il ne sert pas. Ailleurs, passer à la version 3 avec authentification et chiffrement (`authPriv`).
- Si la 2c est inévitable : une communauté longue, en lecture seule, limitée à l'adresse du serveur de supervision et aux branches utiles.
- Ne jamais mettre un mot de passe dans une ligne de commande. Utiliser un fichier protégé ou une variable d'environnement.
- Alerter sur les requêtes SNMP qui ne viennent pas de la supervision, et sur les séries de communautés refusées.

## Références

- [Net-SNMP : snmpd.conf et la directive extend](https://www.net-snmp.org/docs/man/snmpd.conf.html)
- [onesixtyone](https://github.com/trailofbits/onesixtyone)
- [MITRE ATT&CK T1602.001 : SNMP (MIB Dump)](https://attack.mitre.org/techniques/T1602/001/)
