---
lang: en
title: "Android WebViews: when a page talks to the app"
date: 2026-12-28 10:50:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, webview, xss]
description: "Two questions decide the risk: who chooses the page, and what the page can call."
---

## When to use this

When part of the application is a web page: help, payment, terms, or the whole application with Cordova. This is often where a [link](/posts/android-doors-open-to-other-apps/) leads.

## Quick commands

In the decompiled code:

```bash
grep -rnE 'addJavascriptInterface|@JavascriptInterface|addWebMessageListener' src/sources
grep -rnE 'loadUrl|loadDataWithBaseURL|evaluateJavascript|shouldOverrideUrlLoading' src/sources
grep -rnE 'setAllow(File|UniversalAccessFromFile|FileAccessFromFile)|setJavaScriptEnabled|onReceivedSslError' src/sources
```

Then during use, with [Frida](/posts/frida-and-objection-first-hooks/), to see which pages are loaded and which bridges exist:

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

## How it works

A WebView is a browser without an address bar: the user does not know which site they are on. The application can also give the page a **bridge**, an object whose methods are callable in JavaScript.

| Who chooses the page? | No bridge | With a bridge |
|---|---|---|
| fixed address, in HTTPS | normal | acceptable if the site is safe |
| parameter from a link | false page in the real application | **the application's functions offered to a stranger** |

### Testing the choice of page

If a link contains an address, replace it with a page on your machine:

```bash
adb shell am start -a android.intent.action.VIEW -d 'example://open?url=https://10.10.14.5/test.html' com.example.app
```

```html
<h1 id="r">page loaded</h1>
<script>document.getElementById('r').textContent = typeof window.AppBridge;</script>
```

`page loaded` proves the choice. `object` then proves that the bridge is accessible. Next, read the exposed methods in the code: do they return a token, open a file, send a message?

On applications that target a version earlier than 17, any page with a bridge could run commands. This has become rare. Today, only methods marked `@JavascriptInterface` are visible.

### Local files

| Setting | Effect |
|---|---|
| `setAllowFileAccess(true)` | the WebView can open `file://` |
| `setAllowUniversalAccessFromFileURLs(true)` | a local page can read other files and send them anywhere |

Both are disabled by default on recent targets. If you see them enabled in the code, look for how to place an HTML file on the phone, for example by a download.

### Ignored certificate errors

An `onReceivedSslError` that calls `proceed()` accepts any certificate. Anyone on the same network can then modify the page. It is a quick correction left over from development, and a real flaw.

## Common mistakes

- **Reporting `setJavaScriptEnabled(true)` alone.** Almost all sites need it.
- **Bypassing the address check, then stopping.** Try the variants: `https://help.corp.local.evil.example`, `https://help.corp.local@evil.example`.
- **Forgetting redirects.** An allowed page that redirects elsewhere keeps the bridge.

## Detection and mitigation

Compare the exact host, not the beginning of the text:

```kotlin
val uri = Uri.parse(url)
val allowed = uri.scheme == "https" && uri.host == "help.corp.local"
if (allowed) webView.loadUrl(url)
```

- Open external sites in the browser or in Custom Tabs, not in a WebView.
- Reserve the bridge for a specific origin with `addWebMessageListener`, and expose the minimum.
- Leave file access disabled, and never call `proceed()` on a certificate error.
- Apply the same rules to the page as to any site: see [XSS](/posts/xss-context-first/) and content policy (CSP).

## References

- [Android: WebView native bridges](https://developer.android.com/privacy-and-security/risks/insecure-webview-native-bridges)
- [Android: unsafe URI loading](https://developer.android.com/privacy-and-security/risks/unsafe-uri-loading)
- [CWE-749: Exposed Dangerous Method or Function](https://cwe.mitre.org/data/definitions/749.html)
