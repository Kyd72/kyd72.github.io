---
lang: fr
title: "Lire une sortie LinPEAS en cinq minutes"
permalink: /posts/reading-linpeas-output-in-five-minutes/
date: 2026-12-27 08:20:00 +0100
categories: [OSCP Notes, Privilege Escalation]
tags: [oscp, linux, privilege-escalation, linpeas]
description: "L'ordre dans lequel lire LinPEAS, trois questions pour trier chaque résultat, et ce qu'on peut ignorer."
---

## Quand l'utiliser

Après un premier shell sur une machine Linux. LinPEAS affiche des milliers de lignes, et le risque n'est pas le temps passé sur le bruit : c'est de faire défiler la seule ligne qui compte.

## Commandes rapides

```bash
sudo -l
./linpeas.sh -a | tee linpeas.txt
sed -r 's/\x1b\[[0-9;]*m//g' linpeas.txt > clean.txt
grep -iE 'NOPASSWD|env_keep|SETENV' clean.txt
grep -iE 'cap_(setuid|dac_override|dac_read_search|sys_admin)' clean.txt
```

Les mêmes vérifications à la main, utiles quand on ne peut lancer aucun script :

```bash
find / -perm -4000 -type f 2>/dev/null
getcap -r / 2>/dev/null
cat /etc/crontab; ls -la /etc/cron.d; systemctl list-timers --all
find /etc /opt /usr/local -writable -type f 2>/dev/null
```

## Comment ça marche

Ne lisez pas de haut en bas. Le rouge sur jaune marque ce que l'outil considère comme un chemin très probable : commencez par là, puis suivez cet ordre :

| Ordre | Section | Ce qu'on cherche |
|---|---|---|
| 1 | Droits sudo | une commande autorisée en root, à vérifier sur GTFOBins |
| 2 | Fichiers SUID et SGID | un binaire inhabituel, ou présent sur GTFOBins |
| 3 | Capabilities | `cap_setuid` ou `cap_dac_*` sur un interpréteur |
| 4 | Crons, timers, services | un script lancé par root que vous pouvez modifier |
| 5 | Fichiers modifiables | `/etc/passwd`, fichiers d'unité, dossiers du `PATH` de root |
| 6 | Identifiants | historiques, configuration des applications, clés SSH |
| 7 | Groupes | `docker`, `lxd`, `disk` |
| 8 | Versions du noyau et de sudo | dernier recours |

### Trois questions pour chaque résultat

1. **Est-ce que je le contrôle ?** Droit d'écriture sur le fichier, ou droit sudo dessus.
2. **Est-ce que ça s'exécute en root, ou avec un autre compte utile ?**
3. **Est-ce que je peux le déclencher ?** Le lancer, attendre le timer, ou attendre un redémarrage.

Trois fois oui, c'est un chemin. Un seul non en fait une piste secondaire : notez-la et avancez.

### Ce qu'on peut en général ignorer

- Les binaires SUID standards comme `passwd`, `su`, `mount` ou `chsh`.
- Les fichiers par défaut de `/etc/cron.daily`, quand ils ne sont pas modifiables.
- Les sections « Analyzing … files » sans rien en dessous.
- Les listes de paquets vulnérables fondées sur le seul numéro de version : les distributions corrigent sans changer la version d'origine.
- Les sections macOS et cloud sur une machine qui n'est ni l'un ni l'autre.

## Erreurs fréquentes

- **Commencer par un exploit noyau.** Il peut faire planter la machine. Épuisez d'abord les erreurs de configuration.
- **Se fier à la seule couleur.** Vérifiez à la main avant d'agir.
- **Ne lire que la liste statique des crons.** `pspy` montre ce que root lance vraiment, y compris les tâches que vous ne pouvez pas lire.
- **Négliger les identifiants.** Un mot de passe trouvé dans un fichier de configuration et réutilisé avec `su` est souvent le chemin le plus court.

## Détection et atténuation

- Donner sudo sur des commandes précises, jamais sur un éditeur, un interpréteur ou un caractère générique.
- Auditer régulièrement les fichiers SUID et les capabilities, et comparer à une liste de référence.
- Les scripts lancés par root doivent appartenir à root, dans des dossiers que seul root peut modifier.
- Considérer l'appartenance à `docker`, `lxd` ou `disk` comme un accès root.
- Une rafale de `find` sur tout le disque par un compte de service est un bon signal pour `auditd` ou un EDR.

## Références

- [PEASS-ng (LinPEAS)](https://github.com/peass-ng/PEASS-ng)
- [GTFOBins](https://gtfobins.github.io/)
- [pspy](https://github.com/DominicBreuker/pspy)
