---
lang: en
title: "iOS: the test device and its traffic"
date: 2026-12-28 11:30:00 +0100
categories: [Mobile Security, iOS]
tags: [mobile, ios, network, jailbreak, frida]
description: "What can be done without a jailbreak, what requires one, and the certificate setting that everyone forgets."
---

## When to use this

When preparing an iOS test, ideally **before** the assignment starts: choosing the device decides what will be possible.

## Quick commands

Phone connected by USB, with `libimobiledevice` and Frida installed:

```bash
ideviceinfo -k ProductVersion
frida-ps -Uai
iproxy 2222 22
ssh -p 2222 mobile@127.0.0.1
```

With [Frida](/posts/frida-and-objection-first-hooks/) available on the device:

```bash
objection -n com.example.app -s start
```

```text
ios jailbreak disable
ios sslpinning disable
ios hooking search LoginManager
ios hooking watch "-[LoginManager checkPin:]" --dump-args --dump-return
```

## How it works

### Do I need a jailbreak?

| Test | Without a jailbreak | With |
|---|---|---|
| read the IPA | yes | yes |
| see the traffic, without pinning | yes | yes |
| test the API | yes | yes |
| Frida on a version signed for development | yes | yes |
| Frida on the App Store version | no | yes |
| see all the application's files | in part | yes |

The most important part, the API, does not need it. If no compatible device is available, say so in the report, along with what was not tested.

The jailbreak depends on the model **and** the exact version. Check before buying a used device, and disable automatic updates: going back is generally impossible. A virtual device service is the paid alternative.

### Seeing the traffic

1. In Wi-Fi settings, set the proxy to the computer's address and port.
2. In Safari, open the proxy's page and download its certificate.
3. **Settings, General, VPN & Device Management**: install the profile.
4. **Settings, General, About, Certificate Trust Settings**: enable full trust.

Step 4 is the one that gets forgotten. Without it, the certificate is present, but iOS refuses it.

### If the application still refuses

Safari works and the application does not: this is pinning, or a library that ignores the proxy. The reasoning is the same as [on Android](/posts/android-traffic-and-certificate-pinning/). Here too, a test version without pinning is the best solution.

### Jailbreak detection

It usually looks for files, or tries to write outside its folder. objection answers the common tests. If the application still closes, look for the class in the binary, then watch it before changing anything.

## Common mistakes

- **Using your personal phone.** A jailbreak removes protections from everything it contains.
- **Keeping the default SSH password.** On older jailbreaks, it is public. Change it immediately.
- **Forgetting to remove the certificate after the test.** Whoever holds its key can read the phone's traffic.
- **Concluding "secure" because the tool did not start.** An untested point is not a compliant point.

## Detection and mitigation

- If you pin, use the system's setting, with two keys:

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

- Treat jailbreak detection as a signal sent to the server, not as a lock.
- Verify the application's integrity with App Attest for sensitive actions.
- On company phones, forbid adding profiles and block outdated devices with an MDM.

## References

- [Apple: identity pinning](https://developer.apple.com/news/?id=g9ejcf8y)
- [Apple: App Attest](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity)
- [Apple: trusting a certificate manually](https://support.apple.com/en-us/102390)
