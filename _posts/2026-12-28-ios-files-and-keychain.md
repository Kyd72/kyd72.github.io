---
lang: en
title: "iOS: files and the Keychain"
date: 2026-12-28 11:40:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, storage, keychain, privacy]
description: "Preferences are not a safe, the Keychain has several protection levels, and some secrets survive uninstallation."
---

## When to use this

After normal use of the application, on a [test device](/posts/ios-traffic-and-test-device/), and again after logout.

## Quick commands

At the objection prompt:

```text
env
ios nsuserdefaults get
ios keychain dump
ios cookies get
ls
```

Or by copying the application's folder, whose path is given by `env`:

```bash
scp -P 2222 -r 'mobile@127.0.0.1:/var/mobile/Containers/Data/Application/<UUID>' ./data-after-login
find data-after-login -name '*.plist' -exec sh -c 'echo "== $1"; plistutil -i "$1"' _ {} \;
find data-after-login -type f -exec file {} + | grep -i sqlite
grep -rlaE 'eyJ[A-Za-z0-9_-]{10,}|<TEST_EMAIL>' data-after-login
```

## How it works

| Place | What it is for | A secret here? |
|---|---|---|
| `Library/Preferences/*.plist` (UserDefaults) | settings | **no**, readable file |
| `Documents/` | user's files, backed up | no |
| `Library/Caches/` | cache, sometimes server responses | no |
| `Library/Application Support/` | databases | encrypted if sensitive |
| `Library/SplashBoard/Snapshots/` | image of the last screen | look at what is visible |
| Keychain | passwords, tokens, keys | **yes** |

A token in UserDefaults is the most frequent finding on iOS. It is not just a matter of style: this file goes into the phone's backups.

### Keychain protection levels

Each item says when it can be read. The names start with `kSecAttrAccessible`:

| End of the name | Readable | Opinion |
|---|---|---|
| `WhenPasscodeSetThisDeviceOnly` | phone unlocked, with a passcode | best |
| `WhenUnlocked` | phone unlocked | good |
| `AfterFirstUnlock` | after the first unlock since startup | for background tasks |
| `Always` | all the time | obsolete, to be reported |

`ThisDeviceOnly` prevents the item from being restored on another phone.

### After uninstallation

Keychain items generally remain after the application is deleted. Uninstall, reinstall, and see if the session comes back. For a shared or resold phone, this is a real scenario.

### Biometrics: a real key or just a "yes"?

| Method | What it does | Bypass with Frida |
|---|---|---|
| `LAContext.evaluatePolicy` alone | returns true or false | possible, by changing the answer |
| Keychain item with access control | the system releases the secret only after verification | changing the answer does not give the secret |

objection offers `ios ui biometrics_bypass` for the first case. If the application then opens **with** its data, the check was just a screen.

## Common mistakes

- **Reporting as a flaw that the Keychain can be read on a jailbroken phone.** That is expected. Report the protection level that was chosen.
- **Forgetting `Cache.db`.** Entire API responses may be stored there.
- **Not checking what happens to the token at logout**, on the phone and on the server.
- **Pasting the output of `keychain dump` into the report.** It may contain other applications' items.

## Detection and mitigation

Keep the session in the Keychain, tied to the device and to biometrics:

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

- Delete Keychain items at logout, and on first launch after an installation.
- Disable the cache for sensitive responses, with an ephemeral session or `Cache-Control: no-store`.
- Hide the screen when the application goes into the background.
- Exclude files that do not need it from backups, and apply `NSFileProtectionComplete` to the most sensitive.

## References

- [Apple: Keychain accessibility](https://developer.apple.com/documentation/security/restricting-keychain-item-accessibility)
- [Apple: Keychain and biometrics](https://developer.apple.com/documentation/localauthentication/accessing-keychain-items-with-face-id-or-touch-id)
- [Apple: data protection](https://support.apple.com/guide/security/data-protection-overview-secf6276da8a/web)
