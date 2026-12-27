---
lang: fr
title: "Casser des hashs et des fichiers protégés"
permalink: /posts/cracking-hashes-and-protected-files/
date: 2026-12-27 09:40:00 +0100
categories: [OSCP Notes, Passwords]
tags: [oscp, passwords, hashcat, john]
description: "Identifier le hash, choisir le bon mode, en extraire un d'un fichier protégé, et tester des mots de passe sans verrouiller de comptes."
---

## Quand l'utiliser

Quand vous avez un hash, un fichier protégé ou une liste de comptes. Le cassage se fait sur votre machine, sans aucun bruit. Essayer des mots de passe sur un service en fait, et peut verrouiller des comptes : gardez-le pour la suite.

## Commandes rapides

Identifier, puis casser :

```bash
hashid -m hash.txt
hashcat --identify hash.txt
```

```bash
hashcat -m 1000 hashes.txt /usr/share/wordlists/rockyou.txt
hashcat -m 1000 hashes.txt /usr/share/wordlists/rockyou.txt -r /usr/share/hashcat/rules/best64.rule
hashcat -m 1000 hashes.txt --show
```

Un fichier protégé : transformez-le d'abord en hash.

```bash
ssh2john id_rsa > ssh.hash
zip2john archive.zip > zip.hash
keepass2john vault.kdbx > keepass.hash
office2john report.docx > office.hash
pdf2john protected.pdf > pdf.hash
john --wordlist=/usr/share/wordlists/rockyou.txt ssh.hash
john --show ssh.hash
```

## Comment ça marche

### Les modes Hashcat les plus utiles

| Mode | Hash | D'où il vient |
|---|---|---|
| 1000 | NT | SAM, NTDS |
| 5600 | NetNTLMv2 | Responder, authentification provoquée |
| 13100 | Kerberos TGS, RC4 | Kerberoasting |
| 18200 | Kerberos AS-REP, RC4 | AS-REP roasting |
| 2100 | Connexion de domaine en cache (DCC2) | ruche `SECURITY` |
| 1800 | sha512crypt, `$6$` | `/etc/shadow` |
| 500 | md5crypt, `$1$` | Linux anciens, équipements réseau |
| 3200 | bcrypt, `$2a$`, `$2b$`, `$2y$` | applications web |
| 13400 | KeePass | `.kdbx` |

Un hash qui commence par `$y$` est du yescrypt, le format par défaut des Debian et Ubuntu récents. John le lit avec `--format=crypt`.

### Hashs rapides et hashs lents

Un hash NT se calcule des milliards de fois par seconde sur une carte graphique, bcrypt seulement des milliers. Sur un hash rapide, prenez une grande liste et des règles. Sur un hash lent, une liste courte et bien choisie vaut mieux que tout `rockyou`.

Les mots de la cible font une bonne liste courte :

```bash
cewl -d 2 -m 5 --with-numbers -w words.txt http://corp.local/
hashcat --stdout words.txt -r /usr/share/hashcat/rules/best64.rule | sort -u > candidates.txt
```

### Hash NT ou NetNTLMv2 ?

Ils se ressemblent dans les notes et ne s'utilisent pas de la même façon. Un **hash NT** sert directement à se connecter (pass-the-hash). Une réponse **NetNTLMv2** ne répond qu'à un seul défi : on peut la casser ou la relayer, pas la réutiliser.

### Essayer des mots de passe sur un service

Lisez d'abord la politique de verrouillage, puis testez un mot de passe sur tous les comptes, jamais l'inverse :

```bash
nxc smb 10.10.10.10 -u user -p 'password' --pass-pol
nxc smb 10.10.10.10 -u users.txt -p 'Winter2026!' --continue-on-success
nxc ssh 10.10.10.20 -u users.txt -p passwords.txt --no-bruteforce --continue-on-success
```

Avec `--no-bruteforce`, la ligne 1 du premier fichier va avec la ligne 1 du second : idéal pour vérifier des couples que vous avez déjà.

## Erreurs fréquentes

- **Forcer un format sur une clé SSH.** `ssh2john` produit son propre format : laissez John le détecter.
- **Oublier les résultats précédents.** Hashcat saute un hash déjà cassé. Utilisez `--show`.
- **Garder le nom d'utilisateur dans le fichier.** Ajoutez `--username`, ou ne gardez que le hash.
- **Tester sans connaître le compteur.** Si la politique verrouille à cinq essais, restez bien en dessous et attendez la fin de la période de remise à zéro.
- **Ne pas essayer le mot de passe ailleurs.** Un mot de passe trouvé se teste une fois sur chaque compte et chaque service.

## Détection et atténuation

- Exiger des mots de passe longs et les comparer aux listes de fuites connues. La longueur compte plus que les symboles.
- Stocker les mots de passe applicatifs avec Argon2id ou bcrypt, jamais avec MD5 ou SHA-1 seuls.
- Utiliser le MFA sur les accès exposés, et un gestionnaire de mots de passe pour les comptes de service.
- Alerter sur une source qui échoue sur beaucoup de comptes : événements 4625 et 4771 sous Windows, échecs `sshd` sous Linux.

## Références

- [Hashcat : exemples de hashs](https://hashcat.net/wiki/doku.php?id=example_hashes)
- [John the Ripper](https://www.openwall.com/john/)
- [MITRE ATT&CK T1110 : Brute Force](https://attack.mitre.org/techniques/T1110/)
