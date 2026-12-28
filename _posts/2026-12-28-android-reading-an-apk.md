---
lang: en
title: "Android: reading an APK"
date: 2026-12-28 10:30:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, static-analysis, reverse-engineering]
description: "The manifest first, then the code: what to look for, in what order, and what is not a flaw."
---

## When to use this

As soon as you have the file. No phone is needed, and nothing can be broken: you can start before access to the test environment.

## Quick commands

```bash
apktool d app.apk -o decoded
jadx -d src app.apk
apksigner verify --print-certs -v app.apk
```

apktool gives the exact manifest and resources. jadx gives readable Java. They complement each other.

The manifest:

```bash
grep -oE 'android:(debuggable|allowBackup|usesCleartextTraffic|networkSecurityConfig)="[^"]*"' decoded/AndroidManifest.xml
grep -E 'exported="true"' decoded/AndroidManifest.xml
grep -E 'uses-permission' decoded/AndroidManifest.xml
grep -E 'minSdkVersion|targetSdkVersion' decoded/apktool.yml
```

Secrets and cryptography:

```bash
grep -rniE 'api[_-]?key|secret|passw|bearer|private_key' decoded/res/values/strings.xml decoded/assets
grep -rnE 'AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|-----BEGIN' decoded src/sources
grep -rnE 'SecretKeySpec|"AES/ECB|"DES|MD5|IvParameterSpec|new Random\(' src/sources
```

## How it works

An APK is a ZIP archive:

| File | Content |
|---|---|
| `AndroidManifest.xml` | permissions, screens, services: the map of the application |
| `classes*.dex` | the code |
| `res/`, `resources.arsc` | texts, configuration |
| `assets/` | free files, sometimes configuration or JavaScript |
| `lib/` | native libraries, by processor |

### Reading the manifest

| Setting | Why look at it |
|---|---|
| `debuggable="true"` | anyone with the phone can read its data. Never in production |
| `exported="true"` | another application can call this component, see [open doors](/posts/android-doors-open-to-other-apps/) |
| `usesCleartextTraffic="true"` | unencrypted exchanges allowed |
| `allowBackup` | depends on the version, see [what stays on the phone](/posts/android-what-stays-on-the-phone/) |
| `minSdkVersion` | old versions accepted, so old weaknesses too |
| `targetSdkVersion` | decides which protections are active by default |

`targetSdkVersion` is the most forgotten line. The same manifest does not have the same meaning with target 28 and target 34.

### The network configuration

The file named by `networkSecurityConfig` says which certificates are accepted, and declares pinning if there is any:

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

If you see `<certificates src="user" />` outside `debug-overrides`, the application trusts certificates added by the user.

### Reading the code

Start from what you see on screen. Find an error message in `strings.xml`, then the code that uses it: you arrive directly at the interesting function.

If the names are `a.b.c`, the code has been obfuscated. Texts, URLs and calls to Android remain readable.

### Cryptography

A key written in the code is not a key: everyone has it. Follow `SecretKeySpec` to see where it comes from. ECB mode and a fixed initialization vector are the other two frequent errors.

## Common mistakes

- **Reporting everything a scanner displays.** MD5 used to name a cache file is not a flaw.
- **Reporting every Google key as a leak.** Check what it allows, see [the API](/posts/the-api-behind-a-mobile-app/).
- **Searching only in Java.** Look in `assets/` and in native libraries with `strings`.
- **Trusting decompiled code that seems absurd.** jadx makes mistakes: compare with the smali produced by apktool.

## Detection and mitigation

- Remove all secrets from the application. If a third-party service is needed, go through your server.
- Create keys in the Android Keystore, on the phone, instead of shipping them.
- Enable R8 to remove unused code and names. It is a slowdown, not a protection.
- Search for secrets automatically before each release, on the **final APK** and not only the repository.

## References

- [Android: security checklist](https://developer.android.com/privacy-and-security/security-tips)
- [Android: network security configuration](https://developer.android.com/privacy-and-security/security-config)
- [jadx](https://github.com/skylot/jadx)
