---
lang: fr
title: "Android : lire un APK"
permalink: /posts/android-reading-an-apk/
date: 2026-12-28 10:30:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, static-analysis, reverse-engineering]
description: "Le manifeste d'abord, puis le code : quoi chercher, dans quel ordre, et ce qui n'est pas une faille."
---

## Quand l'utiliser

Dès que vous avez le fichier. Aucun téléphone n'est nécessaire, et rien ne peut être cassé : vous pouvez commencer avant d'avoir accès à l'environnement de test.

## Commandes rapides

```bash
apktool d app.apk -o decoded
jadx -d src app.apk
apksigner verify --print-certs -v app.apk
```

apktool donne le manifeste et les ressources exacts. jadx donne du Java lisible. Ils se complètent.

Le manifeste :

```bash
grep -oE 'android:(debuggable|allowBackup|usesCleartextTraffic|networkSecurityConfig)="[^"]*"' decoded/AndroidManifest.xml
grep -E 'exported="true"' decoded/AndroidManifest.xml
grep -E 'uses-permission' decoded/AndroidManifest.xml
grep -E 'minSdkVersion|targetSdkVersion' decoded/apktool.yml
```

Les secrets et la cryptographie :

```bash
grep -rniE 'api[_-]?key|secret|passw|bearer|private_key' decoded/res/values/strings.xml decoded/assets
grep -rnE 'AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|-----BEGIN' decoded src/sources
grep -rnE 'SecretKeySpec|"AES/ECB|"DES|MD5|IvParameterSpec|new Random\(' src/sources
```

## Comment ça marche

Un APK est une archive ZIP :

| Fichier | Contenu |
|---|---|
| `AndroidManifest.xml` | permissions, écrans, services : la carte de l'application |
| `classes*.dex` | le code |
| `res/`, `resources.arsc` | textes, configuration |
| `assets/` | fichiers libres, parfois de la configuration ou du JavaScript |
| `lib/` | bibliothèques natives, par processeur |

### Lire le manifeste

| Réglage | Pourquoi le regarder |
|---|---|
| `debuggable="true"` | qui tient le téléphone peut lire ses données. Jamais en production |
| `exported="true"` | une autre application peut appeler ce composant, voir [les portes ouvertes](/posts/android-doors-open-to-other-apps/) |
| `usesCleartextTraffic="true"` | échanges non chiffrés autorisés |
| `allowBackup` | dépend de la version, voir [ce qui reste sur le téléphone](/posts/android-what-stays-on-the-phone/) |
| `minSdkVersion` | anciennes versions acceptées, donc anciennes faiblesses aussi |
| `targetSdkVersion` | décide quelles protections sont actives par défaut |

`targetSdkVersion` est la ligne la plus oubliée. Le même manifeste n'a pas le même sens avec la cible 28 et la cible 34.

### La configuration réseau

Le fichier nommé par `networkSecurityConfig` dit quels certificats sont acceptés, et déclare l'épinglage s'il y en a un :

```xml
<network-security-config>
  <domain-config cleartextTrafficPermitted="false">
    <domain includeSubdomains="true">api.corp.local</domain>
    <pin-set>
      <pin digest="SHA-256">...</pin>
      <pin digest="SHA-256">...</pin>
    </pin-set>
  </domain-config>
</network-security-config>
```

Si vous voyez `<certificates src="user" />` en dehors de `debug-overrides`, l'application fait confiance aux certificats ajoutés par l'utilisateur.

### Lire le code

Partez de ce que vous voyez à l'écran. Trouvez un message d'erreur dans `strings.xml`, puis le code qui l'utilise : vous arrivez directement à la fonction intéressante.

Si les noms sont `a.b.c`, le code a été obfusqué. Les textes, les URL et les appels à Android restent lisibles.

### La cryptographie

Une clé écrite dans le code n'est pas une clé : tout le monde l'a. Suivez `SecretKeySpec` pour voir d'où elle vient. Le mode ECB et un vecteur d'initialisation fixe sont les deux autres erreurs fréquentes.

## Erreurs fréquentes

- **Rapporter tout ce qu'affiche un scanner.** MD5 utilisé pour nommer un fichier de cache n'est pas une faille.
- **Rapporter chaque clé Google comme une fuite.** Vérifiez ce qu'elle permet, voir [l'API](/posts/the-api-behind-a-mobile-app/).
- **Ne chercher que dans le Java.** Regardez dans `assets/` et dans les bibliothèques natives avec `strings`.
- **Croire un code décompilé qui semble absurde.** jadx se trompe : comparez avec le smali produit par apktool.

## Détection et atténuation

- Retirer tout secret de l'application. Si un service tiers est nécessaire, passer par votre serveur.
- Créer les clés dans l'Android Keystore, sur le téléphone, au lieu de les livrer.
- Activer R8 pour retirer le code inutile et les noms. C'est un ralentissement, pas une protection.
- Chercher les secrets automatiquement avant chaque version, sur l'**APK final** et pas seulement le dépôt.

## Références

- [Android : conseils de sécurité](https://developer.android.com/privacy-and-security/security-tips)
- [Android : configuration de sécurité réseau](https://developer.android.com/privacy-and-security/security-config)
- [jadx](https://github.com/skylot/jadx)
