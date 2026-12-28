---
lang: fr
title: "Android : ce qui reste sur le téléphone"
permalink: /posts/android-what-stays-on-the-phone/
date: 2026-12-28 11:00:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, storage, privacy]
description: "Regarder avant, pendant et après la déconnexion. Préférences, bases, journaux et sauvegardes, avec qui peut vraiment lire chacun."
---

## Quand l'utiliser

Après avoir utilisé l'application normalement avec un compte de test. Une application tout juste installée n'a rien à montrer.

## Commandes rapides

Sur un émulateur ou un téléphone rooté :

```bash
adb root
adb shell ls -laR /data/data/com.example.app | head -60
adb shell 'cat /data/data/com.example.app/shared_prefs/*.xml'
adb pull /data/data/com.example.app ./data-after-login
```

Sans root, si l'application est `debuggable` :

```bash
adb shell run-as com.example.app ls -laR
```

Déconnectez-vous, recopiez vers `data-after-logout`, puis comparez :

```bash
find data-after-login -type f -exec file {} + | grep -i sqlite
sqlite3 data-after-login/databases/app.db '.tables' '.schema'
grep -rlaE 'eyJ[A-Za-z0-9_-]{10,}|passw|<TEST_EMAIL>' data-after-login
diff -rq data-after-login data-after-logout
```

Mettre une valeur reconnaissable dans le compte de test (courriel, nom) facilite beaucoup la recherche.

## Comment ça marche

Chaque application a un dossier privé que les autres ne peuvent pas lire. La question n'est donc pas seulement « est-ce chiffré ? » mais **qui peut l'atteindre**.

| Endroit | Qui peut le lire | Gravité d'un mot de passe en clair |
|---|---|---|
| dossier privé | root, ou qui prend un téléphone déverrouillé et vulnérable | moyenne |
| stockage externe | selon la version, d'autres applications | élevée |
| journaux | un ordinateur connecté, et les rapports d'erreur envoyés ailleurs | moyenne à élevée |
| sauvegarde | qui détient la sauvegarde | élevée |

### Après la déconnexion

C'est le meilleur test de cette note. Un jeton qui reste sur le téléphone **et** marche encore sur le serveur est une vraie faille. Essayez-le avec `curl` avant d'écrire.

### Les journaux

```bash
adb logcat -c
adb logcat --pid=$(adb shell pidof -s com.example.app) | tee app.log
```

Connectez-vous, faites un paiement, provoquez une erreur. Depuis Android 4.1, les applications ordinaires ne lisent plus les journaux des autres. Mais les outils de collecte d'erreurs les envoient à un tiers.

### Le stockage externe

```bash
adb shell ls -laR /sdcard/Android/data/com.example.app /sdcard/Download
```

### Les sauvegardes

```bash
adb backup -f app.ab com.example.app
ls -l app.ab
```

Pour une application qui vise la version 31 ou plus, `adb backup` ne prend plus ses données, sauf si elle est `debuggable`. Un fichier presque vide est donc normal. La sauvegarde dans le cloud et le transfert entre téléphones, eux, existent toujours, avec leurs propres règles.

### Le Keystore

Le Keystore garde des clés, pas des données. Ses clés ne sortent pas, mais une application sous votre contrôle peut les **utiliser**. Trouver des données chiffrées à côté d'une clé écrite dans le code est en revanche une faille.

## Erreurs fréquentes

- **Présenter comme critique toute donnée lisible en root.** Un attaquant root a déjà beaucoup. Expliquez le scénario réaliste.
- **Oublier les fichiers `-wal`.** Les données récentes d'une base SQLite sont là : copiez tout le dossier.
- **Ne regarder qu'une fois.** Comparez avant, pendant et après.
- **Garder les copies.** Elles contiennent des données personnelles, même dans un test.

## Détection et atténuation

- Ne pas stocker ce qu'on peut redemander. Ne jamais stocker un mot de passe.
- Chiffrer le jeton de session avec une clé du Keystore, et le révoquer **sur le serveur** à la déconnexion.
- Retirer les journaux détaillés de la version de production.
- Exclure les données sensibles des sauvegardes :

```xml
<data-extraction-rules>
  <cloud-backup>
    <exclude domain="sharedpref" path="session.xml" />
  </cloud-backup>
  <device-transfer>
    <exclude domain="sharedpref" path="session.xml" />
  </device-transfer>
</data-extraction-rules>
```

- Protéger les écrans sensibles avec `FLAG_SECURE`, qui empêche les captures et l'aperçu dans les applications récentes.

## Références

- [Android : stockage des données](https://developer.android.com/training/data-storage)
- [Android : sauvegarde et règles d'extraction](https://developer.android.com/identity/data/autobackup)
- [MITRE ATT&CK T1409 : Stored Application Data](https://attack.mitre.org/techniques/T1409/)
