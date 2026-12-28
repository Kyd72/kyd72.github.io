---
lang: fr
title: "iOS : l'appareil de test et son trafic"
permalink: /posts/ios-traffic-and-test-device/
date: 2026-12-28 11:30:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, network, jailbreak, frida]
description: "Ce qu'on peut faire sans jailbreak, ce qui en demande un, et le réglage de certificat que tout le monde oublie."
---

## Quand l'utiliser

En préparant un test iOS, idéalement **avant** le début de la mission : le choix de l'appareil décide de ce qui sera possible.

## Commandes rapides

Téléphone branché en USB, avec `libimobiledevice` et Frida installés :

```bash
ideviceinfo -k ProductVersion
frida-ps -Uai
iproxy 2222 22
ssh -p 2222 mobile@127.0.0.1
```

Avec [Frida](/posts/frida-and-objection-first-hooks/) disponible sur l'appareil :

```bash
objection -n com.example.app -s start
```

```text
ios jailbreak disable
ios sslpinning disable
ios hooking search LoginManager
ios hooking watch "-[LoginManager checkPin:]" --dump-args --dump-return
```

## Comment ça marche

### Me faut-il un jailbreak ?

| Test | Sans jailbreak | Avec |
|---|---|---|
| lire l'IPA | oui | oui |
| voir le trafic, sans épinglage | oui | oui |
| tester l'API | oui | oui |
| Frida sur une version signée pour le développement | oui | oui |
| Frida sur la version de l'App Store | non | oui |
| voir tous les fichiers de l'application | en partie | oui |

La partie la plus importante, l'API, n'en a pas besoin. Si aucun appareil compatible n'est disponible, dites-le dans le rapport, avec ce qui n'a pas été testé.

Le jailbreak dépend du modèle **et** de la version exacte. Vérifiez avant d'acheter un appareil d'occasion, et désactivez les mises à jour automatiques : revenir en arrière est en général impossible. Un service d'appareils virtuels est l'alternative payante.

### Voir le trafic

1. Dans les réglages Wi-Fi, mettez l'adresse et le port de l'ordinateur comme proxy.
2. Dans Safari, ouvrez la page du proxy et téléchargez son certificat.
3. **Réglages, Général, VPN et gestion de l'appareil** : installez le profil.
4. **Réglages, Général, Informations, Réglages des certificats** : activez la confiance totale.

L'étape 4 est celle qu'on oublie. Sans elle, le certificat est présent, mais iOS le refuse.

### Si l'application refuse encore

Safari marche et pas l'application : c'est de l'épinglage, ou une bibliothèque qui ignore le proxy. Le raisonnement est le même que [sur Android](/posts/android-traffic-and-certificate-pinning/). Ici aussi, une version de test sans épinglage est la meilleure solution.

### La détection de jailbreak

Elle cherche en général des fichiers, ou essaie d'écrire hors de son dossier. objection répond aux tests courants. Si l'application se ferme quand même, cherchez la classe dans le binaire, puis observez-la avant de changer quoi que ce soit.

## Erreurs fréquentes

- **Utiliser votre téléphone personnel.** Un jailbreak retire des protections à tout ce qu'il contient.
- **Garder le mot de passe SSH par défaut.** Sur les anciens jailbreaks, il est public. Changez-le tout de suite.
- **Oublier de retirer le certificat après le test.** Qui détient sa clé peut lire le trafic du téléphone.
- **Conclure « sûr » parce que l'outil n'a pas démarré.** Un point non testé n'est pas un point conforme.

## Détection et atténuation

- Si vous épinglez, utilisez le réglage du système, avec deux clés :

```xml
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSPinnedDomains</key>
  <dict>
    <key>api.corp.local</key>
    <dict>
      <key>NSPinnedLeafIdentities</key>
      <array>
        <dict><key>SPKI-SHA256-BASE64</key><string>...</string></dict>
        <dict><key>SPKI-SHA256-BASE64</key><string>...</string></dict>
      </array>
    </dict>
  </dict>
</dict>
```

- Traiter la détection de jailbreak comme un signal envoyé au serveur, pas comme un verrou.
- Vérifier l'intégrité de l'application avec App Attest pour les actions sensibles.
- Sur les téléphones d'entreprise, interdire l'ajout de profils et bloquer les appareils non à jour avec un MDM.

## Références

- [Apple : épinglage d'identité](https://developer.apple.com/news/?id=g9ejcf8y)
- [Apple : App Attest](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity)
- [Apple : faire confiance à un certificat](https://support.apple.com/fr-fr/102390)
