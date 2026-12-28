---
lang: en
title: "Testing a mobile app: where to start"
date: 2026-12-28 10:00:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, android, ios, methodology, masvs]
description: "Two surfaces, one framework to identify first, and the eight OWASP categories that give the report its structure."
---

## When to use this

At the very start of a mobile test, before opening a decompiler. Twenty minutes here avoid a day with the wrong tools.

## Quick commands

What is the application made with? Android, then iOS:

```bash
unzip -l app.apk | grep -iE 'libflutter|libapp\.so|index\.android\.bundle|libhermes|assets/www/|libmonodroid|classes.*\.dex'
unzip -l app.ipa | grep -iE 'Flutter\.framework|main\.jsbundle|hermes|/www/|\.dll'
```

If the application is installed on your test phone rather than provided:

```bash
adb shell pm list packages -3
adb shell pm path com.example.app
adb pull /data/app/<PATH>/base.apk
```

When `pm path` shows several files (*split APKs*), take them all: native libraries are often in a separate one.

## How it works

### Two surfaces

| Surface | Who controls it | What you look for |
|---|---|---|
| the application, on the phone | the attacker | data left behind, open doors, secrets in the code |
| [the API behind it](/posts/the-api-behind-a-mobile-app/) | the company | access to other people's data |

Everything in the phone can be read and modified. A check done **only** in the application protects nothing. The most serious flaws are therefore usually on the server side.

### The technology decides the method

| Clue | Technology | Where the logic is |
|---|---|---|
| `classes.dex` only | native Android | Java or Kotlin, readable with jadx |
| `libapp.so`, `libflutter.so` | Flutter | compiled native code |
| `index.android.bundle`, `main.jsbundle` | React Native | JavaScript, or Hermes bytecode |
| `assets/www/` | Cordova, Ionic | readable HTML and JavaScript |
| `libmonodroid`, `.dll` | Xamarin, .NET | .NET libraries |

All Android applications contain a `classes.dex`: its presence alone proves nothing.

### The eight categories

OWASP MASVS says **what** to check, and MASTG **how**:

| Category | Question |
|---|---|
| STORAGE | what stays on the phone? |
| CRYPTO | are keys and algorithms well chosen? |
| AUTH | who verifies identity, and where? |
| NETWORK | can the traffic be read? |
| PLATFORM | what can another application request? |
| CODE | versions, dependencies, input handling |
| RESILIENCE | how hard is it to analyze or modify? |
| PRIVACY | is more data collected than necessary? |

PRIVACY arrived with version 2.1. Many checklists still show seven.

### A suggested order

1. Read the application: [Android](/posts/android-reading-an-apk/) or [iOS](/posts/ios-reading-an-ipa/).
2. Use it normally, with a test account, noting each feature.
3. [Intercept the traffic](/posts/android-traffic-and-certificate-pinning/).
4. Test the API. **This is where to spend the most time.**
5. Look at [what stays on the phone](/posts/android-what-stays-on-the-phone/), after use.
6. Test the doors open to other applications.

## Common mistakes

- **Presenting a bypassed protection as a critical flaw.** Root detection or pinning can always be bypassed on a phone you control. What matters is what it then allows.
- **Testing without two accounts.** Impossible to prove access to someone else's data.
- **Testing only one version.** Android and iOS often use different routes, with different checks.
- **Installing the application on your personal phone.**

## Detection and mitigation

- Put every decision that matters on the server: price, role, limit, ownership.
- Consider any key present in the application as public.
- Ask for resilience (RESILIENCE) according to the risk: useful for a payment application, secondary elsewhere.
- Repeat an automated analysis at each version, for example with MobSF, and a manual test for major changes.

## References

- [OWASP MASVS](https://mas.owasp.org/MASVS/)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
- [MobSF](https://github.com/MobSF/Mobile-Security-Framework-MobSF)
