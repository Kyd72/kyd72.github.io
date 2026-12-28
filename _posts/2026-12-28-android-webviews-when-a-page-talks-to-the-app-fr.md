---
lang: fr
title: "WebViews Android : quand une page parle à l'application"
permalink: /posts/android-webviews-when-a-page-talks-to-the-app/
date: 2026-12-28 10:50:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, webview, xss]
description: "Deux questions décident du risque : qui choisit la page, et ce que la page peut appeler."
---

## Quand l'utiliser

Quand une partie de l'application est une page web : aide, paiement, conditions, ou toute l'application avec Cordova. C'est souvent là que mène un [lien](/posts/android-doors-open-to-other-apps/).

## Commandes rapides

Dans le code décompilé :

```bash
grep -rnE 'addJavascriptInterface|@JavascriptInterface|addWebMessageListener' src/sources
grep -rnE 'loadUrl|loadDataWithBaseURL|evaluateJavascript|shouldOverrideUrlLoading' src/sources
grep -rnE 'setAllow(File|UniversalAccessFromFile|FileAccessFromFile)|setJavaScriptEnabled|onReceivedSslError' src/sources
```

Puis pendant l'usage, avec [Frida](/posts/frida-and-objection-first-hooks/), pour voir quelles pages sont chargées et quels ponts existent :

```javascript
Java.perform(() => {
  const WebView = Java.use('android.webkit.WebView');
  WebView.loadUrl.overload('java.lang.String').implementation = function (url) {
    console.log('loadUrl', url);
    return this.loadUrl(url);
  };
  WebView.addJavascriptInterface.implementation = function (object, name) {
    console.log('bridge', name, object.$className);
    return this.addJavascriptInterface(object, name);
  };
});
```

## Comment ça marche

Une WebView est un navigateur sans barre d'adresse : l'utilisateur ne sait pas sur quel site il est. L'application peut aussi donner à la page un **pont**, un objet dont les méthodes s'appellent en JavaScript.

| Qui choisit la page ? | Sans pont | Avec un pont |
|---|---|---|
| adresse fixe, en HTTPS | normal | acceptable si le site est sûr |
| paramètre venu d'un lien | fausse page dans la vraie application | **les fonctions de l'application offertes à un inconnu** |

### Tester le choix de la page

Si un lien contient une adresse, remplacez-la par une page sur votre machine :

```bash
adb shell am start -a android.intent.action.VIEW -d 'example://open?url=https://10.10.14.5/test.html' com.example.app
```

```html
<h1 id="r">page loaded</h1>
<script>document.getElementById('r').textContent = typeof window.AppBridge;</script>
```

`page loaded` prouve le choix. `object` prouve ensuite que le pont est accessible. Lisez alors les méthodes exposées dans le code : renvoient-elles un jeton, ouvrent-elles un fichier, envoient-elles un message ?

Sur les applications qui visent une version antérieure à 17, toute page avec un pont pouvait lancer des commandes. C'est devenu rare. Aujourd'hui, seules les méthodes marquées `@JavascriptInterface` sont visibles.

### Les fichiers locaux

| Réglage | Effet |
|---|---|
| `setAllowFileAccess(true)` | la WebView peut ouvrir `file://` |
| `setAllowUniversalAccessFromFileURLs(true)` | une page locale peut lire d'autres fichiers et les envoyer n'importe où |

Les deux sont désactivés par défaut sur les cibles récentes. Si vous les voyez activés dans le code, cherchez comment déposer un fichier HTML sur le téléphone, par exemple par un téléchargement.

### Les erreurs de certificat ignorées

Un `onReceivedSslError` qui appelle `proceed()` accepte n'importe quel certificat. Toute personne sur le même réseau peut alors modifier la page. C'est une correction rapide restée du développement, et une vraie faille.

## Erreurs fréquentes

- **Rapporter `setJavaScriptEnabled(true)` seul.** Presque tous les sites en ont besoin.
- **Abandonner après un premier refus d'adresse.** Essayez les variantes : `https://help.corp.local.evil.example`, `https://help.corp.local@evil.example`.
- **Oublier les redirections.** Une page autorisée qui redirige ailleurs garde le pont.

## Détection et atténuation

Comparez l'hôte exact, pas le début du texte :

```kotlin
val uri = Uri.parse(url)
val allowed = uri.scheme == "https" && uri.host == "help.corp.local"
if (allowed) webView.loadUrl(url)
```

- Ouvrir les sites externes dans le navigateur ou dans les Custom Tabs, pas dans une WebView.
- Réserver le pont à une origine précise avec `addWebMessageListener`, et exposer le minimum.
- Laisser l'accès aux fichiers désactivé, et ne jamais appeler `proceed()` sur une erreur de certificat.
- Appliquer à la page les mêmes règles qu'à tout site : voir [XSS](/posts/xss-context-first/) et la politique de contenu (CSP).

## Références

- [Android : ponts natifs des WebViews](https://developer.android.com/privacy-and-security/risks/insecure-webview-native-bridges)
- [Android : chargement d'URI non sûr](https://developer.android.com/privacy-and-security/risks/unsafe-uri-loading)
- [CWE-749 : Exposed Dangerous Method or Function](https://cwe.mitre.org/data/definitions/749.html)
