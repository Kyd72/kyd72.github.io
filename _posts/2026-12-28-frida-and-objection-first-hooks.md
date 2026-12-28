---
lang: en
title: "Frida and objection: the first hooks"
date: 2026-12-28 10:20:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, android, ios, frida, objection]
description: "Watch a method, then change its answer. With the current syntax, since many online commands no longer work."
---

## When to use this

When reading the code is not enough: a value calculated at launch, an encrypted exchange, a check that blocks the test. Frida runs your JavaScript **inside** the application, and objection provides ready-made commands on top.

## Quick commands

Installation, with an emulator or a rooted Android phone. The version of `frida-server` must be the same as on the computer:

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

Open the application with objection:

```bash
objection -n com.example.app start
```

Then, at its prompt:

```text
env
android hooking search *LoginManager*
android hooking watch com.example.app.LoginManager!checkPin --dump-args --dump-return
android hooking set return_value com.example.app.Security.isRooted false
```

With Frida alone, launch the application or attach to the one that is open:

```bash
frida -U -f com.example.app -l hook.js
frida -U -N com.example.app -l hook.js
```

## How it works

### Watch first

This script displays each call without changing anything:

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

`overload` indicates which version of the method to choose when several have the same name. If you forget it, Frida lists the possibilities in its error message.

On iOS, in Objective-C, the first two arguments are always the object and the method name. The first real one is therefore `args[2]`:

```javascript
const method = ObjC.classes.LoginManager['- checkPin:'];
Interceptor.attach(method.implementation, {
  onEnter(args) { console.log('pin:', new ObjC.Object(args[2]).toString()); },
  onLeave(result) { console.log('result:', result); }
});
```

If you do not know which method to watch, trace a whole class:

```bash
frida-trace -U -f com.example.app -j '*LoginManager*!*'
```

### Then change

Replacing `return result` with `return true` shows what a check really protects. Two cases:

| After the change | Meaning |
|---|---|
| the screen opens, the server refuses the rest | good design, the check was only for comfort |
| the data is displayed | the decision was in the phone: this is a flaw |

### Without a rooted phone

Frida can be placed inside the application, which is then signed again:

```bash
objection patchapk --source app.apk
```

The signature changes. Applications that check it, or services linked to it, may refuse to work.

### Commands that have changed

| Seen online | Today |
|---|---|
| `frida ... --no-pause` | the option no longer exists, it is the default behavior |
| `objection -g APP explore` | `objection -n APP start` |
| `watch class_method A.b` | `watch A!b` |

## Common mistakes

- **Different versions on the computer and the phone.** This is the first cause of failure.
- **A hook that arrives too late.** If the check happens at launch, use `-f` rather than attaching.
- **Relying on a generic script found online.** Read it: it runs with all the rights of the application.
- **Leaving `frida-server` running** on a phone connected to a shared network.

## Detection and mitigation

- Do not rely on the application to protect a decision. The server must verify everything again.
- Tie local access to a key in the Keystore or the Keychain, released by biometrics, rather than to a method that answers "yes".
- Root, debugger or Frida detection slows down and gives a signal. It does not stop a determined person.
- For sensitive operations, have the server verify the device's attestation (Play Integrity, App Attest).

## References

- [Frida: documentation](https://frida.re/docs/home/)
- [objection](https://github.com/sensepost/objection)
- [OWASP MASTG: Frida](https://mas.owasp.org/MASTG/tools/generic/MASTG-TOOL-0031/)
