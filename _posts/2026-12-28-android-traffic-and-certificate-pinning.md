---
lang: en
title: "Android: traffic and certificate pinning"
date: 2026-12-28 11:10:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, network, tls, pinning]
description: "Three different reasons why the proxy stays empty. Find which one it is before trying a bypass."
---

## When to use this

To see the exchanges between the application and [its API](/posts/the-api-behind-a-mobile-app/), or when the application displays "no connection" as soon as a proxy is present.

## Quick commands

Send the traffic to a proxy open on port 8080 of the computer. The last line removes the setting:

```bash
adb reverse tcp:8080 tcp:8080
adb shell settings put global http_proxy 127.0.0.1:8080
adb shell settings put global http_proxy :0
```

Add the proxy's certificate to the system ones, on an emulator without the Play Store:

```bash
openssl x509 -inform DER -in burp.der -out burp.pem
HASH=$(openssl x509 -subject_hash_old -noout -in burp.pem)
cp burp.pem $HASH.0
adb root && adb remount
adb push $HASH.0 /system/etc/security/cacerts/
adb shell chmod 644 /system/etc/security/cacerts/$HASH.0
```

On Android 14 and later this is no longer enough: the certificates used are in `/apex/com.android.conscrypt/cacerts`. The simplest solution is an emulator with an earlier version.

## How it works

First open a site in the phone's browser. If it appears in the proxy, the setup is good and the problem comes from the application. Then:

| Symptom | Cause | Solution |
|---|---|---|
| nothing at all in the proxy | the application ignores the system proxy | redirect the traffic |
| connection opened then closed, certificate error | it does not accept your authority | system certificate |
| same, with the system certificate installed | **pinning** | modify the check |

### The application does not accept your authority

Since target version 24, applications ignore certificates added by the user. This is not pinning, only the default rule.

### Pinning

The application knows the expected certificate or key, and refuses any other. See where it is done:

```bash
grep -rnE 'CertificatePinner|checkServerTrusted|X509TrustManager|HostnameVerifier|sha256/' src/sources
cat decoded/res/xml/network_security_config.xml
```

Then, from the most general to the most precise:

```bash
objection -n com.example.app -s start --startup-command 'android sslpinning disable'
```

```javascript
Java.perform(() => {
  const Pinner = Java.use('okhttp3.CertificatePinner');
  Pinner.check.overload('java.lang.String', 'java.util.List').implementation = function (host, certs) {
    console.log('pinning skipped for', host);
  };
});
```

If the pinning is declared only in `network_security_config.xml`, it can also be removed by modifying the file and signing the APK again. The best option remains to ask the client for a **test version without pinning**: this saves a day, and the report is no less good.

### Flutter

Flutter does not follow the system proxy or the network configuration file. General scripts have no effect on it: you need a redirect and a specific script for its library.

## Common mistakes

- **Confusing the last two rows of the table.** Trying pinning scripts when a system certificate is missing.
- **Forgetting to remove the proxy.** The phone then no longer has internet.
- **Reporting the absence of pinning as a serious flaw.** It is an additional protection. Accepting **any** certificate, on the other hand, is serious.
- **Reading only HTTP.** Look for other exchanges with a network capture: WebSocket, MQTT, or a library that sends statistics.

## Detection and mitigation

- Never write a `checkServerTrusted` or a `HostnameVerifier` that accepts everything, even "for tests". Use this section, active only in debug:

```xml
<network-security-config>
  <debug-overrides>
    <trust-anchors>
      <certificates src="user" />
    </trust-anchors>
  </debug-overrides>
</network-security-config>
```

- If you pin, pin the **public key**, with a backup key, and plan the renewal. An error cuts off all users until the next update.
- Do not count on pinning to hide the API. It will be read.
- On the server side, watch for unknown application versions and modified clients.

## References

- [Android: network security configuration](https://developer.android.com/privacy-and-security/security-config)
- [OWASP: Certificate and Public Key Pinning](https://community.owasp.org/controls/Certificate_and_Public_Key_Pinning)
- [CWE-295: Improper Certificate Validation](https://cwe.mitre.org/data/definitions/295.html)
