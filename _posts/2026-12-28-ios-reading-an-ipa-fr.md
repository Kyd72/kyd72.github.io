---
lang: fr
title: "iOS : lire un IPA"
permalink: /posts/ios-reading-an-ipa/
date: 2026-12-28 11:20:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, static-analysis, reverse-engineering]
description: "Sans Mac ni jailbreak : la configuration, les droits déclarés, et quoi demander au client pour éviter le binaire chiffré."
---

## Quand l'utiliser

Au début d'un test iOS, quand vous avez le fichier IPA. Un Mac facilite la vie, mais la partie la plus utile de la lecture peut se faire sous Linux.

## Commandes rapides

La configuration, lisible partout :

```bash
unzip -q app.ipa -d ipa
APP=$(ls -d ipa/Payload/*.app)
python3 -c 'import plistlib,sys,pprint; pprint.pprint(plistlib.load(open(sys.argv[1],"rb")))' "$APP/Info.plist"
```

Sur un Mac, l'état du binaire et ses droits :

```bash
BIN="$APP/$(python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))["CFBundleExecutable"])' "$APP/Info.plist")"
otool -l "$BIN" | grep -A4 LC_ENCRYPTION_INFO
otool -hv "$BIN"
codesign -d --entitlements - "$APP"
```

Les adresses, les clés et les fichiers :

```bash
strings "$BIN" | grep -E 'https?://' | sort -u
grep -rlaE 'AIza[0-9A-Za-z_-]{35}|AKIA[0-9A-Z]{16}|-----BEGIN' "$APP"
find "$APP" \( -name '*.plist' -o -name '*.json' -o -name '*.sqlite' -o -name '*.jsbundle' \) -print
```

## Comment ça marche

Un IPA est une archive ZIP. Dans `Payload/<Nom>.app` :

| Fichier | Contenu |
|---|---|
| `Info.plist` | nom, versions, liens, exceptions réseau |
| le binaire | le code, en Objective-C ou Swift |
| `Frameworks/` | bibliothèques embarquées |
| `embedded.mobileprovision` | hors App Store : qui peut installer, avec quels droits |

### Première question : est-il chiffré ?

`cryptid 1` veut dire que le binaire vient de l'App Store : le code est chiffré par Apple et lisible seulement une fois chargé dans un téléphone. `cryptid 0` veut dire qu'on peut le lire directement.

**Demandez au client la version de build, avant son passage par l'App Store.** Il l'a, elle n'est pas chiffrée, et elle peut inclure les symboles. C'est plus rapide et plus propre que de l'extraire d'un téléphone jailbreaké.

`strings` sur un binaire chiffré ne renvoie presque rien d'utile. Si vous ne trouvez aucune URL, vérifiez d'abord `cryptid`.

### Info.plist

| Clé | Pourquoi la regarder |
|---|---|
| `NSAppTransportSecurity` | exceptions au chiffrement. `NSAllowsArbitraryLoads` le lève partout |
| `CFBundleURLTypes` | liens personnalisés : une autre application peut revendiquer le même |
| `NS...UsageDescription` | accès demandés : caméra, position, contacts |
| `MinimumOSVersion` | anciennes versions acceptées |
| `UIFileSharingEnabled` | le dossier `Documents` est visible depuis un ordinateur |

### Les droits déclarés (entitlements)

| Droit | Sens |
|---|---|
| `get-task-allow` | un débogueur peut s'attacher. Doit être `false` en production |
| `keychain-access-groups` | secrets partagés avec d'autres applications du même éditeur |
| `com.apple.security.application-groups` | dossier partagé |
| `com.apple.developer.associated-domains` | liens vérifiés |

### Le code

Objective-C garde les noms de classes et de méthodes, ce qui le rend lisible. Swift en garde moins. Ghidra ou Hopper montrent ensuite les fonctions. Si l'application est en React Native, commencez par `main.jsbundle`.

## Erreurs fréquentes

- **Analyser un binaire chiffré sans s'en rendre compte.**
- **Juger une exception ATS sans son contexte.** Une exception limitée à un domaine de médias n'est pas `NSAllowsArbitraryLoads`.
- **Oublier les bibliothèques embarquées.** Une vieille version d'une bibliothèque tierce est souvent le constat le plus net.
- **Diffuser l'IPA.** Il appartient au client et peut contenir des accès de test.

## Détection et atténuation

- Retirer les clés, fichiers de test et adresses internes avant la publication.
- Garder ATS actif, et justifier chaque exception.
- Utiliser des liens vérifiés (*Universal Links*) pour tout ce qui transporte un code ou un jeton.
- Vérifier automatiquement que `get-task-allow` est absent de la version publiée.
- Tenir un inventaire des bibliothèques et de leurs versions.

## Références

- [Apple : App Transport Security](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity)
- [Apple : liens universels](https://developer.apple.com/documentation/xcode/allowing-apps-and-websites-to-link-to-your-content)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
