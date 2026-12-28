---
lang: en
title: "iOS: reading an IPA"
date: 2026-12-28 11:20:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, static-analysis, reverse-engineering]
description: "Without a Mac or a jailbreak: the configuration, the entitlements, and what to ask the client to avoid the encrypted binary."
---

## When to use this

At the start of an iOS test, when you have the IPA file. A Mac makes life easier, but the most useful part of the reading can be done on Linux.

## Quick commands

The configuration, readable everywhere:

```bash
unzip -q app.ipa -d ipa
APP=$(ls -d ipa/Payload/*.app)
python3 -c 'import plistlib,sys,pprint; pprint.pprint(plistlib.load(open(sys.argv[1],"rb")))' "$APP/Info.plist"
```

On a Mac, the state of the binary and its rights:

```bash
BIN="$APP/$(python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))["CFBundleExecutable"])' "$APP/Info.plist")"
otool -l "$BIN" | grep -A4 LC_ENCRYPTION_INFO
otool -hv "$BIN"
codesign -d --entitlements - "$APP"
```

Addresses, keys and files:

```bash
strings "$BIN" | grep -E 'https?://' | sort -u
grep -rlaE 'AIza[0-9A-Za-z_-]{35}|AKIA[0-9A-Z]{16}|-----BEGIN' "$APP"
find "$APP" \( -name '*.plist' -o -name '*.json' -o -name '*.sqlite' -o -name '*.jsbundle' \) -print
```

## How it works

An IPA is a ZIP archive. In `Payload/<Name>.app`:

| File | Content |
|---|---|
| `Info.plist` | name, versions, links, network exceptions |
| the binary | the code, in Objective-C or Swift |
| `Frameworks/` | bundled libraries |
| `embedded.mobileprovision` | outside the App Store: who can install, with which rights |

### First question: is it encrypted?

`cryptid 1` means that the binary comes from the App Store: the code is encrypted by Apple and only readable once loaded in a phone. `cryptid 0` means that it can be read directly.

**Ask the client for the build version, before it goes to the App Store.** They have it, it is not encrypted, and it can include symbols. It is quicker and cleaner than extracting it from a jailbroken phone.

`strings` on an encrypted binary returns almost nothing useful. If you find no URL, check `cryptid` first.

### Info.plist

| Key | Why look at it |
|---|---|
| `NSAppTransportSecurity` | exceptions to encryption. `NSAllowsArbitraryLoads` lifts it everywhere |
| `CFBundleURLTypes` | custom links: another application can claim the same one |
| `NS...UsageDescription` | requested access: camera, location, contacts |
| `MinimumOSVersion` | old versions accepted |
| `UIFileSharingEnabled` | the `Documents` folder is visible from a computer |

### Entitlements

| Entitlement | Meaning |
|---|---|
| `get-task-allow` | a debugger can attach. Must be `false` in production |
| `keychain-access-groups` | secrets shared with other applications from the same publisher |
| `com.apple.security.application-groups` | shared folder |
| `com.apple.developer.associated-domains` | verified links |

### The code

Objective-C keeps the names of classes and methods, which makes it readable. Swift keeps fewer. Ghidra or Hopper then show the functions. If the application is in React Native, start with `main.jsbundle`.

## Common mistakes

- **Analyzing an encrypted binary without realizing it.**
- **Judging an ATS exception without its context.** An exception limited to a media domain is not `NSAllowsArbitraryLoads`.
- **Forgetting bundled libraries.** An old version of a third-party library is often the clearest finding.
- **Distributing the IPA.** It belongs to the client and may contain test access.

## Detection and mitigation

- Remove keys, test files and internal addresses before the release.
- Keep ATS active, and justify each exception.
- Use verified links (*Universal Links*) for anything that carries a code or token.
- Check automatically that `get-task-allow` is absent from the published version.
- Keep an inventory of libraries and their versions.

## References

- [Apple: App Transport Security](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity)
- [Apple: universal links](https://developer.apple.com/documentation/xcode/allowing-apps-and-websites-to-link-to-your-content)
- [OWASP MASTG](https://mas.owasp.org/MASTG/)
