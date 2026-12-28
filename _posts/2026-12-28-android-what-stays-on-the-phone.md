---
lang: en
title: "Android: what stays on the phone"
date: 2026-12-28 11:00:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, storage, privacy]
description: "Look before, during and after logout. Preferences, databases, logs and backups, with who can really read each one."
---

## When to use this

After using the application normally with a test account. A freshly installed application has nothing to show.

## Quick commands

On an emulator or a rooted phone:

```bash
adb root
adb shell ls -laR /data/data/com.example.app | head -60
adb shell 'cat /data/data/com.example.app/shared_prefs/*.xml'
adb pull /data/data/com.example.app ./data-after-login
```

Without root, if the application is `debuggable`:

```bash
adb shell run-as com.example.app ls -laR
```

Log out, copy again to `data-after-logout`, then compare:

```bash
find data-after-login -type f -exec file {} + | grep -i sqlite
sqlite3 data-after-login/databases/app.db '.tables' '.schema'
grep -rlaE 'eyJ[A-Za-z0-9_-]{10,}|passw|<TEST_EMAIL>' data-after-login
diff -rq data-after-login data-after-logout
```

Putting a recognizable value in the test account (email, name) makes the search much easier.

## How it works

Each application has a private folder that others cannot read. The question is therefore not only "is it encrypted?" but **who can reach it**.

| Place | Who can read it | Severity of a password in clear |
|---|---|---|
| private folder | root, or whoever takes an unlocked and vulnerable phone | medium |
| external storage | depending on the version, other applications | high |
| logs | a connected computer, and error reports sent elsewhere | medium to high |
| backup | whoever holds the backup | high |

### After logout

This is the best test in this note. A token that remains on the phone **and** still works on the server is a real flaw. Try it with `curl` before writing.

### Logs

```bash
adb logcat -c
adb logcat --pid=$(adb shell pidof -s com.example.app) | tee app.log
```

Log in, make a payment, cause an error. Since Android 4.1, ordinary applications no longer read others' logs. But error-collection tools send them to a third party.

### External storage

```bash
adb shell ls -laR /sdcard/Android/data/com.example.app /sdcard/Download
```

### Backups

```bash
adb backup -f app.ab com.example.app
ls -l app.ab
```

For an application that targets version 31 or later, `adb backup` no longer takes its data, unless it is `debuggable`. An almost empty file is therefore normal. Cloud backup and transfer between phones, on the other hand, still exist, with their own rules.

### The Keystore

The Keystore keeps keys, not data. Its keys do not come out, but an application under your control can **use** them. Finding encrypted data next to a key written in the code is on the other hand a flaw.

## Common mistakes

- **Presenting any data readable as root as critical.** An attacker who is root already has a lot. Explain the realistic scenario.
- **Forgetting `-wal` files.** Recent data of an SQLite database is there: copy the whole folder.
- **Looking only once.** Compare before, during and after.
- **Keeping the copies.** They contain personal data, even in a test.

## Detection and mitigation

- Do not store what can be requested again. Never store a password.
- Encrypt the session token with a Keystore key, and revoke it **on the server** at logout.
- Remove detailed logs from the production version.
- Exclude sensitive data from backups:

```xml
<data-extraction-rules>
  <cloud-backup>
    <exclude domain="sharedpref" path="session.xml" />
  </cloud-backup>
  <device-transfer>
    <exclude domain="sharedpref" path="session.xml" />
  </device-transfer>
</data-extraction-rules>
```

- Protect sensitive screens with `FLAG_SECURE`, which prevents screenshots and the preview in recent applications.

## References

- [Android: data storage](https://developer.android.com/training/data-storage)
- [Android: backup and extraction rules](https://developer.android.com/identity/data/autobackup)
- [MITRE ATT&CK T1409: Stored Application Data](https://attack.mitre.org/techniques/T1409/)
