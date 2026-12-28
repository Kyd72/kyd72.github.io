---
lang: fr
title: "iOS : les fichiers et le Keychain"
permalink: /posts/ios-files-and-keychain/
date: 2026-12-28 11:40:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, storage, keychain, privacy]
description: "Les préférences ne sont pas un coffre, le Keychain a plusieurs niveaux de protection, et certains secrets survivent à la désinstallation."
---

## Quand l'utiliser

Après un usage normal de l'application, sur un [appareil de test](/posts/ios-traffic-and-test-device/), et de nouveau après la déconnexion.

## Commandes rapides

À l'invite d'objection :

```text
env
ios nsuserdefaults get
ios keychain dump
ios cookies get
ls
```

Ou en copiant le dossier de l'application, dont le chemin est donné par `env` :

```bash
scp -P 2222 -r 'mobile@127.0.0.1:/var/mobile/Containers/Data/Application/<UUID>' ./data-after-login
find data-after-login -name '*.plist' -exec sh -c 'echo "== $1"; plistutil -i "$1"' _ {} \;
find data-after-login -type f -exec file {} + | grep -i sqlite
grep -rlaE 'eyJ[A-Za-z0-9_-]{10,}|<TEST_EMAIL>' data-after-login
```

## Comment ça marche

| Endroit | À quoi il sert | Un secret ici ? |
|---|---|---|
| `Library/Preferences/*.plist` (UserDefaults) | réglages | **non**, fichier lisible |
| `Documents/` | fichiers de l'utilisateur, sauvegardés | non |
| `Library/Caches/` | cache, parfois des réponses du serveur | non |
| `Library/Application Support/` | bases de données | chiffrées si sensibles |
| `Library/SplashBoard/Snapshots/` | image du dernier écran | regarder ce qui est visible |
| Keychain | mots de passe, jetons, clés | **oui** |

Un jeton dans UserDefaults est le constat le plus fréquent sur iOS. Ce n'est pas qu'une question de style : ce fichier part dans les sauvegardes du téléphone.

### Les niveaux de protection du Keychain

Chaque élément dit quand il peut être lu. Les noms commencent par `kSecAttrAccessible` :

| Fin du nom | Lisible | Avis |
|---|---|---|
| `WhenPasscodeSetThisDeviceOnly` | téléphone déverrouillé, avec un code | le meilleur |
| `WhenUnlocked` | téléphone déverrouillé | bon |
| `AfterFirstUnlock` | après le premier déverrouillage depuis le démarrage | pour les tâches de fond |
| `Always` | tout le temps | obsolète, à signaler |

`ThisDeviceOnly` empêche l'élément d'être restauré sur un autre téléphone.

### Après la désinstallation

Les éléments du Keychain restent en général après la suppression de l'application. Désinstallez, réinstallez, et voyez si la session revient. Pour un téléphone partagé ou revendu, c'est un vrai scénario.

### Biométrie : une vraie clé ou juste un « oui » ?

| Méthode | Ce qu'elle fait | Contournement avec Frida |
|---|---|---|
| `LAContext.evaluatePolicy` seul | renvoie vrai ou faux | possible, en changeant la réponse |
| élément du Keychain avec contrôle d'accès | le système ne libère le secret qu'après vérification | changer la réponse ne donne pas le secret |

objection propose `ios ui biometrics_bypass` pour le premier cas. Si l'application s'ouvre alors **avec** ses données, le contrôle n'était qu'un écran.

## Erreurs fréquentes

- **Rapporter comme faille que le Keychain est lisible sur un téléphone jailbreaké.** C'est attendu. Rapportez le niveau de protection choisi.
- **Oublier `Cache.db`.** Des réponses entières de l'API peuvent y être stockées.
- **Ne pas vérifier ce que devient le jeton à la déconnexion**, sur le téléphone et sur le serveur.
- **Coller la sortie de `keychain dump` dans le rapport.** Elle peut contenir des éléments d'autres applications.

## Détection et atténuation

Gardez la session dans le Keychain, liée à l'appareil et à la biométrie :

```swift
let access = SecAccessControlCreateWithFlags(
    nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, nil)!
let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrAccount as String: "session",
    kSecAttrAccessControl as String: access,
    kSecValueData as String: token
]
let status = SecItemAdd(query as CFDictionary, nil)
```

- Supprimer les éléments du Keychain à la déconnexion, et au premier lancement après une installation.
- Désactiver le cache pour les réponses sensibles, avec une session éphémère ou `Cache-Control: no-store`.
- Masquer l'écran quand l'application passe en arrière-plan.
- Exclure des sauvegardes les fichiers qui n'en ont pas besoin, et appliquer `NSFileProtectionComplete` aux plus sensibles.

## Références

- [Apple : accessibilité du Keychain](https://developer.apple.com/documentation/security/restricting-keychain-item-accessibility)
- [Apple : Keychain et biométrie](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)
- [Apple : protection des données](https://support.apple.com/guide/security/data-protection-overview-secf6276da8a/web)
