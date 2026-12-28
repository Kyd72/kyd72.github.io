---
lang: fr
title: "Tester une application mobile : par où commencer"
permalink: /posts/mobile-app-test-where-to-start/
date: 2026-12-28 10:00:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, android, ios, methodology, masvs]
description: "Deux surfaces, une technologie à identifier d'abord, et les huit catégories OWASP qui donnent sa structure au rapport."
---

## Quand l'utiliser

Au tout début d'un test mobile, avant d'ouvrir un décompilateur. Vingt minutes ici évitent une journée avec les mauvais outils.

## Commandes rapides

Avec quoi l'application est-elle faite ? Android, puis iOS :

```bash
unzip -l app.apk | grep -iE 'libflutter|libapp\.so|index\.android\.bundle|libhermes|assets/www/|libmonodroid|classes.*\.dex'
unzip -l app.ipa | grep -iE 'Flutter\.framework|main\.jsbundle|hermes|/www/|\.dll'
```

Si l'application est installée sur votre téléphone de test au lieu d'être fournie :

```bash
adb shell pm list packages -3
adb shell pm path com.example.app
adb pull /data/app/<PATH>/base.apk
```

Quand `pm path` affiche plusieurs fichiers (*split APKs*), prenez-les tous : les bibliothèques natives sont souvent dans un fichier à part.

## Comment ça marche

### Deux surfaces

| Surface | Qui la contrôle | Ce qu'on cherche |
|---|---|---|
| l'application, sur le téléphone | l'attaquant | données laissées, portes ouvertes, secrets dans le code |
| [l'API derrière](/posts/the-api-behind-a-mobile-app/) | l'entreprise | l'accès aux données des autres |

Tout ce qui est dans le téléphone peut être lu et modifié. Un contrôle fait **seulement** dans l'application ne protège rien. Les failles les plus graves sont donc en général côté serveur.

### La technologie décide de la méthode

| Indice | Technologie | Où est la logique |
|---|---|---|
| `classes.dex` seul | Android natif | Java ou Kotlin, lisible avec jadx |
| `libapp.so`, `libflutter.so` | Flutter | code natif compilé |
| `index.android.bundle`, `main.jsbundle` | React Native | JavaScript, ou bytecode Hermes |
| `assets/www/` | Cordova, Ionic | HTML et JavaScript lisibles |
| `libmonodroid`, `.dll` | Xamarin, .NET | bibliothèques .NET |

Toutes les applications Android contiennent un `classes.dex` : sa présence seule ne prouve rien.

### Les huit catégories

OWASP MASVS dit **quoi** vérifier, et MASTG **comment** :

| Catégorie | Question |
|---|---|
| STORAGE | que reste-t-il sur le téléphone ? |
| CRYPTO | les clés et algorithmes sont-ils bien choisis ? |
| AUTH | qui vérifie l'identité, et où ? |
| NETWORK | peut-on lire le trafic ? |
| PLATFORM | que peut demander une autre application ? |
| CODE | versions, dépendances, traitement des entrées |
| RESILIENCE | est-ce difficile à analyser ou à modifier ? |
| PRIVACY | collecte-t-on plus que nécessaire ? |

PRIVACY est arrivée avec la version 2.1. Beaucoup de listes en affichent encore sept.

### Un ordre conseillé

1. Lire l'application : [Android](/posts/android-reading-an-apk/) ou [iOS](/posts/ios-reading-an-ipa/).
2. L'utiliser normalement, avec un compte de test, en notant chaque fonction.
3. [Intercepter le trafic](/posts/android-traffic-and-certificate-pinning/).
4. Tester l'API. **C'est là qu'il faut passer le plus de temps.**
5. Regarder [ce qui reste sur le téléphone](/posts/android-what-stays-on-the-phone/), après usage.
6. Tester les portes ouvertes aux autres applications.

## Erreurs fréquentes

- **Présenter une protection contournée comme une faille critique.** La détection de root ou l'épinglage se contournent toujours sur un téléphone que vous contrôlez. Ce qui compte, c'est ce que cela permet ensuite.
- **Tester sans deux comptes.** Impossible de prouver l'accès aux données d'un autre.
- **Ne tester qu'une version.** Android et iOS utilisent souvent des routes différentes, avec des contrôles différents.
- **Installer l'application sur votre téléphone personnel.**

## Détection et atténuation

- Placer sur le serveur toute décision qui compte : prix, rôle, limite, propriété.
- Considérer comme publique toute clé présente dans l'application.
- Demander de la résilience (RESILIENCE) selon le risque : utile pour une application de paiement, secondaire ailleurs.
- Refaire une analyse automatique à chaque version, par exemple avec MobSF, et un test manuel pour les changements importants.

## Références

- [OWASP MASVS](https://mas.owasp.org/MASVS/)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [MobSF](https://github.com/MobSF/Mobile-Security-Framework-MobSF)
