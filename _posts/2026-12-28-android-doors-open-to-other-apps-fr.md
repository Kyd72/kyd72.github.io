---
lang: fr
title: "Android : les portes ouvertes aux autres applications"
permalink: /posts/android-doors-open-to-other-apps/
date: 2026-12-28 10:40:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, ipc, deeplinks]
description: "Écrans, services, fournisseurs de données et liens : ce qu'une autre application peut demander, et pourquoi tester en root donne de faux résultats."
---

## Quand l'utiliser

Quand [le manifeste](/posts/android-reading-an-apk/) contient `exported="true"` ou des liens (`android:scheme`). Le scénario à garder en tête : la victime installe une application d'apparence innocente, ou clique sur un lien dans une page.

## Commandes rapides

D'abord, abandonnez les droits root sur l'appareil de test :

```bash
adb unroot
adb shell id
adb shell dumpsys package com.example.app | sed -n '/Activity Resolver/,/Permissions/p'
```

`id` doit afficher `shell`. Ensuite, un écran :

```bash
adb shell am start -n com.example.app/.SettingsActivity
adb shell am start -n com.example.app/.TransferActivity --es amount 10 --ez confirmed true
```

Un lien :

```bash
adb shell am start -a android.intent.action.VIEW -d 'example://reset?token=test' com.example.app
adb shell pm get-app-links com.example.app
```

Un fournisseur de données :

```bash
adb shell content query --uri content://com.example.app.provider/users
adb shell "content query --uri content://com.example.app.provider/users --where \"1=1\""
adb shell content read --uri 'content://com.example.app.files/..%2F..%2Fshared_prefs%2Fsession.xml'
```

Un récepteur et un service :

```bash
adb shell am broadcast -n com.example.app/.SyncReceiver --es url https://10.10.14.5/
adb shell am start-foreground-service -n com.example.app/.ExportService
```

## Comment ça marche

Une application est faite de composants. Chacun peut être **exporté**, c'est-à-dire appelable par les autres applications :

| Composant | Rôle | Risque s'il est exporté |
|---|---|---|
| Activity | un écran | saute l'écran de connexion ou de confirmation |
| Service | tâche de fond | lance une action imprévue |
| Receiver | réagit à un message | accepte un faux message |
| Provider | partage des données | lecture, injection SQL, lecture de fichiers |

### Pourquoi sans root ?

En root, le système ne vous refuse rien : `am start` ouvre même les écrans non exportés. Vous rapporteriez une faille qu'aucune vraie application ne pourrait exploiter.

### Par défaut

Avant la version cible 31, un composant avec un `intent-filter` était exporté **sans le dire**. À partir de 31, le développeur doit l'écrire explicitement. Pour une ancienne application, regardez donc aussi les filtres.

### Les écrans

Un écran exporté n'est un problème que s'il montre quelque chose sans vérifier la session. Notez ce qui s'affiche : un écran vide qui demande une connexion est un comportement correct.

### Les liens

Un lien peut être déclenché depuis une page web. Demandez-vous ce qu'il fait de ses paramètres : charge-t-il une URL dans une [WebView](/posts/android-webviews-when-a-page-talks-to-the-app/) ? valide-t-il une action sans demander ?

| Sorte | Exemple | Une autre application peut-elle le revendiquer ? |
|---|---|---|
| schéma personnalisé | `example://reset` | **oui** |
| lien vérifié (App Link) | `https://corp.local/reset` | non, si la vérification réussit |

Un code de connexion ou un jeton de réinitialisation ne doit jamais passer par un schéma personnalisé sans protection supplémentaire (PKCE).

### Les fournisseurs

`--where` entre dans la requête SQL. Si une apostrophe provoque une erreur SQL, cherchez une [injection](/posts/sql-injection-by-hand/). Pour lire un fichier, `/` s'encode en `%2F` : c'est ce qui contourne beaucoup de contrôles.

## Erreurs fréquentes

- **Rapporter tous les composants exportés.** L'écran principal doit l'être. Décrivez ce qu'on obtient.
- **Oublier que `shell` a plus de droits qu'une application ordinaire.** Pour être certain, reproduisez avec une petite application de test.
- **Envoyer un broadcast sans nom de composant.** Depuis Android 8, beaucoup sont ignorés. Nommez la cible avec `-n`.

## Détection et atténuation

```xml
<activity android:name=".SettingsActivity" android:exported="false" />

<provider android:name=".UserProvider"
          android:authorities="com.example.app.provider"
          android:exported="true"
          android:permission="com.example.permission.READ_USERS" />

<permission android:name="com.example.permission.READ_USERS"
            android:protectionLevel="signature" />
```

- Ne rien exporter par défaut. Si un partage est nécessaire entre vos propres applications, exiger une permission de niveau `signature`.
- Vérifier la session dans **chaque** écran, et traiter toute valeur reçue comme l'entrée d'un inconnu.
- Dans les fournisseurs, utiliser des paramètres `?` pour les requêtes, et vérifier le chemin canonique des fichiers.
- Préférer les liens vérifiés, et demander confirmation avant toute action.

## Références

- [Android : composants exportés](https://developer.android.com/privacy-and-security/risks/android-exported)
- [Android : App Links](https://developer.android.com/training/app-links)
- [Android : traversée de chemin](https://developer.android.com/privacy-and-security/risks/path-traversal)
