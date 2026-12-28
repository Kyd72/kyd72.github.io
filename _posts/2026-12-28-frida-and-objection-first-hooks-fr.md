---
lang: fr
title: "Frida et objection : les premiers hooks"
permalink: /posts/frida-and-objection-first-hooks/
date: 2026-12-28 10:20:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, android, ios, frida, objection]
description: "Observer une méthode, puis changer sa réponse. Avec la syntaxe actuelle, car beaucoup de commandes en ligne ne marchent plus."
---

## Quand l'utiliser

Quand lire le code ne suffit pas : une valeur calculée au lancement, un échange chiffré, un contrôle qui bloque le test. Frida exécute votre JavaScript **dans** l'application, et objection fournit des commandes toutes prêtes par-dessus.

## Commandes rapides

Installation, avec un émulateur ou un téléphone Android rooté. La version de `frida-server` doit être la même que sur l'ordinateur :

```bash
pipx install frida-tools
pipx install objection
frida --version
adb shell getprop ro.product.cpu.abi
adb root
adb push frida-server /data/local/tmp/
adb shell 'chmod 755 /data/local/tmp/frida-server'
adb shell '/data/local/tmp/frida-server -D'
frida-ps -Uai
```

Ouvrez l'application avec objection :

```bash
objection -n com.example.app start
```

Puis, à son invite :

```text
env
android hooking search *LoginManager*
android hooking watch com.example.app.LoginManager!checkPin --dump-args --dump-return
android hooking set return_value com.example.app.Security.isRooted false
```

Avec Frida seul, lancez l'application ou attachez-vous à celle qui est ouverte :

```bash
frida -U -f com.example.app -l hook.js
frida -U -N com.example.app -l hook.js
```

## Comment ça marche

### D'abord observer

Ce script affiche chaque appel sans rien changer :

```javascript
Java.perform(() => {
  const Login = Java.use('com.example.app.LoginManager');
  Login.checkPin.overload('java.lang.String').implementation = function (pin) {
    const result = this.checkPin(pin);
    console.log(`checkPin(${pin}) = ${result}`);
    return result;
  };
});
```

`overload` indique quelle version de la méthode choisir quand plusieurs portent le même nom. Si vous l'oubliez, Frida liste les possibilités dans son message d'erreur.

Sur iOS, en Objective-C, les deux premiers arguments sont toujours l'objet et le nom de la méthode. Le premier vrai est donc `args[2]` :

```javascript
const method = ObjC.classes.LoginManager['- checkPin:'];
Interceptor.attach(method.implementation, {
  onEnter(args) { console.log('pin:', new ObjC.Object(args[2]).toString()); },
  onLeave(result) { console.log('result:', result); }
});
```

Si vous ne savez pas quelle méthode observer, tracez une classe entière :

```bash
frida-trace -U -f com.example.app -j '*LoginManager*!*'
```

### Ensuite changer

Remplacer `return result` par `return true` montre ce que protège vraiment un contrôle. Deux cas :

| Après le changement | Sens |
|---|---|
| l'écran s'ouvre, le serveur refuse la suite | bonne conception, le contrôle n'était que du confort |
| les données s'affichent | la décision était dans le téléphone : c'est une faille |

### Sans téléphone rooté

Frida peut être placé dans l'application, qui est ensuite signée à nouveau :

```bash
objection patchapk --source app.apk
```

La signature change. Les applications qui la vérifient, ou les services qui y sont liés, peuvent refuser de fonctionner.

### Les commandes qui ont changé

| Vu en ligne | Aujourd'hui |
|---|---|
| `frida ... --no-pause` | l'option n'existe plus, c'est le comportement par défaut |
| `objection -g APP explore` | `objection -n APP start` |
| `watch class_method A.b` | `watch A!b` |

## Erreurs fréquentes

- **Des versions différentes sur l'ordinateur et le téléphone.** C'est la première cause d'échec.
- **Un hook qui arrive trop tard.** Si le contrôle a lieu au lancement, utilisez `-f` plutôt que l'attachement.
- **Se fier à un script générique trouvé en ligne.** Lisez-le : il tourne avec tous les droits de l'application.
- **Laisser `frida-server` tourner** sur un téléphone connecté à un réseau partagé.

## Détection et atténuation

- Ne pas compter sur l'application pour protéger une décision. Le serveur doit tout revérifier.
- Lier l'accès local à une clé du Keystore ou du Keychain, libérée par la biométrie, plutôt qu'à une méthode qui répond « oui ».
- La détection de root, de débogueur ou de Frida ralentit et donne un signal. Elle n'arrête pas une personne déterminée.
- Pour les opérations sensibles, faire vérifier par le serveur l'attestation de l'appareil (Play Integrity, App Attest).

## Références

- [Frida : documentation](https://frida.re/docs/home/)
- [objection](https://github.com/sensepost/objection)
- [OWASP MASTG : Frida](https://mas.owasp.org/MASTG/tools/generic/MASTG-TOOL-0031/)
