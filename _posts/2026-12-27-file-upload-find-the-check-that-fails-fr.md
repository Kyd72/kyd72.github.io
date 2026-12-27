---
lang: fr
title: "Envoi de fichiers : trouver le contrôle qui cède"
permalink: /posts/file-upload-find-the-check-that-fails/
date: 2026-12-27 09:30:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, file-upload]
description: "Tester l'extension, le type et le contenu un par un, trouver où arrive le fichier, et savoir pourquoi il s'exécute ou non."
---

## Quand l'utiliser

Dès qu'une application accepte un fichier : avatar, pièce jointe, import, thème ou extension. Deux questions décident de tout : puis-je choisir l'extension, et le serveur exécute-t-il ce qui se trouve dans ce dossier ?

## Commandes rapides

Commencez par un fichier inoffensif. Si la page affiche `1337`, le serveur exécute du PHP à cet endroit :

```bash
printf '<?php echo 7*191; ?>' > probe.php
curl -s -F 'file=@probe.php;type=image/png' http://10.10.10.10/upload.php
curl -s http://10.10.10.10/uploads/probe.php
```

Changez ensuite une seule chose à la fois dans le nom :

```text
probe.php
probe.phtml
probe.pHp
probe.php.png
probe.png.php
probe.php5
probe.phar
```

Puis dans le contenu, quand l'application vérifie à quoi ressemble le fichier :

```bash
printf 'GIF89a<?php echo 7*191; ?>' > probe.gif
exiftool -Comment='<?php echo 7*191; ?>' photo.jpg -o probe.jpg
```

## Comment ça marche

Une application combine en général plusieurs contrôles, et chacun cède à sa façon. Tout changer d'un coup empêche de savoir lequel vous bloque.

| Contrôle | Comment le reconnaître | Quoi essayer |
|---|---|---|
| JavaScript seul | refus sans requête envoyée | envoyer la requête directement |
| `Content-Type` | accepté quand seul l'en-tête change | déclarer un type d'image |
| Extensions interdites | `.php` refusé, inconnues acceptées | d'autres extensions que le serveur exécute |
| Extensions autorisées | tout ce qui est inconnu est refusé | double extension, configuration du serveur |
| Octets de signature | refusé si le début ne ressemble pas à une image | `GIF89a`, ou un commentaire dans une vraie image |
| Image réencodée | le commentaire disparaît | un autre vecteur : le contenu est reconstruit |

Connaître la liste des extensions compte plus que l'astuce : `.phtml` s'exécute sur beaucoup de configurations Apache, `.php5` sur certaines seulement, et `shell.php.png` uniquement quand le serveur est mal configuré.

### Quand seules les images passent

- **Apache avec `AllowOverride`** : un fichier `.htaccess` accepté dans le dossier d'envoi peut déclarer que les images sont du PHP :

```apache
AddType application/x-httpd-php .png
```

- **Une inclusion de fichiers ailleurs** sur le site exécute le PHP caché dans une image valide, quelle que soit son extension. Voir [la note sur l'inclusion de fichiers](/posts/file-inclusion-from-reading-to-execution/).
- **Un SVG** est du XML et peut contenir un script : cela donne un XSS stocké, pas du code sur le serveur.

### Retrouver le fichier

Regardez la page qui l'affiche, puis la réponse à l'envoi. Si le nom est modifié, le code source ou un motif prévisible (date, hash du nom) peut le donner. Un fichier que vous ne pouvez pas atteindre ne vaut rien à lui seul.

## Erreurs fréquentes

- **Envoyer un shell complet en premier.** Un fichier de test apprend la même chose sans déclencher l'antivirus.
- **Utiliser du PHP partout.** IIS attend du `.aspx`, Tomcat un `.war`.
- **Prendre l'affichage du code pour une réussite.** Si le navigateur montre votre code PHP, le fichier est là mais le dossier ne l'exécute pas.
- **Laisser des fichiers derrière soi.** Notez chaque envoi et supprimez-le à la fin.

## Détection et atténuation

- Autoriser une courte liste d'extensions, renommer les fichiers avec un nom aléatoire, et les stocker hors de la racine web ou sur un autre domaine.
- Désactiver l'exécution de scripts et `AllowOverride` dans le dossier d'envoi. Cette seule règle arrête la plupart des cas.
- Réencoder les images, et tenir à jour les bibliothèques qui les traitent.
- Alerter sur les extensions de script dans les dossiers d'envoi, et sur un processus du serveur web qui lance un shell.

## Références

- [OWASP File Upload Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/File_Upload_Cheat_Sheet.html)
- [CWE-434 : Unrestricted Upload](https://cwe.mitre.org/data/definitions/434.html)
- [MITRE ATT&CK T1505.003 : Web Shell](https://attack.mitre.org/techniques/T1505/003/)
